--[[
	StrengthMilestonesConfig

	What Strength unlocks. Strength is the training XP: it only ever adds up
	(a rebirth aside), and passing a milestone unlocks the next spider arm or
	the next "steal N eggs at once" stage for good. StrengthMilestonesService
	applies them on the server (the SpiderArmCount and CarryCapacity player
	attributes); the HUD's bars read the same lists for "3rd Arm: 500 / 1K".
]]

local StrengthMilestonesConfig = {}

export type Milestone = { Strength: number, Count: number }

-- Arms a player starts with, before any milestone (SpiderArmsConfig.START_ARMS
-- must match), and each extra arm's Strength threshold, in order.
StrengthMilestonesConfig.BASE_ARMS = 2
StrengthMilestonesConfig.Arms = {
	{ Strength = 500, Count = 3 },
	{ Strength = 1_000, Count = 4 },
	{ Strength = 10_000, Count = 5 },
	{ Strength = 100_000, Count = 6 },
	{ Strength = 1_000_000, Count = 7 },
	{ Strength = 10_000_000, Count = 8 },
} :: { Milestone }

-- Eggs carried at once before any milestone (EggCarryConfig.Capacity must
-- match), and each "steal N at once" stage's Strength threshold, in order.
StrengthMilestonesConfig.BASE_CARRY = 1
-- Player attribute holding the eggs-at-once count, set by the server.
StrengthMilestonesConfig.CARRY_ATTRIBUTE = "CarryCapacity"
StrengthMilestonesConfig.Carry = {
	{ Strength = 2_500, Count = 2 },
	{ Strength = 50_000, Count = 3 },
	{ Strength = 500_000, Count = 4 },
	{ Strength = 5_000_000, Count = 5 },
} :: { Milestone }

-- Toasts when training unlocks something ({ordinal} is "3rd", {count} is 3).
StrengthMilestonesConfig.ARM_UNLOCKED_TEXT = "{ordinal} Arm unlocked!"
StrengthMilestonesConfig.CARRY_UNLOCKED_TEXT = "You can now steal {count} eggs at once!"

-- The HUD's two bars while training (StrengthBarsController). {count},
-- {ordinal}, {current} and {needed} are filled in.
StrengthMilestonesConfig.Bars = {
	STAGE_UNLOCK_TEXT = "UNLOCKS: STEAL {count} AT ONCE!", -- over the stage bar
	ALL_STAGES_TEXT = "ALL STAGES UNLOCKED!",
	STAGE_AMOUNT_TEXT = "{current} / {needed}", -- inside the stage bar
	ARM_TEXT = "{ordinal} Arm: {current} / {needed}", -- inside the arm bar
	ALL_ARMS_TEXT = "All Arms Unlocked!",
	MAX_TEXT = "MAX", -- the stage bar's amount once every stage is reached
	FILL_TIME = 0.25, -- seconds a bar's fill takes to catch up with a gain
}

-- "1st", "2nd", "3rd", "4th"... for "3rd Arm".
function StrengthMilestonesConfig.Ordinal(n: number): string
	local lastTwo = n % 100
	local suffix = "th"
	if lastTwo < 11 or lastTwo > 13 then
		suffix = ({ "st", "nd", "rd" })[n % 10] or "th"
	end
	return `{n}{suffix}`
end

-- The count `strength` has unlocked from `list`, starting at `base`.
function StrengthMilestonesConfig.CountFor(list: { Milestone }, base: number, strength: number): number
	local count = base
	for _, milestone in list do
		if strength < milestone.Strength then
			break
		end
		count = milestone.Count
	end
	return count
end

-- The next milestone `strength` hasn't reached yet, and the threshold of the
-- one before it (0 for the first) so a bar can fill from there; nil when
-- every milestone is reached.
function StrengthMilestonesConfig.Next(list: { Milestone }, strength: number): (Milestone?, number)
	local previous = 0
	for _, milestone in list do
		if strength < milestone.Strength then
			return milestone, previous
		end
		previous = milestone.Strength
	end
	return nil, previous
end

return StrengthMilestonesConfig
