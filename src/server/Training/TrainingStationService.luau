--[[
	TrainingStationService

	The training station on each plot (it replaced the treadmill). The owner
	walks into its ring and is put on it (StationLock); while on, one arm
	lands a punch every HIT_INTERVAL (faster during the x2 tap boost,
	StationX2Boost) and each punch pays Strength. The hit counter goes on the
	character (HITS_ATTRIBUTE), so every client plays the punches in step with
	what's paid. Getting off is the STOP button or a jump (RequestStopTraining);
	cash upgrades the station's level (StationUpgrade).

	Strength per second is the station level's StrengthPerSecond times the
	permanent multipliers (Strength Pass, trail, aura, rebirths) - what
	progress-scaled rewards and Strength packs are sized from - times the timed
	ones (Strength boost, server boost, admin boost).
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

--//Services
local AffordabilityService = require(ServerScriptService.Server.Currency.AffordabilityService)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local ServerBoostService = require(ServerScriptService.Server.Monetization.ServerBoostService)
local StrengthPassService = require(ServerScriptService.Server.Monetization.StrengthPassService)
-- Injected in Start() from Services rather than require()d here: they're only
-- read from the hit tick, which can't run before Start has assigned them, and
-- requiring them would close cycles.
local AdminService
local RebirthService
local StrengthBoostService
local TrailsAndAurasService

--//Modules
local StationLock = require(script.Parent.StationLock)
local StationUpgrade = require(script.Parent.StationUpgrade)
local StationX2Boost = require(script.Parent.StationX2Boost)

local TrainingStationService = {}

-- os.clock() each trainee's next punch lands at.
local nextHitAt: { [Player]: number } = {}

function TrainingStationService.IsTraining(player: Player): boolean
	return StationLock.Get(player) ~= nil
end

-- Takes the player off behind a circle transition (their choice: STOP or jump).
function TrainingStationService.StopTraining(player: Player)
	StationLock.Stop(player)
end

-- Takes the player off at once, wherever they are (a teleport, the night reset).
function TrainingStationService.Release(player: Player)
	StationLock.Release(player)
end

-- Strength/s the player's station gives with its permanent multipliers only
-- (level, Strength Pass, trail, aura, rebirths) - what progress-scaled
-- rewards and Strength packs are sized from (PlayerProgress). The timed
-- boosts are left out so a reward doesn't swing with a 10-minute boost.
function TrainingStationService.GetBaseStrengthPerSecond(player: Player): number
	local level = TrainingStationConfig.Levels[DataManager.Get(player, "StationLevel") or 1]
	if not level then
		return 0
	end
	return level.StrengthPerSecond
		* StrengthPassService.GetMultiplierForPlayer(player)
		* TrailsAndAurasService.GetStrengthMultiplier(player)
		* RebirthService.GetStrengthMultiplier(player)
end

-- What one punch pays right now: a HIT_INTERVAL's worth of Strength with the
-- timed boosts too (the x2 tap boost speeds the punches up instead).
local function StrengthPerHit(player: Player): number
	return TrainingStationService.GetBaseStrengthPerSecond(player)
		* StrengthBoostService.GetMultiplierForPlayer(player)
		* ServerBoostService.GetMultiplier()
		* AdminService.GetXpMultiplier()
		* TrainingStationConfig.HIT_INTERVAL
end

-- Lands every punch that's due: pays it and counts it on the character.
local function TickHits()
	local now = os.clock()
	for player, lock in StationLock.Each() do
		local due = nextHitAt[player]
		if not due then
			nextHitAt[player] = now + TrainingStationConfig.HIT_INTERVAL
			continue
		end
		if now < due then
			continue
		end
		nextHitAt[player] = math.max(due, now - TrainingStationConfig.HIT_INTERVAL)
			+ TrainingStationConfig.HIT_INTERVAL / StationX2Boost.GetMultiplier(player)
		local amount = StrengthPerHit(player)
		if amount > 0 then
			DataManager.Add(player, "Strength", amount)
		end
		local character = lock.Humanoid.Parent
		if character then
			character:SetAttribute(TrainingStationConfig.HITS_ATTRIBUTE, (character:GetAttribute(TrainingStationConfig.HITS_ATTRIBUTE) or 0) + 1)
		end
	end
end

local function SetupPlayer(player: Player)
	DataManager.YieldUntilLoadedOrReleased(player)
	if not player:IsDescendantOf(Players) then
		return
	end
	-- Both values exist before the player can get on, so the client's waits resolve.
	DataManager.SyncToClient(player, TrainingStationConfig.ON_STATION_VALUE, false)
	DataManager.SyncToClient(player, TrainingStationConfig.X2_ACTIVE_VALUE, false)
	if player.Character then
		task.spawn(StationLock.OnCharacterAdded, player, player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		StationLock.OnCharacterAdded(player, character)
	end)
end

function TrainingStationService.Start(Services)
	AdminService = Services.AdminService
	RebirthService = Services.RebirthService
	StrengthBoostService = Services.StrengthBoostService
	TrailsAndAurasService = Services.TrailsAndAurasService

	StationLock.Released:Connect(function(player: Player)
		nextHitAt[player] = nil
		StationX2Boost.Clear(player)
	end)

	for _, player in Players:GetPlayers() do
		task.spawn(SetupPlayer, player)
	end
	Players.PlayerAdded:Connect(SetupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		nextHitAt[player] = nil
		StationLock.OnPlayerRemoving(player)
		StationX2Boost.OnPlayerRemoving(player)
	end)

	Net:Connect(RemoteConfig.Station.RequestUpgrade.Name, StationUpgrade.OnRequest)
	Net:Connect(RemoteConfig.Station.RequestX2Boost.Name, StationX2Boost.OnRequest)
	Net:Connect(RemoteConfig.Station.RequestStopTraining.Name, TrainingStationService.StopTraining)
	AffordabilityService.Register(StationUpgrade.AFFORDABILITY_KEY, StationUpgrade.GetNext)

	RunService.Heartbeat:Connect(function()
		StationLock.Hold()
		StationLock.CheckProximity()
		TickHits()
	end)
end

return TrainingStationService
