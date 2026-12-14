--[[
	TrainingStationConfig

	The training station on each plot (it replaced the treadmill): a booth of
	targets the player's spider arms punch. Standing in its ring puts the
	owner on it; every HIT_INTERVAL one arm lands a punch and pays Strength.
	One Studio-built model (Assets.BaseModels.TrainingStation) serves every
	level: a level recolours its parts by role (each part's ColorRole
	attribute) instead of swapping the model.

	Ported from Throw Food's PullUpBarConfig (lock, ring, transitions, x2) and
	the old TreadmillConfig (levels, upgrade costs, x2 numbers).
]]

local TrainingStationConfig = {}

TrainingStationConfig.MAX_LEVEL = 7

export type Level = {
	UpgradeCost: number?, -- Cash to upgrade INTO this level (level 1 is the start)
	StrengthPerSecond: number, -- Strength gained per second on the station (paid per hit)
	DisplayName: string, -- shown on the upgrade popup and sign
	Colors: { [string]: Color3 }, -- part colour per ColorRole attribute
}

-- Strength/s per level keeps the treadmill's balance (WalkSpeedConfig and the
-- arm milestones are tuned against it). Colors: Floor (the stand), Frame
-- (posts and beams), Wall (the target board), Roof, Accent (trim and lantern).
-- Targets keep their own red/white rings on every level.
TrainingStationConfig.Levels = {
	[1] = {
		StrengthPerSecond = 2,
		DisplayName = "Wooden",
		Colors = {
			Floor = Color3.fromRGB(124, 84, 52), Frame = Color3.fromRGB(150, 98, 58),
			Wall = Color3.fromRGB(176, 122, 76), Roof = Color3.fromRGB(214, 112, 46), Accent = Color3.fromRGB(240, 196, 92),
		},
	},
	[2] = {
		UpgradeCost = 12_000,
		StrengthPerSecond = 6,
		DisplayName = "Stone",
		Colors = {
			Floor = Color3.fromRGB(110, 112, 118), Frame = Color3.fromRGB(138, 140, 146),
			Wall = Color3.fromRGB(164, 166, 172), Roof = Color3.fromRGB(92, 96, 108), Accent = Color3.fromRGB(206, 208, 214),
		},
	},
	[3] = {
		UpgradeCost = 100_000,
		StrengthPerSecond = 20,
		DisplayName = "Iron",
		Colors = {
			Floor = Color3.fromRGB(72, 78, 88), Frame = Color3.fromRGB(96, 104, 116),
			Wall = Color3.fromRGB(128, 138, 152), Roof = Color3.fromRGB(58, 92, 140), Accent = Color3.fromRGB(176, 190, 206),
		},
	},
	[4] = {
		UpgradeCost = 600_000,
		StrengthPerSecond = 60,
		DisplayName = "Gold",
		Colors = {
			Floor = Color3.fromRGB(168, 120, 36), Frame = Color3.fromRGB(214, 164, 46),
			Wall = Color3.fromRGB(240, 196, 72), Roof = Color3.fromRGB(196, 72, 48), Accent = Color3.fromRGB(255, 232, 140),
		},
	},
	[5] = {
		UpgradeCost = 6_000_000,
		StrengthPerSecond = 200,
		DisplayName = "Emerald",
		Colors = {
			Floor = Color3.fromRGB(28, 110, 70), Frame = Color3.fromRGB(38, 150, 92),
			Wall = Color3.fromRGB(70, 196, 126), Roof = Color3.fromRGB(20, 84, 64), Accent = Color3.fromRGB(176, 255, 204),
		},
	},
	[6] = {
		UpgradeCost = 100_000_000,
		StrengthPerSecond = 700,
		DisplayName = "Ruby",
		Colors = {
			Floor = Color3.fromRGB(120, 20, 40), Frame = Color3.fromRGB(170, 30, 56),
			Wall = Color3.fromRGB(214, 58, 84), Roof = Color3.fromRGB(86, 16, 34), Accent = Color3.fromRGB(255, 170, 186),
		},
	},
	[7] = {
		UpgradeCost = 1_600_000_000,
		StrengthPerSecond = 2500,
		DisplayName = "Crystal",
		Colors = {
			Floor = Color3.fromRGB(70, 96, 190), Frame = Color3.fromRGB(104, 140, 236),
			Wall = Color3.fromRGB(150, 196, 255), Roof = Color3.fromRGB(150, 90, 230), Accent = Color3.fromRGB(220, 240, 255),
		},
	},
} :: { [number]: Level }

------------------------------------------------------------------------
-- Training
------------------------------------------------------------------------

-- Seconds between punches while on the station. Each punch pays
-- StrengthPerSecond * HIT_INTERVAL, so the rate per second doesn't change.
TrainingStationConfig.HIT_INTERVAL = 0.5

-- Set by the server on the training character, so every client can play its
-- punches: the plot number of the station it's on, and a counter that goes
-- up by one per paid hit.
TrainingStationConfig.STATION_ATTRIBUTE = "TrainingStation"
TrainingStationConfig.HITS_ATTRIBUTE = "StationHits"

-- How an arm punches (client SpiderArmTrainMode), on every client watching.
-- Between punches each claw waits at its own guard spot in front of the
-- chest (SpiderArmsConfig.Slots[n].Guard, fanned out so claws don't overlap);
-- on a hit it pulls back, strikes the target with its prongs open, grips it,
-- and comes back. A strike lands STRIKE_TIME + WINDUP_TIME after the server's
-- hit, so keep those short.
TrainingStationConfig.Punch = {
	-- Studs each waiting claw bobs about. Neighbouring guard spots leave ~0.3
	-- studs between claws, so keep this small or they bump while waiting.
	GUARD_SWAY = 0.1,
	GUARD_SWAY_SPEED = 2.5, -- how fast the bob wanders (noise steps per second)
	WINDUP_TIME = 0.07, -- seconds pulling back before the strike
	WINDUP_PULL = 1.4, -- studs the claw pulls back toward the body
	STRIKE_TIME = 0.08, -- seconds from the pull-back to the target (accelerating)
	HOLD_TIME = 0.09, -- seconds gripping the target after the hit
	RETRACT_TIME = 0.22, -- seconds back to guard (easing out)
	FACE_STANDOFF = 0.3, -- studs off the target's face the claw's tip stops
	-- Targets within this many studs of the middle (sideways) are fair game for
	-- arms on either side; the rest only for arms on their own side.
	CENTRE_WIDTH = 1.5,
}

-- What a landed punch looks and sounds like (client StationHitFeedback):
-- the target is knocked back and springs into place, a burst flies off its
-- face, and the trainee (only) hears a thump at a random pitch.
TrainingStationConfig.Hit = {
	KNOCK = 0.35, -- studs the target is pushed back
	KNOCK_TIME = 0.35, -- seconds springing back into place (Elastic out)
	BURST = "StationHitBurst", -- Shared.Assets.VFX.<name>, a VFXUtils burst fired out of the face
	BURST_SCALE = 1, -- particle count multiplier
	FX_DISTANCE = 80, -- studs from the camera within which other players' hits show
	SOUND = "Punch", -- SoundService.SFX.<path>, the local trainee's hits only
	SOUND_PITCH = NumberRange.new(0.9, 1.15),
	SOUND_VOLUME = 0.6,
}

-- Synced through DataManager.SyncToClient into Player.PlayerData.<name>.
TrainingStationConfig.ON_STATION_VALUE = "OnStation"
TrainingStationConfig.X2_ACTIVE_VALUE = "StationX2Active"

------------------------------------------------------------------------
-- Getting on and off
------------------------------------------------------------------------

-- Plot markers under Workspace.Functional.BaseItemsSpawnCFrames.<plot>: where
-- the station stands (its model pivots onto this marker) and its upgrade sign.
TrainingStationConfig.STATION_MARKER = "StationCFrame"
TrainingStationConfig.SIGN_MARKER = "UpgradeStationSignCFrame"

-- A plot owner within TRIGGER_RADIUS studs (measured flat) of the station's
-- Stand point is put on it. The owner sees that circle as a dashed ring
-- (Assets.BaseModels.StationRangeRing) on the floor round the Stand.
TrainingStationConfig.TRIGGER_RADIUS = 5
-- Studs a held trainee may drift sideways before being put back on the Stand.
TrainingStationConfig.DRIFT_TOLERANCE = 0.05
-- Seconds after getting off before the ring can put the player back on.
TrainingStationConfig.RELEASE_COOLDOWN = 1
-- Getting off (the HUD's STOP button, or jump) stands the player this many
-- studs in front of the Stand, facing away from the targets. Keep it above
-- TRIGGER_RADIUS or the ring puts them straight back on.
TrainingStationConfig.EXIT_DISTANCE = 8

-- Circle transitions round getting on and off: Time to cover the screen (and
-- to open again), Hold covered in between. The server moves the player once
-- the screen is covered, plus half the hold for the trip to the client.
TrainingStationConfig.ENTER_TRANSITION = { Time = 0.35, Hold = 0.2 }
TrainingStationConfig.EXIT_TRANSITION = { Time = 0.3, Hold = 0.1 }

------------------------------------------------------------------------
-- Upgrade moment
------------------------------------------------------------------------

-- When a station levels up (on every client watching that plot), it puffs up
-- under a white glow, takes the new level's colours at the peak, then
-- springs back to size while the glow fades.
TrainingStationConfig.LEVEL_UP = {
	POP_SCALE = 1.15, -- model scale at the peak of the puff
	POP_TIME = 0.15, -- seconds up to the peak (Quad out)
	SETTLE_TIME = 0.5, -- seconds back to normal size (Elastic out)
	GLOW_COLOR = Color3.new(1, 1, 1), -- the flash's Highlight colour (fill and outline)
	GLOW_TRANSPARENCY = 0.35, -- Highlight fill transparency at the flash (1 = none)
	GLOW_OUTLINE_TRANSPARENCY = 0, -- Highlight outline transparency at the flash
	GLOW_TIME = 0.6, -- seconds for the glow to fade after the peak
}

------------------------------------------------------------------------
-- Tap-to-boost (x2)
------------------------------------------------------------------------

-- While on the station, Main.Frames.X2Station pops in at a random spot near
-- screen centre and swings until pressed; a press makes the arms punch
-- MULTIPLIER times as often (so Strength comes MULTIPLIER times as fast) for
-- DURATION. The server enforces the
-- reappear gap too, minus a little latency slack, so a spammed remote can't
-- hold the boost up.
TrainingStationConfig.X2Boost = {
	MULTIPLIER = 2,
	DURATION = 5, -- seconds the boost lasts
	REAPPEAR_DELAY = 2, -- seconds after a boost ends before the button shows again (the server holds to it too)
	FIRST_APPEAR_DELAY = 1, -- seconds after getting on before the first show
	RETRY_DELAY = 1, -- if a press never turns into a boost (server rejected), re-show after this
	SERVER_COOLDOWN_TOLERANCE = 0.25, -- seconds of slack the server gives the client's reappear timer

	-- Button placement: random offset (fraction of the screen) around the centre.
	SPAWN_OFFSET = Vector2.new(0.2, 0.15),
	POP_IN_TIME = 0.3, -- UIScale 0 -> 1, Back/Out
	POP_OUT_TIME = 0.2, -- UIScale 1 -> 0, Back/In
	ROTATION_ANGLE = 25, -- swings -angle <-> +angle
	ROTATION_TIME = 0.6, -- one half-swing, Sine/InOut, repeating + reversing forever

	HIGHLIGHT_COLOR = Color3.fromRGB(0, 170, 255),
	HIGHLIGHT_FILL_TRANSPARENCY = 0.6,
	HIGHLIGHT_OUTLINE_TRANSPARENCY = 0,

	-- SoundService.SFX names: the press, then the boost a moment later.
	PRESS_SOUND = "Click",
	BOOST_SOUND = "StrengthBoost",
	BOOST_SOUND_DELAY = 0.1, -- seconds between the two
}

return TrainingStationConfig
