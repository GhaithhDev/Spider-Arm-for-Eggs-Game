--[[
	Migrations

	Moves saved data that was written under an old name over to its new one,
	on load, before anything reads the profile, so a rename keeps the
	player's progress and purchases instead of starting again from the
	template's defaults.

	Run right after profile:Reconcile(), which has already put each new key in
	at its template value: a number moved over replaces it when it's the
	larger one (a profile can't have earned the new key yet if it still has
	the old one), and the old key is removed so it isn't synced to the client
	as a stray value.
]]

local Migrations = {}

-- Renamed on 2026-12-02, when the treadmill became the spider-arm training
-- station: the Speed stat became Strength (it drives WalkSpeed and unlocks
-- arms), and every name built on it followed.

-- Root keys: old -> new.
local RENAMED_KEYS: { [string]: string } = {
	Speed = "Strength",
	TreadmillLevel = "StationLevel",
	SpeedBoostExpiresAt = "StrengthBoostExpiresAt",
	SpeedBoostTierExpiresAt = "StrengthBoostTierExpiresAt",
}

-- OwnedPasses keys are "<Category>_<Id>" (MonetizationService): the Speed
-- Pass tiers' category was renamed.
local RENAMED_PASS_PREFIXES: { [string]: string } = {
	SpeedPass_ = "StrengthPass_",
}

-- Reward types saved inside prizes not yet paid (FreeGiftPending).
local RENAMED_REWARD_TYPES: { [string]: string } = {
	Speed = "Strength",
	SpeedMinutes = "StrengthMinutes",
	SpeedBoost = "StrengthBoost",
}

local function MoveKey(data: { [string]: any }, oldKey: string, newKey: string)
	local old = data[oldKey]
	if old == nil then
		return
	end
	local current = data[newKey]
	if typeof(old) == "number" and typeof(current) == "number" then
		data[newKey] = math.max(old, current)
	elseif current == nil then
		data[newKey] = old
	end
	data[oldKey] = nil
end

local function MigratePasses(owned: any)
	if typeof(owned) ~= "table" then
		return
	end
	local moves = {}
	for key in owned do
		for oldPrefix, newPrefix in RENAMED_PASS_PREFIXES do
			if typeof(key) == "string" and key:sub(1, #oldPrefix) == oldPrefix then
				moves[key] = newPrefix .. key:sub(#oldPrefix + 1)
			end
		end
	end
	for oldKey, newKey in moves do
		owned[newKey] = owned[newKey] or owned[oldKey]
		owned[oldKey] = nil
	end
end

local function MigratePendingRewards(pending: any)
	if typeof(pending) ~= "table" then
		return
	end
	for _, entry in pending do
		local reward = typeof(entry) == "table" and entry.Reward
		if typeof(reward) == "table" and typeof(reward.Type) == "string" then
			reward.Type = RENAMED_REWARD_TYPES[reward.Type] or reward.Type
		end
	end
end

function Migrations.Apply(data: { [string]: any })
	for oldKey, newKey in RENAMED_KEYS do
		MoveKey(data, oldKey, newKey)
	end
	MigratePasses(data.OwnedPasses)
	MigratePendingRewards(data.FreeGiftPending)
end

return Migrations
