--[[
	PainPointOffersConfig

	Tuning for PainPointOffersService: the pack offers made at the moment a
	player hits a wall (caught by a guard -> a Strength pack, "Not Enough Money" ->
	a Cash pack) instead of waiting for them to find the Shop on their own.
	Which pack is offered is worked out from PacksConfig; this file paces how
	often offers can appear and how the Strength one presents itself.

	The two arrive differently on purpose. A Cash offer follows a failed
	purchase, so the player is standing at a sign in their own base and a Robux
	dialog is fine there. A Strength offer follows a guard catch, mid-chase, where
	a dialog would cover the screen and swallow their input - so it slides in as
	HUD.PurchaseStrengthPopup (PurchaseStrengthPopupController) and only prompts the
	product if they actually tap it.
]]

local PainPointOffersConfig = {}

-- Seconds before the same kind of offer can prompt the same player again.
PainPointOffersConfig.Cooldowns = {
	Strength = 10,
	Cash = 2,
}

-- Minimum seconds between any two pain-point prompts, whatever the kind - so
-- a catch right after a failed upgrade doesn't stack a second prompt.
PainPointOffersConfig.GLOBAL_COOLDOWN = 2

-- How far a player has to have got before any offer can prompt them, on top of
-- the tutorial being done: an EggsConfig.AreaOrder key they must have reached,
-- judged by IndexService.GetBestArea (the furthest area they've ever hatched an
-- animal from). A first-timer still learning that "Not Enough Money" means
-- "go chop more wood" is never interrupted by a Robux dialog; someone who has
-- run the whole loop - steal, carry home, hatch - knows what a pack buys.
--
-- Unlike a per-session timer this follows the player, so hopping servers doesn't
-- hand them another quiet window. "GreenFields" (the first area) turns the gate
-- off, which is also how to test every offer without waiting.
PainPointOffersConfig.MIN_AREA = "WetLands"

-- Seconds between a guard catch and its Strength offer, so the knockback and red
-- flash land before the popup slides in.
PainPointOffersConfig.CAUGHT_PROMPT_DELAY = 1

-- The Strength offer's popup (HUD.PurchaseStrengthPopup): it slides down from above
-- the screen, bobs there under the Floaty tag while the player decides, then
-- flies back up. Tapping it is what prompts the dev product, so these numbers
-- are the whole window they have to notice and hit it.
PainPointOffersConfig.Popup = {
	SLIDE_IN_TIME = 0.35,
	FLOAT_TIME = 3, -- seconds bobbing at rest before it leaves on its own
	SLIDE_OUT_TIME = 0.3,
	-- Extra height, as a fraction of the screen, that the popup parks above its
	-- own top edge while hidden - clears a phone's notch and any overshoot.
	HIDDEN_MARGIN_SCALE = 0.05,
}

-- WalkSpeed (studs/s) the player has to beat the catching guard's chase speed
-- by. Covers the +1 close-range bonus EggGuardsService.stepChase adds on top of
-- the guard's own WalkSpeed, so the offered pack actually outruns it.
PainPointOffersConfig.OUTRUN_MARGIN = 2

return PainPointOffersConfig
