--[[
	StationUpgrade

	Buying the next station level: RequestUpgrade checks the player owns a
	plot, isn't at MAX_LEVEL and can pay the next level's UpgradeCost, then
	bumps PlayerData.StationLevel (every client recolours that plot's station
	from the synced value). Also tells AffordabilityService the next level's
	cost, which drives the "Station Upgrade!" popup and the "!" over the sign.

	A plain module run by TrainingStationService (no Start of its own).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local BigNumber = require(ReplicatedStorage.Shared.Modules.BigNumber)
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)

--//Services
local AffordabilityService = require(ServerScriptService.Server.Currency.AffordabilityService)
local CurrencyService = require(ServerScriptService.Server.Currency.CurrencyService)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local PainPointOffersService = require(ServerScriptService.Server.Monetization.PainPointOffersService)

local StationUpgrade = {}

-- AffordabilityService key for the next station level.
StationUpgrade.AFFORDABILITY_KEY = "StationUpgrade"

function StationUpgrade.OnRequest(player: Player)
	if not TrainingStationLayout.OwnedPlot(player) then
		return
	end
	local level = DataManager.Get(player, "StationLevel") or 1
	if level >= TrainingStationConfig.MAX_LEVEL then
		return
	end
	local nextLevel = TrainingStationConfig.Levels[level + 1]
	if not nextLevel or not nextLevel.UpgradeCost then
		return
	end
	if not CurrencyService.TrySpend(player, BigNumber.New(nextLevel.UpgradeCost)) then
		Notify.Send(player, "error", "Not Enough Money")
		PainPointOffersService.OfferCash(player, nextLevel.UpgradeCost)
		return
	end
	Notify.Send(player, "success", `Upgraded to the {nextLevel.DisplayName} station!`)
	DataManager.Set(player, "StationLevel", level + 1)
	AffordabilityService.Refresh(player, StationUpgrade.AFFORDABILITY_KEY)
end

-- The next level and its cost, for the upgrade cue - none at MAX_LEVEL, so
-- the "!" goes away for good.
function StationUpgrade.GetNext(player: Player): { AffordabilityService.Candidate }
	local level = DataManager.Get(player, "StationLevel") or 1
	local nextLevel = TrainingStationConfig.Levels[level + 1]
	if level >= TrainingStationConfig.MAX_LEVEL or not (nextLevel and nextLevel.UpgradeCost) then
		return {}
	end
	return { { Id = tostring(level + 1), Cost = nextLevel.UpgradeCost } }
end

return StationUpgrade
