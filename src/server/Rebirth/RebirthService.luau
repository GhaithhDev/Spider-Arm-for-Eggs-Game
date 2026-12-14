--[[
	RebirthService

	A rebirth trades the player's Strength for a permanent training multiplier.
	Each one needs the Strength stat to have reached that rebirth's StrengthRequired
	(RebirthConfig), then resets Strength back to a new player's and counts up
	PlayerData.Rebirths. TrainingStationService.GetBaseStrengthPerSecond reads
	GetStrengthMultiplier, so the bonus applies everywhere training gain does.
	The reset also takes back the arms and carry stages that Strength had
	unlocked (StrengthMilestonesService follows the stat).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local RebirthConfig = require(ReplicatedStorage.Shared.Configs.RebirthConfig)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Modules
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)

--//Services
local DataManager = require(ServerScriptService.Server.Data.Manager)
local Template = require(ServerScriptService.Server.Data.Template)

local RebirthService = {}

function RebirthService.GetStrengthMultiplier(player: Player): number
	return RebirthConfig.GetMultiplier(DataManager.Get(player, "Rebirths") or 0)
end

local function OnRequestRebirth(player: Player): boolean
	if not DataManager.GetData(player) then
		return false
	end

	local rebirths = DataManager.Get(player, "Rebirths") or 0
	local nextTier = RebirthConfig.GetNext(rebirths)
	if not nextTier then
		Notify.Send(player, "error", "You've reached the max rebirth!")
		return false
	end

	if (DataManager.Get(player, "Strength") or 0) < nextTier.StrengthRequired then
		Notify.Send(player, "error", `Reach {NumberFormat.Format(nextTier.StrengthRequired)} Strength to rebirth!`)
		return false
	end

	DataManager.Set(player, "Rebirths", rebirths + 1)
	DataManager.Set(player, "Strength", Template.Strength)

	Notify.Send(player, "success", `Rebirthed! Training Strength is now x{nextTier.Multiplier}`)
	Net:RemoteEvent(RemoteConfig.Notifications.Confetti.Name):FireClient(player)
	return true
end

function RebirthService.Start(Services)
	Net:Handle(RemoteConfig.Rebirth.RequestRebirth.Name, OnRequestRebirth)
end

return RebirthService
