local ZoneConfig = require(script.Parent.ZoneConfig)

local PlotConfig = {}

PlotConfig.OWNER_ATTRIBUTE = "Owner"
-- Client-only attribute HidePetsController puts on each part it hides, holding
-- the part's own Transparency so showing the pet again restores it exactly.
PlotConfig.HIDDEN_PET_TRANSPARENCY_ATTRIBUTE = "HidePetsOriginalTransparency"
PlotConfig.UNOWNED_OWNER_ID = 0
PlotConfig.DEFAULT_UPGRADE_LEVEL = "1"

-- The "Your Pen!" icon over the local player's base (PlotController) guides
-- them home. It shows only while they're more than ICON_EDGE_PADDING studs
-- outside the base, in the hub (this ZoneConfig zone, not the egg areas), and
-- not training on their station.
PlotConfig.ICON_ZONE = ZoneConfig.Zones.Bases
PlotConfig.ICON_EDGE_PADDING = 15
PlotConfig.ICON_ACTION_DEBOUNCE = 0.5
PlotConfig.ICON_TWEEN_INFO = TweenInfo.new(0.4)
PlotConfig.ICON_SIZE = UDim2.fromScale(20, 20)
PlotConfig.ICON_HIDDEN_SIZE = UDim2.fromOffset(0, 0)
PlotConfig.ICON_WORLD_OFFSET = Vector3.new(0, -5, 0)

-- How far above the base's bounding box the player still counts as in it
-- (PlotController.InBaseChanged).
PlotConfig.IN_BASE_HEIGHT_PADDING = 10

return PlotConfig
