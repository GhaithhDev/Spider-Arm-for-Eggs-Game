-- "+X [strength]" collect effect (see client UIEffects/StrengthCollect). When a UFO
-- abduction or the training station grants Strength, frames burst out around the source and
-- fly into HUD.Stats.Strength, which pops and shakes as each one lands while the
-- counter ticks up. The grant is split evenly between a source's frames, and each
-- frame shows its share. Other Strength gains play no effect.
return {
	-- Passed to Shared.Packages.CollectEffect as Config (see CollectEffect.Defaults for every key).
	Effect = {
		MaxFrames = 30,
		SpawnStagger = 0.03,
		ScatterRadius = 120,
		FrameHeight = 70,
		HopHeight = 50,
		HopTime = 0.35,
		FlyTime = 0.55,
		FlyTimeVariance = 0.15,
		CurveBend = 160,
		EndScale = 0.6,
		PopScale = 1.25,
		PopTime = 0.25,
		ShakePixels = 4,
		ShakeTime = 0.15,
	},

	-- Frames per grant, by source.
	UFO = { Frames = 12 },
	Station = { Frames = 1, BurstSound = false }, -- a grant every punch; no burst sound each time

	-- SoundService.SFX child names; "" or a missing child is skipped.
	Sounds = {
		Burst = "StrengthBoost",
		Land = "UI_Tick",
		LandMinInterval = 0.05,
	},
}
