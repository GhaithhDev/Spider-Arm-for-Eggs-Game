--[[
	NestResetService

	Recurring "night" event, every NestResetConfig.RESET_INTERVAL seconds: the
	border between Animals and Bases seals for a fixed 10s window (rise 2s ->
	hold 6s -> fall 2s), players caught in the Animals zone get pulled back
	across it, the sky tweens to night in sync with the rise and back to day
	in sync with the fall, every wild nest is cleared and respawned once
	sealed, and (via GetGrowthTimeScale, polled by GrowingEggsService's growth
	loop) every growing egg on the server grows NIGHT_GROWTH_MULTIPLIER times
	faster for the whole window. Every Nth scheduled night also places an
	Eternal egg (EternalEggService), and all of a night's spawn announcements
	go out together as the barrier finishes falling.

	The seal is two separate Parts, deliberately: sealCollider is invisible
	and toggled instantly (CanCollide flipped, no tween) before anyone gets
	teleported, so there's never a window where the border is physically open
	while the cosmetic wall is still mid-rise or not yet visible. barrier is
	the visible one players actually see rise/fall. Both are cloned from
	ReplicatedStorage.Shared.Assets.NightBarrier/NightBarrierSeal (same
	convention as NestModel/Eggs) - their Size there is the source of truth
	for how tall the seal/rise is.

	NestResetState (a Configuration replicated under ReplicatedStorage, mirror
	of ReplicatedTween's ReplicatedStorage.ReplicatedTweens convention) is the
	client's only window into this service: NextResetAt/EventEndsAt/
	BarrierFalling attributes - no remotes needed.
]]

--//Services
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

--//Configs
local NestResetConfig = require(ReplicatedStorage.Shared.Configs.NestResetConfig)
local ZoneConfig = require(ReplicatedStorage.Shared.Configs.ZoneConfig)

--//Modules
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)
local ReplicatedTween = require(ReplicatedStorage.Shared.Modules.ReplicatedTween)

--//Services
local AreaEggsService = require(ServerScriptService.Server.Eggs.AreaEggsService)
local CarryEggsService = require(ServerScriptService.Server.Eggs.CarryEggsService)
local EternalEggService = require(ServerScriptService.Server.Eggs.EternalEggService)
local TrainingStationService = require(ServerScriptService.Server.Training.TrainingStationService)
local ZoneTrackerService = require(ServerScriptService.Server.Zones.ZoneTrackerService)

local NestResetService = {}

local resetState: Configuration
local nightGrowthEndsAt = 0
-- Set for a night's whole run, teleport grace included, so a second one
-- (admin Instant Night) can't start on top of it.
local nightRunning = false

-- Built once in Start, but read by RunNightEvent, which the scheduled loop and
-- the admin panel's Instant Night command both call.
local barrier: BasePart
local sealCollider: BasePart
local activeBarrierCFrame: CFrame
local barrierHiddenCFrame: CFrame


-- Replaces the scheduled loop's single task.wait: yields until nextResetAt,
-- stopping at each NestResetConfig.WARNING_MARKS second mark to warn every
-- player. Each wait is computed from the absolute deadline rather than chained,
-- so task.wait's overshoot can't drift the marks (or the event) away from the
-- NextResetAt the HUD counts down to.
local function WaitForNightWithWarnings(nextResetAt: number)
	for _, mark in NestResetConfig.WARNING_MARKS do
		local secondsUntilMark = (nextResetAt - mark) - Workspace:GetServerTimeNow()
		-- A mark already behind us is dropped, never fired late - that's a
		-- RESET_INTERVAL shorter than the first marks, or a server hitch.
		if secondsUntilMark <= 0 then
			continue
		end
		task.wait(secondsUntilMark)

		Notify.All("count", `Night falls in {mark} second{mark == 1 and "" or "s"}!`)
	end

	local remaining = nextResetAt - Workspace:GetServerTimeNow()
	if remaining > 0 then
		task.wait(remaining)
	end
end


local function PullPlayersBack(borderPart: BasePart, groundY: number)
	local targetZ = borderPart.Position.Z + NestResetConfig.TELEPORT_BUFFER
	local players = ZoneTrackerService.GetPlayersInZone(ZoneConfig.Zones.Animals)

	for _, player in players do
		-- A training station lock re-pins its player every Heartbeat and would snap them
		-- straight back through the PivotTo below; no-op when they aren't on one.
		TrainingStationService.Release(player)

		local character = player.Character
		local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character or not rootPart then
			continue
		end

		-- Being yanked across the map mid-steal is otherwise unexplained, and
		-- the eggs they were carrying are gone with it - name the one when
		-- there was one, count them otherwise, so the loss reads as the event
		-- rather than a bug.
		local dropped = CarryEggsService.ForceDropEggs(character)
		if #dropped == 1 then
			Notify.Send(player, "info", `Night fell - you dropped your {dropped[1]}!`)
		elseif #dropped > 1 then
			Notify.Send(player, "info", `Night fell - you dropped {#dropped} eggs!`)
		else
			Notify.Send(player, "info", "Night fell - you got pulled back!")
		end

		local lookVector = character:GetPivot().LookVector
		local targetPosition = Vector3.new(rootPart.Position.X, groundY + 3, targetZ)

		-- The client keeps network ownership through this; taking it for the
		-- move makes movement feel delayed afterwards.
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(CFrame.lookAt(targetPosition, targetPosition + lookVector))
	end
end

-- Returns >1 while a night event's 10s window is active - polled by
-- GrowingEggsService's growth loop to temporarily speed up every growing egg.
function NestResetService.GetGrowthTimeScale(): number
	if nightGrowthEndsAt > Workspace:GetServerTimeNow() then
		return NestResetConfig.NIGHT_GROWTH_MULTIPLIER
	end
	return 1
end

-- One full night cycle: seal -> rise -> reset nests -> hold -> fall. Called by
-- the scheduled loop below and directly by the admin panel's Instant Night
-- command, so it yields for the whole event duration and refuses to start a
-- second one on top of a running one (two overlapping barrier tweens would
-- fight over the same Part and leave the border in whichever state finished
-- last). Returns false if an event was already in progress.
--
-- scheduled is only true from the loop below - only those nights count
-- towards the next Eternal egg (EternalEggService). eternalEggName, when set,
-- is placed by the nest reset. Every spawn announcement (Secrets, Eternal)
-- goes out as the barrier finishes falling, the moment EventEndsAt and the
-- EternalTimer sign count down to.
function NestResetService.RunNightEvent(scheduled: boolean?, eternalEggName: string?): boolean
	if nightRunning then
		return false
	end
	nightRunning = true

	local originalClockTime = Lighting.ClockTime

	-- Seal first, teleport second: closing this instantly (a direct
	-- CanCollide flip, not a tween) before anyone gets pulled back means
	-- there's no window where the border sits open and unsealed for a
	-- fast player to sprint through ahead of the cosmetic barrier.
	sealCollider.CanCollide = true
	PullPlayersBack(sealCollider, sealCollider.Position.Y)

	-- Stamped after the teleport grace, when the rise actually starts, so the
	-- countdowns to it (HUD, EternalTimer) match when the night really ends.
	local eventEndsAt = Workspace:GetServerTimeNow()
		+ NestResetConfig.BARRIER_RISE_TIME
		+ NestResetConfig.BARRIER_HOLD_TIME
		+ NestResetConfig.BARRIER_FALL_TIME
	resetState:SetAttribute("EventEndsAt", eventEndsAt)
	nightGrowthEndsAt = eventEndsAt
	if scheduled then
		EternalEggService.SetScheduledNightEndsAt(eventEndsAt, false)
	end

	barrier.CFrame = barrierHiddenCFrame -- defensive: guarantees the rise always starts from hidden
	TweenService:Create(Lighting, TweenInfo.new(NestResetConfig.BARRIER_RISE_TIME), { ClockTime = 0 }):Play()
	ReplicatedTween.Tween(barrier, TweenInfo.new(NestResetConfig.BARRIER_RISE_TIME), { CFrame = activeBarrierCFrame })

	task.wait(NestResetConfig.BARRIER_RISE_TIME)
	print("starting to reset the nests at ")
	AreaEggsService.ResetAllNests(eternalEggName)
	print("done resetting the nests at ")
	task.wait()
	AreaEggsService.ClearDroppedEggs()

	-- The hold runs to an absolute deadline, not a flat wait after the reset:
	-- the reset spreads its spawns over many frames and eats into the hold, so
	-- chaining the two made every night overrun the EventEndsAt everyone
	-- counts down to. A reset slower than the whole hold still delays the
	-- fall - then EventEndsAt is re-stamped so the countdowns stay honest.
	local fallAt = eventEndsAt - NestResetConfig.BARRIER_FALL_TIME
	local untilFall = fallAt - Workspace:GetServerTimeNow()
	if untilFall > 0 then
		task.wait(untilFall)
	else
		eventEndsAt = Workspace:GetServerTimeNow() + NestResetConfig.BARRIER_FALL_TIME
		resetState:SetAttribute("EventEndsAt", eventEndsAt)
		nightGrowthEndsAt = eventEndsAt
	end
	if scheduled then
		EternalEggService.SetScheduledNightEndsAt(eventEndsAt, true)
	end

	sealCollider.CanCollide = false
	TweenService:Create(Lighting, TweenInfo.new(NestResetConfig.BARRIER_FALL_TIME), { ClockTime = originalClockTime }):Play()
	ReplicatedTween.Tween(barrier, TweenInfo.new(NestResetConfig.BARRIER_FALL_TIME), { CFrame = barrierHiddenCFrame })
	-- Set in the same frame as the fall tween so it replicates alongside the
	-- tween's marker - DayNightSoundsController keys the crow off it.
	resetState:SetAttribute("BarrierFalling", true)
	Notify.All("info", "All Eggs have been Reset!")

	task.wait(NestResetConfig.BARRIER_FALL_TIME)
	AreaEggsService.FlushSpawnAnnouncements()
	if scheduled then
		EternalEggService.ScheduledNightFinished()
	end
	resetState:SetAttribute("BarrierFalling", false)
	resetState:SetAttribute("EventEndsAt", 0)
	nightGrowthEndsAt = 0
	nightRunning = false
	return true
end

function NestResetService.Start()
	local sealColliderCframe = workspace.Functional.ZoneBorders.AnimalsBasesAreas.CFrame :: CFrame
	local Assets = ReplicatedStorage.Shared.Assets
	barrier = (Assets.NightBarrier :: BasePart):Clone()

	activeBarrierCFrame = barrier.CFrame
	barrierHiddenCFrame = activeBarrierCFrame - Vector3.new(0, barrier.Size.Y + 2, 0)
	barrier.CFrame = barrierHiddenCFrame
	barrier.Parent = Workspace.Functional

	-- Invisible, always sitting at full height - toggling CanCollide is instant,
	-- so the border is sealed the moment the event starts, before anyone can
	-- react and sprint through the still-rising (or not-yet-visible) barrier.
	sealCollider = (Assets.NightBarrierSeal :: BasePart):Clone()
	sealCollider.CFrame = sealColliderCframe
	sealCollider.Parent = Workspace.Functional

	resetState = Instance.new("Configuration")
	resetState.Name = "NestResetState"
	resetState:SetAttribute("NextResetAt", 0)
	resetState:SetAttribute("EventEndsAt", 0)
	resetState:SetAttribute("BarrierFalling", false)
	resetState.Parent = ReplicatedStorage

	task.spawn(function()
		while true do
			local nextResetAt = Workspace:GetServerTimeNow() + NestResetConfig.RESET_INTERVAL
			resetState:SetAttribute("NextResetAt", nextResetAt)
			EternalEggService.SetNextNightAt(nextResetAt)
			WaitForNightWithWarnings(nextResetAt)
			local eternalEggName = if EternalEggService.IsEternalNight() then EternalEggService.PickEternalEgg() else nil
			NestResetService.RunNightEvent(true, eternalEggName)
		end
	end)
end

return NestResetService
