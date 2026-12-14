--[[
	DailyRewardsConfig

	One reward per day of a 7-day streak. The next day unlocks
	ClaimCooldownSeconds after the last claim; going longer than
	StreakResetSeconds without claiming drops the player back to Day 1, and
	claiming Day 7 wraps the cycle back to Day 1.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggsConfig = require(ReplicatedStorage.Shared.Configs.EggsConfig)
local AnimalsConfig = require(ReplicatedStorage.Shared.Configs.AnimalsConfig)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)
local PlayerProgress = require(ReplicatedStorage.Shared.Modules.PlayerProgress)

-- Cash / Strength / Egg / Pet are fixed. The rest scale with the player
-- (PlayerProgress), so a reward is worth the same effort at every stage and a
-- fresh server's playtime tiers can't be farmed into a skip:
--   CashMinutes / StrengthMinutes - Minutes of their income / training station Strength,
--     never less than Amount (a brand-new player earns nothing yet)
--   AreaEgg / AreaPet - rolled from their best area; RareOdds multiplies the
--     weight of its two rarest eggs (EggsConfig.GetRandomEgg)
-- Resolve turns a scaled reward into the fixed one it pays right now.
--
-- The two area kinds are rolled once, up front, by RewardsService.RollReward
-- and handed to the client as plain Egg / Pet rewards, so a card shows the
-- exact creature the claim will pay. The Cash and Strength kinds stay scaled and
-- are resolved client-side every time PlayerProgress moves.
-- MoneyBoost and StrengthBoost pay no stat at all, they start a timed multiplier
-- on passive pet income (MoneyBoostService) or training station Strength
-- (StrengthBoostService). FreezeGuards banks free uses of the FreezeGuards dev
-- product (FreezeGuardsService). Resolve leaves all three alone since none of
-- them is worth an amount that scales with progress.
export type DailyReward = {
	Type: "Cash" | "Strength" | "Egg" | "Pet" | "CashMinutes" | "StrengthMinutes" | "AreaEgg" | "AreaPet" | "MoneyBoost" | "StrengthBoost" | "FreezeGuards",
	Amount: number?, -- Cash / Strength / FreezeGuards; the minimum for CashMinutes / StrengthMinutes
	Minutes: number?, -- CashMinutes / StrengthMinutes
	DurationMinutes: number?, -- MoneyBoost / StrengthBoost; how long the multiplier runs
	Multiplier: number?, -- MoneyBoost / StrengthBoost; nil = x2
	RareOdds: number?, -- AreaEgg / AreaPet; nil = normal odds
	Area: string?, -- AreaEgg / AreaPet, filled in by Resolve
	Name: string?, -- Egg: key of EggsConfig.Eggs, Pet: key of AnimalsConfig.Pets
	Scale: number?, -- Egg / Pet; nil rolls one via EggsConfig.RollGlobalScalePercent
	Image: string?, -- every kind but Egg / Pet, which use their config Image
}

local DailyRewardsConfig = {}

DailyRewardsConfig.ClaimCooldownSeconds = 24 * 60 * 60
DailyRewardsConfig.StreakResetSeconds = 48 * 60 * 60

-- Opens the frame once per session shortly after joining if a reward is ready
-- (only after the tutorial is done, so it never sits on top of it).
DailyRewardsConfig.AutoOpenOnJoin = true
DailyRewardsConfig.AutoOpenDelaySeconds = 3

DailyRewardsConfig.Rewards = {
	[1] = { Type = "CashMinutes", Minutes = 5, Amount = 3_000, Image = "rbxassetid://108701568917800" },
	[2] = { Type = "StrengthMinutes", Minutes = 10, Amount = 2_000, Image = "rbxassetid://72395019481669" },
	[3] = { Type = "AreaEgg", RareOdds = 2 },
	[4] = { Type = "CashMinutes", Minutes = 10, Amount = 10_000, Image = "rbxassetid://79110240248425" },
	[5] = { Type = "StrengthMinutes", Minutes = 20, Amount = 5_000, Image = "rbxassetid://138769738525923" },
	[6] = { Type = "AreaEgg", RareOdds = 3 },
	[7] = { Type = "AreaPet", RareOdds = 10 },
} :: { DailyReward }

DailyRewardsConfig.DayCount = #DailyRewardsConfig.Rewards

-- What a reward pays this player right now: CashMinutes / StrengthMinutes become
-- a plain Cash / Strength Amount and AreaEgg / AreaPet learn their Area. Fixed
-- rewards come back unchanged. Both the card labels and the claim go through
-- this, so they can't disagree beyond a second-old income figure.
function DailyRewardsConfig.Resolve(reward: DailyReward, progress: PlayerProgress.Progress): DailyReward
	if reward.Type == "CashMinutes" or reward.Type == "StrengthMinutes" then
		local isCash = reward.Type == "CashMinutes"
		local perSecond = if isCash then progress.IncomePerSecond else progress.StrengthPerSecond
		return {
			Type = if isCash then "Cash" else "Strength",
			Amount = math.max(reward.Amount or 0, math.floor(perSecond * 60 * (reward.Minutes or 0))),
			Image = reward.Image,
		}
	elseif reward.Type == "AreaEgg" or reward.Type == "AreaPet" then
		local resolved = table.clone(reward)
		resolved.Area = if EggsConfig.EggsPerArea[progress.BestArea] then progress.BestArea else PlayerProgress.DEFAULT_AREA
		return resolved
	end
	return reward
end

-- Image and label for a reward, shared by the client cards and the server's
-- claim notification so both describe the reward the same way. Pass scaled
-- rewards through Resolve first; unresolved ones still get a sensible label.
function DailyRewardsConfig.GetDisplay(reward: DailyReward): (string, string)
	if reward.Type == "Cash" then
		return reward.Image or "", `+{NumberFormat.Format(reward.Amount or 0)} Cash`
	elseif reward.Type == "Strength" then
		return reward.Image or "", `+{NumberFormat.Format(reward.Amount or 0)} Strength`
	elseif reward.Type == "CashMinutes" then
		return reward.Image or "", `{reward.Minutes} min of Cash`
	elseif reward.Type == "StrengthMinutes" then
		return reward.Image or "", `{reward.Minutes} min of Strength`
	elseif reward.Type == "MoneyBoost" then
		return reward.Image or "", `x{reward.Multiplier or 2} Money for {reward.DurationMinutes or 0} min`
	elseif reward.Type == "StrengthBoost" then
		return reward.Image or "", `x{reward.Multiplier or 2} Strength for {reward.DurationMinutes or 0} min`
	elseif reward.Type == "FreezeGuards" then
		local amount = reward.Amount or 1
		return reward.Image or "", if amount == 1 then "Free Freeze Guards" else `{amount} Free Freeze Guards`
	elseif reward.Type == "Egg" then
		local egg = reward.Name and EggsConfig.Eggs[reward.Name]
		return (egg and egg.Image) or reward.Image or "", reward.Name or "Egg"
	elseif reward.Type == "Pet" then
		local pet = reward.Name and AnimalsConfig.Pets[reward.Name]
		return (pet and pet.Image) or reward.Image or "", reward.Name or "Pet"
	elseif reward.Type == "AreaEgg" or reward.Type == "AreaPet" then
		-- Fallback only: these are decided up front by RewardsService.RollReward
		-- and reach the cards as plain Egg / Pet rewards, so this runs only
		-- before a roll has arrived. It names the area's rarest egg / pet rather
		-- than the area itself - an area key ("OceanDepths") is not a label, and
		-- a card must never picture one creature while naming something else.
		local area = reward.Area or PlayerProgress.DEFAULT_AREA
		local rarestEgg = EggsConfig.GetRarestEggs(area, 1)[1]
		if reward.Type == "AreaEgg" then
			local egg = rarestEgg and EggsConfig.Eggs[rarestEgg]
			return (egg and egg.Image) or "", rarestEgg or "Egg"
		end
		local petName = rarestEgg and AnimalsConfig.PetForEgg[rarestEgg]
		local pet = petName and AnimalsConfig.Pets[petName]
		return (pet and pet.Image) or "", petName or "Pet"
	end
	return "", "?"
end

return DailyRewardsConfig
