--[[
	StationLock

	Getting on and off the training station. A plot owner who walks into the
	ring round their station's Stand point (TRIGGER_RADIUS, measured flat) has
	their screen covered by a circle transition, then is stood on the Stand
	facing the targets and held there: WalkSpeed and jump zeroed, the arms let
	go of the body (it stands on its legs while the arms punch), and the
	character tagged with the station it's on so every client plays its
	punches. Getting off (the STOP button, or a jump) covers the screen again
	and stands them EXIT_DISTANCE in front of the station.

	A plain module run by TrainingStationService (no Start of its own).
	Ported from Throw Food's PullUpBarService lock.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local Signal = require(ReplicatedStorage.Shared.Packages.Signal)

--//Services
local DataManager = require(ServerScriptService.Server.Data.Manager)
local MountService = require(ServerScriptService.Server.Mount.MountService)
local SpiderArmsService = require(ServerScriptService.Server.SpiderArms.SpiderArmsService)
local TutorialService = require(ServerScriptService.Server.Tutorial.TutorialService)
local WalkSpeedService = require(ServerScriptService.Server.Strength.WalkSpeedService)

export type Lock = {
	Anchor: CFrame, -- where the root is pinned (X/Z), facing the targets
	Character: Model, -- the character put on: a new one (respawn) isn't held
	Humanoid: Humanoid,
	PlotNumber: string,
	Died: RBXScriptConnection,
}

local StationLock = {}

-- Fires (player) once a player is off the station, however they got off.
StationLock.Released = Signal.new()

local locks: { [Player]: Lock } = {}
local cooldownUntil: { [Player]: number } = {}
-- The character a lock was started for, while the screen covers; cleared by
-- Release or a respawn, which calls the pending lock off.
local lockPending: { [Player]: Model } = {}
local exitPending: { [Player]: boolean } = {}
-- The jump the character spawned with, given back once it's off.
local spawnJump: { [Player]: { Power: number, Height: number } } = {}

function StationLock.Get(player: Player): Lock?
	return locks[player]
end

function StationLock.Each(): { [Player]: Lock }
	return locks
end

-- The black circle transition (client UIEffects/CircleTransition) on `player`'s screen.
local function PlayTransition(player: Player, transition: { Time: number, Hold: number })
	Net:RemoteEvent(RemoteConfig.UIEffects.CircleTransition.Name):FireClient(player, transition.Time, transition.Hold)
end

-- Gives the character its jump back - but only once the jump input is let
-- go: a jump still held when they're stood off would otherwise fire the
-- moment it came back. Stands down if they're put on again meanwhile.
local function RestoreJumpOnceLetGo(player: Player, humanoid: Humanoid)
	while humanoid.Parent and humanoid.Jump and not locks[player] do
		RunService.Heartbeat:Wait()
	end
	local jump = spawnJump[player]
	if jump and humanoid.Parent and not locks[player] then
		humanoid.JumpPower = jump.Power
		-- The admin panel's Jump (AdminSelfCommands) wins over the spawn value.
		humanoid.JumpHeight = player:GetAttribute("AdminJumpHeight") or jump.Height
	end
end

-- Lets go of `player` at once, wherever they are (a teleport, the night
-- reset, a respawn). Safe to call when they aren't on.
function StationLock.Release(player: Player)
	lockPending[player] = nil
	local lock = locks[player]
	if not lock then
		return
	end
	locks[player] = nil
	lock.Died:Disconnect()
	cooldownUntil[player] = os.clock() + TrainingStationConfig.RELEASE_COOLDOWN
	DataManager.SyncToClient(player, TrainingStationConfig.ON_STATION_VALUE, false)

	local character = lock.Character
	if character.Parent then
		character:SetAttribute(TrainingStationConfig.STATION_ATTRIBUTE, nil)
		character:SetAttribute(TrainingStationConfig.HITS_ATTRIBUTE, nil)
		local root = character.PrimaryPart
		if root then
			root:SetNetworkOwner(player)
		end
	end
	SpiderArmsService.SetBodyPaused(player, false)
	WalkSpeedService.SetHeld(player, false)
	if lock.Humanoid.Parent then
		task.spawn(RestoreJumpOnceLetGo, player, lock.Humanoid)
	end
	StationLock.Released:Fire(player)
end

local function Lock(player: Player, character: Model, plotNumber: string, marker: BasePart)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character and (character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	MountService.Dismount(player)
	-- The arms let go of the body before it's placed: it stands on its legs
	-- while they punch.
	SpiderArmsService.SetBodyPaused(player, true)
	WalkSpeedService.SetHeld(player, true)
	root:SetNetworkOwner()
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	local stand = TrainingStationLayout.StandCFrame(marker.CFrame)
	-- Feet on the Stand: the root sits its hip height plus half its own height above it.
	local anchor = stand + stand.UpVector * (humanoid.HipHeight + root.Size.Y / 2)
	character:PivotTo(anchor)
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0

	locks[player] = {
		Anchor = anchor,
		Character = character,
		Humanoid = humanoid,
		PlotNumber = plotNumber,
		-- A reset on the station lets go at once: no punches paid to a body.
		Died = humanoid.Died:Connect(function()
			StationLock.Release(player)
		end),
	}
	character:SetAttribute(TrainingStationConfig.STATION_ATTRIBUTE, plotNumber)
	character:SetAttribute(TrainingStationConfig.HITS_ATTRIBUTE, 0)
	DataManager.SyncToClient(player, TrainingStationConfig.ON_STATION_VALUE, true)
	TutorialService.CompleteSection(player, "Station")
end

-- Inside the ring: within TRIGGER_RADIUS of the Stand, measured flat, so it
-- matches the ring the owner sees on the floor.
local function InRange(character: Model, marker: BasePart): boolean
	local offset = character:GetPivot().Position - TrainingStationLayout.StandCFrame(marker.CFrame).Position
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= TrainingStationConfig.TRIGGER_RADIUS
end

-- Covers the player's screen, then puts them on once it's black (plus half
-- the hold for the trip to the client), so the snap onto the Stand is hidden.
-- Called off if they're released (a teleport) or respawn meanwhile, and only
-- goes ahead if the same character still owns the plot and stands in the ring.
local function BeginLock(player: Player, character: Model, plotNumber: string, marker: BasePart)
	local transition = TrainingStationConfig.ENTER_TRANSITION
	lockPending[player] = character
	PlayTransition(player, transition)
	task.delay(transition.Time + transition.Hold / 2, function()
		if lockPending[player] ~= character then
			return
		end
		lockPending[player] = nil
		local plot = TrainingStationLayout.OwnedPlot(player)
		local stillOwner = plot ~= nil and TrainingStationLayout.PlotNumber(plot) == plotNumber
		if player.Parent and not locks[player] and player.Character == character and stillOwner and InRange(character, marker) then
			Lock(player, character, plotNumber, marker)
		end
	end)
end

-- Releases the player stood EXIT_DISTANCE in front of the Stand, facing away
-- from the targets - out of the ring, so they aren't put straight back on.
local function StepOff(player: Player)
	local lock = locks[player]
	local character = lock and lock.Character
	local root = character and (character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	if lock and character and root then
		-- The hold pins X/Z every Heartbeat, so move first and release right
		-- after, in the same step.
		root.AssemblyLinearVelocity = Vector3.zero
		local out = lock.Anchor * CFrame.new(0, 0, TrainingStationConfig.EXIT_DISTANCE)
		character:PivotTo(CFrame.lookAlong(out.Position, -lock.Anchor.LookVector))
	end
	StationLock.Release(player)
end

-- The one way off by choice - the STOP button and a jump both come here:
-- covers the screen, then steps the player off once it's black.
function StationLock.Stop(player: Player)
	if not locks[player] or exitPending[player] then
		return
	end
	local transition = TrainingStationConfig.EXIT_TRANSITION
	exitPending[player] = true
	PlayTransition(player, transition)
	task.delay(transition.Time + transition.Hold / 2, function()
		exitPending[player] = nil
		if player.Parent and locks[player] then
			StepOff(player)
		end
	end)
end

-- Puts any plot owner standing in their station's ring on it.
function StationLock.CheckProximity()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		if locks[player] or lockPending[player] or (cooldownUntil[player] or 0) > now then
			continue
		end
		local character = player.Character
		local plot = character and TrainingStationLayout.OwnedPlot(player)
		local plotNumber = plot and TrainingStationLayout.PlotNumber(plot)
		local marker = plotNumber and TrainingStationLayout.Marker(plotNumber)
		if character and plotNumber and marker and InRange(character, marker) then
			BeginLock(player, character, plotNumber, marker)
		end
	end
end

-- Corrects horizontal drift back to the anchor every frame. Deliberately
-- leaves Y alone: pinning the full CFrame every Heartbeat fights the
-- Humanoid's own ground detection. Lets go of a lock whose character is gone,
-- dead or replaced (before the respawn's CharacterAdded has run).
function StationLock.Hold()
	for player, lock in locks do
		local character = lock.Character
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if player.Character ~= character or not root or lock.Humanoid.Health <= 0 then
			StationLock.Release(player)
			continue
		end
		local offset = root.Position - lock.Anchor.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude > TrainingStationConfig.DRIFT_TOLERANCE then
			character:PivotTo(lock.Anchor)
		end
	end
end

-- Per spawn: remembers the jump to give back, forgets a lock left behind by
-- the old character, and turns any jump seen on the station into a stop.
function StationLock.OnCharacterAdded(player: Player, character: Model)
	StationLock.Release(player)
	DataManager.SyncToClient(player, TrainingStationConfig.ON_STATION_VALUE, false)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	spawnJump[player] = { Power = humanoid.JumpPower, Height = humanoid.JumpHeight }
	-- Jump is zeroed on the station and the client turns a jump into a stop
	-- request, so this is only the fallback.
	humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Jumping and locks[player] then
			StationLock.Stop(player)
		end
	end)
end

function StationLock.OnPlayerRemoving(player: Player)
	locks[player] = nil
	cooldownUntil[player] = nil
	lockPending[player] = nil
	exitPending[player] = nil
	spawnJump[player] = nil
end

return StationLock
