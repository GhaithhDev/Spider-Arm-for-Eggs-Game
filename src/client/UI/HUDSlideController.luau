--[[
	HUDSlideController

	The HUD leaving and coming back. HideHUDController used to flip HUD.Enabled,
	which made the whole HUD pop out of existence in a frame; this slides each
	element off its nearest screen edge instead - left icons left, teleport up,
	the monetization buttons up-right, the stats down-left, and so on.

	Enabled is still used, it just moves to the ends of the animation: false once
	the slide out has landed, true at the instant the slide in starts. That keeps
	a hidden HUD free to render and unable to take a click.

	The hidden state is "disabled, everything back at its resting position", not
	"disabled, everything parked off screen". Snapping the elements home as the
	slide out finishes is what keeps this from fighting everyone else who owns a
	HUD element's Position: ActiveIconsBar retimes Night/Morning between its
	two authored attributes whenever an event or boost icon shows, and elements
	replicate at any time. All of that lands normally while the HUD is away, and the next slide out reads
	each element's live Position as its resting spot - so what comes back is
	where the owner wants it, not a stale copy taken at boot.
]]

--//Services
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

--//Configs
local HUDSlideConfig = require(ReplicatedStorage.Shared.Configs.UIEffects.HUDSlide)
local Tags = require(ReplicatedStorage.Shared.Configs.Tags)

--//Packages
local InstanceUtils = require(ReplicatedStorage.Shared.Packages.InstanceUtils)
local UIRef = require(script.Parent.UIRef)

local OUT_TWEEN = TweenInfo.new(
	HUDSlideConfig.OutTime,
	HUDSlideConfig.OutEasingStyle,
	HUDSlideConfig.OutEasingDirection
)
local IN_TWEEN =
	TweenInfo.new(HUDSlideConfig.InTime, HUDSlideConfig.InEasingStyle, HUDSlideConfig.InEasingDirection)

local HUDSlideController = {}

type Entry = {
	element: GuiObject,
	-- The top-level HUD child this came in under, which is what Directions is
	-- keyed by - an element inside a Folder takes the Folder's entry.
	groupName: string,

	-- Held only for the length of a transition. nil means the element is at rest
	-- and belongs to whoever else writes its Position, so the next slide out
	-- reads it live.
	resting: UDim2?,
	hidden: UDim2?,
	tween: Tween?,

	-- The element's rendered size as a fraction of the viewport, and the edge it
	-- leaves by. Both survive a transition, because they can only be measured
	-- while the HUD is still enabled and the slide back in needs them when it
	-- isn't.
	spanX: number?,
	spanY: number?,
	direction: string?,

	-- Floaty was taken off for the slide and is owed back once it lands.
	floatyHeld: boolean,
}

local hud: ScreenGui? = nil
local entries: { [GuiObject]: Entry } = {}

-- What is on screen, and what was last asked for. They differ only between a
-- SetShown and the deferred apply that acts on it.
local shown = true
local requested = true
local applyQueued = false

-- Bumped by every transition, so a task.delay left over from the one before can
-- tell it has been superseded and stay out of the way.
local generation = 0

------------------------------------------------------------------------
-- Geometry
------------------------------------------------------------------------

-- Taken from the element's rendered size rather than its authored Size, which is
-- what makes it right for the ones under a UIAspectRatioConstraint
-- (StrengthBackground, Night/Morning), for ActiveBoosts, whose height is entirely
-- AutomaticSize, and for anything sized in offsets.
--
-- Only meaningful while the HUD is enabled and laid out, so the last good
-- reading is kept rather than overwritten with zeroes - a freshly replicated
-- element has no size until the layout pass after it arrives.
local function measure(entry: Entry)
	local viewport = (hud :: ScreenGui).AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return
	end

	local size = entry.element.AbsoluteSize
	if size.X <= 0 and size.Y <= 0 then
		return
	end

	entry.spanX = size.X / viewport.X
	entry.spanY = size.Y / viewport.Y
end

-- Where the element would have to sit to be just off the screen. The axis it
-- isn't leaving by keeps whatever it rests at, so this is rebuilt from the
-- current resting position every time rather than cached whole.
local function hiddenPositionFor(entry: Entry, resting: UDim2, direction: string): UDim2
	local spanX = entry.spanX or 0
	local spanY = entry.spanY or 0
	local anchor = entry.element.AnchorPoint
	local margin = HUDSlideConfig.MarginScale
	local x, y = resting.X, resting.Y

	if string.find(direction, "Left") then
		x = UDim.new(-(1 - anchor.X) * spanX - margin, 0)
	elseif string.find(direction, "Right") then
		x = UDim.new(1 + anchor.X * spanX + margin, 0)
	end

	if string.find(direction, "Up") then
		y = UDim.new(-(1 - anchor.Y) * spanY - margin, 0)
	elseif string.find(direction, "Down") then
		y = UDim.new(1 + anchor.Y * spanY + margin, 0)
	end

	return UDim2.new(x, y)
end

-- Whichever edge the element already sits nearest, for anything the config
-- doesn't name - so an icon added in Studio animates without a code change.
local function deriveDirection(entry: Entry, resting: UDim2): string
	local anchor = entry.element.AnchorPoint
	local centreX = resting.X.Scale + (0.5 - anchor.X) * (entry.spanX or 0)
	local centreY = resting.Y.Scale + (0.5 - anchor.Y) * (entry.spanY or 0)

	local low, high = HUDSlideConfig.DeriveEdgeLow, HUDSlideConfig.DeriveEdgeHigh
	local direction = ""
	if centreY < low then
		direction ..= "Up"
	elseif centreY > high then
		direction ..= "Down"
	end
	if centreX < low then
		direction ..= "Left"
	elseif centreX > high then
		direction ..= "Right"
	end

	if direction ~= "" then
		return direction
	end

	-- Near the middle on both axes: send it out the side it is closest to.
	local toLeft, toRight = centreX, 1 - centreX
	local toTop, toBottom = centreY, 1 - centreY
	local nearest = math.min(toLeft, toRight, toTop, toBottom)
	if nearest == toLeft then
		return "Left"
	elseif nearest == toRight then
		return "Right"
	elseif nearest == toTop then
		return "Up"
	end
	return "Down"
end

local function directionFor(entry: Entry, resting: UDim2): string
	local override = entry.element:GetAttribute("HideDirection")
	if typeof(override) == "string" and override ~= "" then
		return override
	end

	local configured = HUDSlideConfig.Directions[entry.groupName]
	if configured then
		return configured
	end

	return deriveDirection(entry, resting)
end

------------------------------------------------------------------------
-- Per-element transition
------------------------------------------------------------------------

-- Floaty rewrites Position every Heartbeat, so it and a slide tween would fight
-- over the same property. Taken off for the transition and given back once the
-- element is home, the same bracket PurchaseStrengthPopupController puts around its
-- own slide. Removing the tag runs Floaty's cleanup, which puts the element back
-- on its base position - which is why resting is read after this, not before.
local function holdFloaty(entry: Entry)
	if entry.floatyHeld or not CollectionService:HasTag(entry.element, Tags.Floaty) then
		return
	end
	entry.floatyHeld = true
	CollectionService:RemoveTag(entry.element, Tags.Floaty)
end

local function releaseFloaty(entry: Entry)
	if not entry.floatyHeld then
		return
	end
	entry.floatyHeld = false
	if entry.element.Parent then
		CollectionService:AddTag(entry.element, Tags.Floaty)
	end
end

local function cancelTween(entry: Entry)
	-- Cancel rather than Pause: it stops the tween without putting the property
	-- back, which is what lets a reversed transition pick up from where the last
	-- one got to.
	if entry.tween then
		entry.tween:Cancel()
		entry.tween = nil
	end
end

-- Reads where the element rests and where it has to go, for a transition that is
-- starting from home. Mid-transition both are already held and must not be
-- re-read, since the element's Position is ours at that point.
local function captureEndpoints(entry: Entry)
	if entry.resting then
		return
	end

	holdFloaty(entry)
	local resting = entry.element.Position
	entry.resting = resting
	entry.direction = directionFor(entry, resting)
	entry.hidden = hiddenPositionFor(entry, resting, entry.direction :: string)
end

local function slideOut(entry: Entry)
	cancelTween(entry)
	measure(entry) -- the HUD is still enabled here, so this is the good reading
	captureEndpoints(entry)

	local tween = TweenService:Create(entry.element, OUT_TWEEN, { Position = entry.hidden })
	entry.tween = tween
	tween:Play()
end

local function slideIn(entry: Entry)
	cancelTween(entry)

	-- No resting means the slide out finished and the element was put back home,
	-- so it has to start from off screen again. Otherwise the slide out is still
	-- running and the element just turns around from wherever it got to.
	local wasHome = entry.resting == nil
	captureEndpoints(entry)
	if wasHome then
		entry.element.Position = entry.hidden
	end

	local tween = TweenService:Create(entry.element, IN_TWEEN, { Position = entry.resting })
	entry.tween = tween
	tween:Play()
end

-- Back to the authored spot with the transition's bookkeeping dropped, so the
-- element is once again owned by whoever else writes its Position.
local function settle(entry: Entry)
	cancelTween(entry)
	if entry.resting then
		entry.element.Position = entry.resting
		entry.resting = nil
		entry.hidden = nil
	end
	releaseFloaty(entry)
end

------------------------------------------------------------------------
-- Transitions
------------------------------------------------------------------------

local function apply(nextShown: boolean)
	local hudGui = hud
	if not hudGui or nextShown == shown then
		return
	end
	shown = nextShown

	generation += 1
	local thisGeneration = generation

	if nextShown then
		for _, entry in entries do
			slideIn(entry)
		end
		-- After the elements are off screen, so no frame renders the HUD at rest.
		hudGui.Enabled = true

		task.delay(HUDSlideConfig.InTime, function()
			if thisGeneration ~= generation then
				return
			end
			for _, entry in entries do
				settle(entry)
			end
		end)
		return
	end

	for _, entry in entries do
		slideOut(entry)
	end

	task.delay(HUDSlideConfig.OutTime, function()
		if thisGeneration ~= generation then
			return
		end
		-- Both in one resumption: nothing renders between the HUD going dark and
		-- the elements being put back.
		hudGui.Enabled = false
		for _, entry in entries do
			settle(entry)
		end
	end)
end

-- Deferred rather than run here, because SetHold can be called twice within one
-- resumption: PopupController.Open switching panels closes the old one (dropping
-- the hold) and opens the new one (retaking it) without yielding in between.
-- With an instant Enabled that never reached the renderer, and it still must
-- not - task.defer resumes at the end of the resumption cycle, before the frame
-- is drawn, so the pair collapses into nothing instead of playing a whole slide.
function HUDSlideController.SetShown(nextShown: boolean)
	requested = nextShown
	if applyQueued then
		return
	end
	applyQueued = true

	task.defer(function()
		applyQueued = false
		apply(requested)
	end)
end

------------------------------------------------------------------------
-- Registration
------------------------------------------------------------------------

local function register(element: Instance, groupName: string)
	if not element:IsA("GuiObject") or entries[element] or HUDSlideConfig.Skip[element.Name] then
		return
	end

	local entry: Entry = {
		element = element,
		groupName = groupName,
		resting = nil,
		hidden = nil,
		tween = nil,
		spanX = nil,
		spanY = nil,
		direction = nil,
		floatyHeld = false,
	}
	entries[element] = entry

	local hudGui = hud :: ScreenGui
	element.AncestryChanged:Connect(function()
		if not element:IsDescendantOf(hudGui) then
			entries[element] = nil
		end
	end)

	-- Measured now, while the HUD is almost certainly still enabled, so a slide
	-- back in has the numbers even if the first thing that ever happens is a
	-- hide. A zero reading (the element only just replicated) is skipped and
	-- taken again at the next slide out.
	measure(entry)

	-- Arrived mid-transition: join it, so it isn't left on screen alone. A late
	-- arrival while the HUD is simply away needs nothing at all - at rest under a
	-- disabled ScreenGui is already what hidden looks like here.
	if not shown and hudGui.Enabled then
		slideOut(entry)
	end
end

local function registerGroup(child: Instance, groupName: string)
	if child:IsA("Folder") then
		-- A Folder has no Position of its own, so what moves is its children -
		-- under the Folder's name, so Directions stays keyed by the group.
		InstanceUtils.ObserveChildren(child, function(grandChild)
			registerGroup(grandChild, groupName)
		end)
		return
	end
	register(child, groupName)
end

-- Nothing here yields: init.client.luau calls every Init inline, and HUD is
-- regularly the last ScreenGui to replicate (see UIRef). SetShown works before
-- this lands - apply no-ops without a hud, and whatever was asked for in the
-- meantime is picked up below.
function HUDSlideController.Init()
	UIRef.OnReady({ "HUD" }, function(resolved)
		local hudGui = resolved :: ScreenGui
		hud = hudGui

		InstanceUtils.ObserveChildren(hudGui, function(child)
			registerGroup(child, child.Name)
		end)

		-- Something took the HUD away before it was here to take away (the
		-- tutorial's forced hide is the one that does this). Snapped rather than
		-- played: the HUD has not been on screen yet, so there is nothing to
		-- animate off it - and with the elements left at rest this is already the
		-- hidden state everything else here expects.
		if not requested then
			shown = false
			hudGui.Enabled = false
		end
	end)
end

return HUDSlideController
