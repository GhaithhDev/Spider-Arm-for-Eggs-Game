--[[
	PainPointOffersService

	Contextual offers for the right Shop pack at the moment a player hits a
	wall, instead of waiting for them to open the Shop and find it.
	  - OfferStrength: a guard caught them -> the smallest StrengthPack that would
	    have outrun that guard (its chase speed, scaled up by the carried egg's
	    CarrySpeedConfig slowdown, turned into a Strength stat through
	    WalkSpeedConfig), or the largest pack if none gets there.
	  - OfferCash: a purchase failed with "Not Enough Money" -> the smallest
	    MoneyPack that covers the shortfall, or the largest if none does.

	How each one reaches the player differs, because of where they are standing
	when it fires. A Cash offer follows a failed purchase at a sign in their own
	base, so it prompts the Robux dialog outright. A Strength offer follows a catch
	mid-chase, where a dialog would cover the screen and eat their input, so the
	server only tells the client to slide HUD.PurchaseStrengthPopup in; tapping it
	fires Shop.RequestPackPurchase and PacksService takes it from there.

	Either way the ids belong to packs PacksService already registered as
	consumables, so the grant runs through its handlers - nothing to fulfil
	here. Pack sizes come from PacksConfig.GetAmount against the player's
	current progress, the same number PacksService will grant. Offers stay off
	until the tutorial is done and the player has reached
	PainPointOffersConfig.MIN_AREA, and are paced per kind plus globally so a
	player on a losing streak isn't buried in them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BigNumber = require(ReplicatedStorage.Shared.Modules.BigNumber)
local EggsConfig = require(ReplicatedStorage.Shared.Configs.EggsConfig)
local MonetizationConfig = require(ReplicatedStorage.Shared.Configs.MonetizationConfig)
local PacksConfig = require(ReplicatedStorage.Shared.Configs.PacksConfig)
local PainPointOffersConfig = require(ReplicatedStorage.Shared.Configs.PainPointOffersConfig)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local WalkSpeedConfig = require(ReplicatedStorage.Shared.Configs.WalkSpeedConfig)
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local MonetizationService = require(ServerScriptService.Server.Monetization.MonetizationService)
-- Injected in Start(): both of these reach TrainingStationService, which requires this module.
local IndexService
local RewardsService

type OfferKind = "Strength" | "Cash"

local PainPointOffersService = {}

-- os.clock() of each player's last prompt, per kind and across every kind.
local lastOfferAt: { [Player]: { [string]: number } } = {}
local lastAnyOfferAt: { [Player]: number } = {}

-- Index of the smallest pack in `section` ("Money" / "Strength") whose amount for
-- this player passes covers(), or the largest pack when none does - a partial
-- top-up still beats no offer. PacksConfig lists run smallest to largest.
local function pickPack(player: Player, section: string, covers: (number) -> boolean): number
	local progress = RewardsService.GetProgress(player)
	local entries = (PacksConfig :: any)[section]
	for index in entries do
		if covers(PacksConfig.GetAmount(section, index, progress)) then
			return index
		end
	end
	return #entries
end

-- nil while the pack's id is still a placeholder.
local function getProductId(productsKey: string, index: number): number?
	local products = MonetizationConfig.DevProducts[productsKey]
	local productId = products and products[index]
	if not productId or productId == 0 then
		return nil
	end
	return productId
end

-- Whether the player has got far enough to be offered anything at all: the
-- furthest area they've ever hatched an animal from (IndexService.GetBestArea)
-- has to be at least PainPointOffersConfig.MIN_AREA. An unknown area key means
-- the config names an area that doesn't exist - warn once and let offers run
-- rather than silently switching them off for everyone.
local warnedArea = false
local function hasReachedMinArea(player: Player): boolean
	local minIndex = table.find(EggsConfig.AreaOrder, PainPointOffersConfig.MIN_AREA)
	if not minIndex then
		if not warnedArea then
			warnedArea = true
			warn(`PainPointOffersService: MIN_AREA "{PainPointOffersConfig.MIN_AREA}" isn't an EggsConfig.AreaOrder key - gate ignored`)
		end
		return true
	end
	return (table.find(EggsConfig.AreaOrder, IndexService.GetBestArea(player)) or 1) >= minIndex
end

-- Claims the player's next offer of this kind: false while the tutorial is
-- still running, before the player has reached MIN_AREA, or while either
-- cooldown hasn't elapsed. Stamps both cooldowns on success, before any prompt
-- goes out, so two triggers in a row can't both pass.
local function tryClaim(player: Player, kind: OfferKind): boolean
	if not DataManager.Get(player, "TutorialCompleted") then
		return false
	end
	if not hasReachedMinArea(player) then
		return false
	end

	local now = os.clock()
	local perKind = lastOfferAt[player]
	local lastOfKind = perKind and perKind[kind]
	if lastOfKind and now - lastOfKind < PainPointOffersConfig.Cooldowns[kind] then
		return false
	end
	local lastAny = lastAnyOfferAt[player]
	if lastAny and now - lastAny < PainPointOffersConfig.GLOBAL_COOLDOWN then
		return false
	end

	if not perKind then
		perKind = {}
		lastOfferAt[player] = perKind
	end
	perKind[kind] = now
	lastAnyOfferAt[player] = now
	return true
end

-- A Cash purchase just failed for lack of money; cost is what it would have
-- charged.
function PainPointOffersService.OfferCash(player: Player, cost: number)
	local cashValue = DataManager.Get(player, "Cash")
	if cashValue == nil then
		return
	end

	local cash = BigNumber.FromAny(cashValue)
	local price = BigNumber.New(cost)
	-- Passive income ticks every second, so the gap may already have closed.
	if BigNumber.IsGreaterOrEqual(cash, price) then
		return
	end

	local shortfall = BigNumber.Subtract(price, cash)
	local index = pickPack(player, "Money", function(amount)
		return BigNumber.IsGreaterOrEqual(BigNumber.New(amount), shortfall)
	end)

	local productId = getProductId("MoneyPack", index)
	if not productId or not tryClaim(player, "Cash") then
		return
	end
	MonetizationService.PromptPurchaseById(player, productId)
end

-- A guard just caught the player. guardChaseSpeed is that guard's chase speed
-- (studs/s); carryModifier is the CarrySpeedConfig slowdown of the egg they
-- were holding (1 empty-handed). WalkSpeedService scales their WalkSpeed by
-- it, so the stat has to cover the slowdown too - otherwise a heavy-egg
-- carrier would look fast enough on paper and still get caught.
function PainPointOffersService.OfferStrength(player: Player, guardChaseSpeed: number, carryModifier: number, delay: number?)
	local strength = DataManager.Get(player, "Strength")
	if strength == nil then
		return
	end

	local targetWalkSpeed = (guardChaseSpeed + PainPointOffersConfig.OUTRUN_MARGIN) / carryModifier
	local needed = WalkSpeedConfig.ComputeStrengthForWalkSpeed(targetWalkSpeed) - strength
	local index = pickPack(player, "Strength", function(amount)
		return amount >= needed
	end)

	-- Still gated on a real ProductId: a popup whose tap can't prompt anything
	-- would just be a dead button.
	if not getProductId("StrengthPack", index) or not tryClaim(player, "Strength") then
		return
	end

	-- The amount the popup shows. PacksService works it out again at
	-- fulfilment, so a slow decision is paid at the rate they have then.
	local amount = PacksConfig.GetAmount("Strength", index, RewardsService.GetProgress(player))

	task.delay(delay or 0, function()
		if player.Parent == Players then
			Net:RemoteEvent(RemoteConfig.Monetization.ShowStrengthOffer.Name):FireClient(player, index, amount)
		end
	end)
end

function PainPointOffersService.Start(Services)
	IndexService = Services.IndexService
	RewardsService = Services.RewardsService

	Players.PlayerRemoving:Connect(function(player)
		lastOfferAt[player] = nil
		lastAnyOfferAt[player] = nil
	end)
end

return PainPointOffersService
