--[[
	StrengthBoostService

	Sells a temporary 2x strength boost in tiers defined by
	src/shared/Configs/StrengthBoostConfig.luau (Shop's "x2 Strength" section), and
	pays the "StrengthBoost" reward type (free gifts) at any multiplier.
	Tracked as wall-clock expiry timestamps, not a session timer, so it
	survives disconnects - grants stack additively on top of whatever time is
	already left, never discarding paid time. Each multiplier keeps its own
	stamp (x2 in "StrengthBoostExpiresAt", higher ones in the
	"StrengthBoostTierExpiresAt" table) and only the highest one still running
	applies, so a free x3 runs on top of a paid x2 without eating into it.
	TrainingStationService's hit tick reads GetMultiplierForPlayer server-side;
	the replicated StrengthBoostRemainingSeconds / StrengthBoostMultiplier drive the
	ActiveBoosts widget client-side.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Packages.Net)
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)
local MonetizationConfig = require(ReplicatedStorage.Shared.Configs.MonetizationConfig)
local StrengthBoostConfig = require(ReplicatedStorage.Shared.Configs.StrengthBoostConfig)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local MonetizationService = require(ServerScriptService.Server.Monetization.MonetizationService)

local SYNC_INTERVAL = 1 -- seconds between remaining-time syncs to clients
local DEFAULT_MULTIPLIER = 2 -- the Shop sells this as "x2 Strength"

local EXPIRES_AT_KEY = "StrengthBoostExpiresAt"
local TIER_EXPIRES_AT_KEY = "StrengthBoostTierExpiresAt"
local REMAINING_KEY = "StrengthBoostRemainingSeconds"
local MULTIPLIER_KEY = "StrengthBoostMultiplier"

local StrengthBoostService = {}

local lastSyncedRemaining: { [Player]: number } = {}
local lastSyncedMultiplier: { [Player]: number } = {}

-- DevProducts.StrengthBoost is a plain array, positionally matched to
-- StrengthBoostConfig (index 1 <-> StrengthBoostConfig[1], etc.) rather than keyed by
-- duration - so a lookup either direction goes through StrengthBoostConfig's order.
local function findConfigIndexForDuration(durationMinutes: number): number?
	for index, item in StrengthBoostConfig do
		if item.DurationMinutes == durationMinutes then
			return index
		end
	end
	return nil
end

-- The highest multiplier still running and the seconds it has left.
local function getActive(player: Player): (number, number)
	local now = os.time()
	local best, remaining = 1, 0
	local x2ExpiresAt = DataManager.Get(player, EXPIRES_AT_KEY) or 0
	if x2ExpiresAt > now then
		best, remaining = DEFAULT_MULTIPLIER, x2ExpiresAt - now
	end
	for multiplierKey, expiresAt in DataManager.Get(player, TIER_EXPIRES_AT_KEY) or {} do
		local multiplier = tonumber(multiplierKey) or 1
		if expiresAt > now and multiplier > best then
			best, remaining = multiplier, expiresAt - now
		end
	end
	return best, remaining
end

function StrengthBoostService.HasActiveBoost(player: Player): boolean
	return (getActive(player)) > 1
end

function StrengthBoostService.GetMultiplierForPlayer(player: Player): number
	return (getActive(player))
end

-- Silent, like MoneyBoostService.Grant: the purchase path below and
-- RewardsService.Grant each send their own toast.
function StrengthBoostService.Grant(player: Player, durationMinutes: number, multiplier: number?)
	multiplier = multiplier or DEFAULT_MULTIPLIER
	if type(durationMinutes) ~= "number" or durationMinutes <= 0 or type(multiplier) ~= "number" or multiplier <= 1 then
		warn(`StrengthBoostService: refusing a {tostring(durationMinutes)}-minute x{tostring(multiplier)} grant for {player.Name}`)
		return
	end

	local now = os.time()
	if multiplier == DEFAULT_MULTIPLIER then
		local currentExpiresAt = DataManager.Get(player, EXPIRES_AT_KEY) or 0
		DataManager.Set(player, EXPIRES_AT_KEY, math.max(currentExpiresAt, now) + durationMinutes * 60)
	else
		local tiers = table.clone(DataManager.Get(player, TIER_EXPIRES_AT_KEY) or {})
		local key = tostring(multiplier)
		tiers[key] = math.max(tiers[key] or 0, now) + durationMinutes * 60
		DataManager.Set(player, TIER_EXPIRES_AT_KEY, tiers)
	end
end

local function onStrengthBoostPurchased(player: Player, durationMinutes: number)
	StrengthBoostService.Grant(player, durationMinutes)
	Notify.Send(player, "success", `2x Strength boost +{durationMinutes} minutes!`)
end

local function onRequestStrengthBoost(player: Player, durationMinutes: number)
	durationMinutes = tonumber(durationMinutes) :: number

	local configIndex = findConfigIndexForDuration(durationMinutes)
	local strengthBoostProducts = MonetizationConfig.DevProducts.StrengthBoost
	local productId = configIndex and strengthBoostProducts and strengthBoostProducts[configIndex]
	if not productId or productId == 0 then
		warn(`StrengthBoostService: DevProducts.StrengthBoost has no valid ProductId for {durationMinutes} minutes (index {tostring(configIndex)}) - replace it in MonetizationConfig before shipping`)
		Notify.Send(player, "error", "That boost isn't available yet!")
		return
	end

	MonetizationService.PromptPurchaseById(player, productId)
end

function StrengthBoostService.Start()
	local strengthBoostProducts = MonetizationConfig.DevProducts.StrengthBoost
	if strengthBoostProducts then
		for index, productId in strengthBoostProducts do
			local item = StrengthBoostConfig[index]
			if item and productId ~= 0 then
				local durationMinutes = item.DurationMinutes
				MonetizationService.RegisterConsumable(productId, function(player: Player)
					onStrengthBoostPurchased(player, durationMinutes)
				end)
			end
		end
	end

	Net:Connect("RequestStrengthBoost", onRequestStrengthBoost)

	task.spawn(function()
		while true do
			task.wait(SYNC_INTERVAL)
			for _, player in Players:GetPlayers() do
				if not DataManager.GetData(player) then
					continue
				end
				local multiplier, remaining = getActive(player)
				remaining = math.floor(remaining)
				if lastSyncedRemaining[player] ~= remaining then
					lastSyncedRemaining[player] = remaining
					DataManager.SyncToClient(player, REMAINING_KEY, remaining)
				end
				if lastSyncedMultiplier[player] ~= multiplier then
					lastSyncedMultiplier[player] = multiplier
					DataManager.SyncToClient(player, MULTIPLIER_KEY, multiplier)
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastSyncedRemaining[player] = nil
		lastSyncedMultiplier[player] = nil
	end)
end

return StrengthBoostService
