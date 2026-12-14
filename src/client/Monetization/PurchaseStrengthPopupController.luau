--[[
	PurchaseStrengthPopupController

	The Strength pain-point offer, shown as HUD.PurchaseStrengthPopup instead of a
	Robux dialog: a guard catches the player, and rather than covering the screen
	mid-chase the popup slides down from above it, bobs there (the shared Floaty
	tag) with the pack's amount on it, and flies back up on its own. Only a tap
	prompts the dev product, through the same Shop.RequestPackPurchase remote the
	Shop's own tiles fire, so PacksService both prices and grants it - this
	controller never talks about products.

	The frame is authored in Studio (it is not in the Rojo tree), so its own
	Position is taken as where it rests on screen and the hidden spot above is
	derived from its height - move it in Studio and the animation follows.

	Cash offers are untouched and still prompt outright: that one fires while the
	player is standing at a sign in their base, not while something is chasing
	them (see PainPointOffersService).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

--//Configs
local PainPointOffersConfig = require(ReplicatedStorage.Shared.Configs.PainPointOffersConfig)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local Tags = require(ReplicatedStorage.Shared.Configs.Tags)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)
local UIRef = require(script.Parent.Parent.UI.UIRef)

local Popup = PainPointOffersConfig.Popup
local SLIDE_IN = TweenInfo.new(Popup.SLIDE_IN_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(Popup.SLIDE_OUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local PurchaseStrengthPopupController = {}

local popupFrame: Frame
local amountLabel: TextLabel
local restingPosition: UDim2
local hiddenPosition: UDim2

local activeTween: Tween? = nil
local hideThread: thread? = nil
local offeredIndex: number? = nil -- nil = nothing on offer, so taps do nothing

-- Floaty bobs the frame around wherever it sits, so it's only tagged once the
-- slide has finished - and untagged before the slide out, which puts the frame
-- back on its exact resting position for the tween to start from.
local function setFloating(floating: boolean)
	if floating then
		CollectionService:AddTag(popupFrame, Tags.Floaty)
	else
		CollectionService:RemoveTag(popupFrame, Tags.Floaty)
	end
end

local function cancelPending()
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	if hideThread then
		task.cancel(hideThread)
		hideThread = nil
	end
	setFloating(false)
end

local function slideOut()
	cancelPending()
	offeredIndex = nil
	if not popupFrame.Visible then
		return
	end

	local tween = TweenService:Create(popupFrame, SLIDE_OUT, { Position = hiddenPosition })
	activeTween = tween
	tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			popupFrame.Visible = false
		end
	end)
	tween:Play()
end

local function show(packIndex: number, amount: number)
	cancelPending()
	offeredIndex = packIndex
	amountLabel.Text = `+{NumberFormat.WithCommas(amount)}`

	-- A second offer landing mid-animation re-runs the whole thing from wherever
	-- the frame currently is, so the player always gets a full look at it.
	if not popupFrame.Visible then
		popupFrame.Position = hiddenPosition
		popupFrame.Visible = true
	end

	local tween = TweenService:Create(popupFrame, SLIDE_IN, { Position = restingPosition })
	activeTween = tween
	tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state ~= Enum.PlaybackState.Completed then
			return -- cancelled by a newer offer or a tap; that path owns the frame now
		end
		activeTween = nil
		setFloating(true)
		hideThread = task.delay(Popup.FLOAT_TIME, function()
			hideThread = nil
			slideOut()
		end)
	end)
	tween:Play()
end

local function onTapped()
	local packIndex = offeredIndex
	if not packIndex then
		return -- already tapped, or it left before they got there
	end
	-- Cleared by slideOut, so a double tap can't buy twice.
	slideOut()
	Net:RemoteEvent(RemoteConfig.Shop.RequestPackPurchase.Name):FireServer("Strength", packIndex)
end

function PurchaseStrengthPopupController.Start()
	popupFrame = UIRef.Await({ "HUD", "PurchaseStrengthPopup" }) :: Frame
	local background = popupFrame:WaitForChild("Background")
	amountLabel = background:WaitForChild("Amount") :: TextLabel
	local button = background:WaitForChild("Button") :: GuiButton

	-- Where it was authored is where it rests; hidden is its own height (plus a
	-- margin) above the top of the screen, which the Back/Out overshoot needs too.
	restingPosition = popupFrame.Position
	hiddenPosition = UDim2.new(
		restingPosition.X.Scale,
		restingPosition.X.Offset,
		-(popupFrame.Size.Y.Scale + Popup.HIDDEN_MARGIN_SCALE),
		0
	)
	popupFrame.Position = hiddenPosition
	popupFrame.Visible = false

	button.Activated:Connect(onTapped)
	Net:Connect(RemoteConfig.Monetization.ShowStrengthOffer.Name, show)
end

return PurchaseStrengthPopupController
