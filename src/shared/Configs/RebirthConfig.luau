local RebirthConfig = {}

export type Tier = {
	StrengthRequired: number,
	Multiplier: number,
}

-- Rebirths[n] is the n-th rebirth: the Strength stat the player must have reached
-- to perform it, and the training station Strength multiplier they keep once it's done.
-- A rebirth resets Strength back to a new player's, so each StrengthRequired is
-- re-earned from scratch with the previous tier's Multiplier helping.
RebirthConfig.Rebirths = {
	[1] = { StrengthRequired = 100_000, Multiplier = 1.5 },
	[2] = { StrengthRequired = 500_000, Multiplier = 2 },
	[3] = { StrengthRequired = 2_500_000, Multiplier = 2.5 },
	[4] = { StrengthRequired = 10_000_000, Multiplier = 3 },
	[5] = { StrengthRequired = 50_000_000, Multiplier = 4 },
	[6] = { StrengthRequired = 250_000_000, Multiplier = 5 },
	[7] = { StrengthRequired = 1_000_000_000, Multiplier = 6 },
	[8] = { StrengthRequired = 5_000_000_000, Multiplier = 8 },
	[9] = { StrengthRequired = 20_000_000_000, Multiplier = 10 },
	[10] = { StrengthRequired = 50_000_000_000, Multiplier = 12 },
} :: { [number]: Tier }

RebirthConfig.MAX_REBIRTHS = #RebirthConfig.Rebirths

-- The training station multiplier for a player who has done `rebirths` rebirths.
function RebirthConfig.GetMultiplier(rebirths: number): number
	if rebirths <= 0 then
		return 1
	end
	return RebirthConfig.Rebirths[math.min(rebirths, RebirthConfig.MAX_REBIRTHS)].Multiplier
end

-- The rebirth a player who has done `rebirths` would do next, nil once maxed.
function RebirthConfig.GetNext(rebirths: number): Tier?
	return RebirthConfig.Rebirths[rebirths + 1]
end

return RebirthConfig
