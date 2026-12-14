--[[
	StationX2Boost

	The tap-to-boost on the training station: X2StationController's button
	fires RequestX2Boost, and for X2Boost.DURATION the arms punch MULTIPLIER
	times as often (TrainingStationService's hit tick reads GetMultiplier). The boost is mirrored to
	the client as PlayerData.StationX2Active, which hides the button and lights
	the highlight. The server keeps its own reappear gap so a spammed remote
	can't hold a boost up.

	A plain module run by TrainingStationService (no Start of its own).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Services
local DataManager = require(ServerScriptService.Server.Data.Manager)
local StationLock = require(script.Parent.StationLock)

local X2Boost = TrainingStationConfig.X2Boost

local StationX2Boost = {}

local boostUntil: { [Player]: number } = {} -- os.clock() the running boost expires at
local nextAllowedAt: { [Player]: number } = {} -- earliest os.clock() a new boost may start
-- Bumped on every start/clear so a task.delay from an earlier boost can't end
-- a later one (off and back on again inside one DURATION).
local tokens: { [Player]: number } = {}

function StationX2Boost.GetMultiplier(player: Player): number
	local untilTime = boostUntil[player]
	return if untilTime and os.clock() < untilTime then X2Boost.MULTIPLIER else 1
end

-- Ends a running boost (natural expiry, getting off, a respawn) and opens the
-- reappear window.
function StationX2Boost.Clear(player: Player)
	if not boostUntil[player] then
		return
	end
	boostUntil[player] = nil
	tokens[player] = (tokens[player] or 0) + 1
	nextAllowedAt[player] = os.clock() + math.max(0, X2Boost.REAPPEAR_DELAY - X2Boost.SERVER_COOLDOWN_TOLERANCE)
	DataManager.SyncToClient(player, TrainingStationConfig.X2_ACTIVE_VALUE, false)
end

function StationX2Boost.OnRequest(player: Player)
	if not StationLock.Get(player) or boostUntil[player] then
		return -- off the station, or already boosted (a race or spam)
	end
	if os.clock() < (nextAllowedAt[player] or 0) then
		return -- inside the reappear window the client is meant to be waiting out
	end
	local token = (tokens[player] or 0) + 1
	tokens[player] = token
	boostUntil[player] = os.clock() + X2Boost.DURATION
	DataManager.SyncToClient(player, TrainingStationConfig.X2_ACTIVE_VALUE, true)
	task.delay(X2Boost.DURATION, function()
		if tokens[player] == token then
			StationX2Boost.Clear(player)
		end
	end)
end

function StationX2Boost.OnPlayerRemoving(player: Player)
	boostUntil[player] = nil
	nextAllowedAt[player] = nil
	tokens[player] = nil
end

return StationX2Boost
