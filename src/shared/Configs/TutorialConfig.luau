local TutorialConfig = {}

-- Order the client walks through; TutorialService builds each player's progress table
-- from this list, so adding a section here is all it takes server-side (plus a
-- CompleteSection call wherever it is achieved). The last two are UI steps: the
-- server hands the player the cash they need when each becomes active
-- (TutorialService's activation hooks) and the client spotlights the button.
TutorialConfig.Sections = {
	"Steal", -- CarryEggsService: an egg picked up
	"Escape", -- ZoneTrackerService: made it back to the bases with an egg
	"PlaceEgg", -- GrowingEggsService: egg placed in the base
	"WaitEgg", -- GrowingEggsService: that egg is ready to hatch
	"HatchEgg", -- InventoryService: hatched animal granted
	"PlacePet", -- AnimalsService: animal placed in the pen
	"Station", -- TrainingStationService: player put on their training station
	"BuyTrail", -- TrailsAndAurasService: a trail granted (cheapest unowned one's cost is given first)
	"DailyReward", -- DailyRewardsService: a reward claimed (skipped when none is claimable)
}

-- Banner text (Main.Frames.Tutorial). WaitEgg gets the live countdown appended.
TutorialConfig.Text = {
	Steal = "Steal an egg!",
	Escape = "Escape back to your base with the egg!",
	PlaceEgg = "Bring the egg home and place it in your base.",
	WaitEgg = "Wait for the egg to hatch",
	HatchEgg = "Hatch the egg!",
	PlacePet = "Place your pet in your pen.",
	Station = "Punch the targets at your station to get stronger!",
	BuyTrail = "Buy a new trail at the Trail Shop!",
	DailyReward = "Claim your daily reward!",
}

-- Banner text while a UI section is done but its frame is still open: the X is
-- spotlit and the next section waits for the frame to close.
TutorialConfig.CloseText = {
	BuyTrail = "Close the shop to continue",
	DailyReward = "Close the rewards to continue",
}

-- Label under the ObjectiveIndicator arrow. Sections without one get no indicator.
TutorialConfig.IndicatorLabel = {
	Steal = "Steal this egg",
	Escape = "Escape here",
	PlaceEgg = "Place the egg here",
	HatchEgg = "Hatch this egg",
	PlacePet = "Place your pet here",
	Station = "Train here",
	BuyTrail = "Trail Shop",
}

TutorialConfig.TargetRefreshInterval = 0.25 -- seconds between nearest-egg re-picks
TutorialConfig.ReopenDelay = 1.5 -- seconds before a frame the tutorial opened itself (DailyRewards) is reopened after being closed early

return TutorialConfig
