--[[
	CircleTransition

	A black circle grows out of the middle of the screen until it covers all
	of it, holds, then shrinks back into the middle to nothing - for hiding a
	cut (a teleport, a camera snap) behind it.

		CircleTransition.Play(0.35, 0.2)
		-- the screen is black here: move things around, it opens up on them after

	Play yields only until the screen is covered; the hold and the shrink
	carry on by themselves. PlayThrough yields through the hold as well, for
	what should start as the screen clears. A Play during another starts over
	from wherever the circle is. The server can play one too
	(RemoteConfig.UIEffects.CircleTransition) - the training station does, around
	locking the player on.

	Reads StarterGui.CircleTransition (ScreenGui, top DisplayOrder, ignoring
	the GUI inset): Circle (Frame, round, black, hidden, centred, zero size).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local CircleTransitionConfig = require(ReplicatedStorage.Shared.Configs.UIEffects.CircleTransition)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local TweenUtils = require(ReplicatedStorage.Shared.Packages.TweenUtils)

--//Controllers
local UIRef = require(script.Parent.Parent.UI.UIRef)

local ZERO = UDim2.fromOffset(0, 0)

local CircleTransition = {}

local gui: ScreenGui? = nil
local circle: Frame? = nil
-- Bumped by every Play, so an older one's hold and shrink stand down.
local playing = 0

local function GetCircle(): (ScreenGui, Frame)
	if not (gui and circle) then
		gui = UIRef.Await({ "CircleTransition" }) :: ScreenGui
		circle = (gui :: ScreenGui):WaitForChild("Circle") :: Frame
	end
	return gui :: ScreenGui, circle :: Frame
end

-- Wide enough to cover every corner of the screen, in pixels.
local function CoverDiameter(screen: ScreenGui): number
	return screen.AbsoluteSize.Magnitude * CircleTransitionConfig.COVER_DIAMETER
end

local function Grow(screen: ScreenGui, shape: Frame, duration: number)
	if not shape.Visible then
		shape.Size = ZERO
	end
	shape.Visible = true
	local diameter = CoverDiameter(screen)
	local grow = TweenUtils.Play(shape, duration, CircleTransitionConfig.GROW_STYLE, CircleTransitionConfig.GROW_DIRECTION, {
		Size = UDim2.fromOffset(diameter, diameter),
	})
	task.wait(duration)
	-- The wait can come back a frame before the tween's last step; whoever
	-- resumes now is about to cut, so the screen must already be black.
	if grow.PlaybackState == Enum.PlaybackState.Playing then
		grow:Cancel()
		shape.Size = UDim2.fromOffset(diameter, diameter)
	end
end

-- Holds, then shrinks back into the middle and hides - unless another Play
-- has taken over meanwhile.
local function HoldAndShrink(shape: Frame, run: number, duration: number, hold: number)
	task.wait(hold)
	if playing ~= run then
		return
	end
	local shrink = TweenUtils.Play(shape, duration, CircleTransitionConfig.SHRINK_STYLE, CircleTransitionConfig.SHRINK_DIRECTION, {
		Size = ZERO,
	})
	shrink.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and playing == run then
			shape.Visible = false
		end
	end)
end

-- Grows the circle over `duration` until the screen is covered, keeps it
-- covered for `hold` seconds, then shrinks it back to nothing over
-- `duration`. Yields until the screen is covered.
function CircleTransition.Play(duration: number, hold: number)
	local screen, shape = GetCircle()
	playing += 1
	local run = playing
	Grow(screen, shape, duration)
	if playing == run then
		task.spawn(HoldAndShrink, shape, run, duration, hold)
	end
end

-- Play, yielding through the hold too - until the screen starts clearing.
-- For whatever should begin as it comes back into view.
function CircleTransition.PlayThrough(duration: number, hold: number)
	CircleTransition.Play(duration, hold)
	task.wait(hold)
end

function CircleTransition.Start()
	Net:Connect(RemoteConfig.UIEffects.CircleTransition.Name, function(duration: number, hold: number)
		task.spawn(CircleTransition.Play, duration, hold)
	end)
end

return CircleTransition
