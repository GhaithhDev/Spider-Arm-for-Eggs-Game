--[[
	RecommendedStrengthSignController

	Colours every workspace.Map.Areas.<Area>.RecommendedStrength sign by how the
	local player's Strength compares to the number written on it: green when
	they're well past it, orange around it, red below it. The number is read
	from the sign's own text ("10K"), so retuning an area is a text edit in
	Studio and nothing else.

	The map streams in and out, so signs are picked up as their labels arrive
	rather than collected once.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Packages
local InstanceUtils = require(ReplicatedStorage.Shared.Packages.InstanceUtils)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Modules
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)

local SIGN_NAME = "RecommendedStrength"
-- Strength / recommended at or above this reads as comfortably past the sign.
local GREEN_FROM_RATIO = 2
-- Below this the area is still too fast for the player.
local RED_BELOW_RATIO = 1

local GREEN = Color3.fromRGB(0, 255, 0)
local ORANGE = Color3.fromRGB(255, 165, 0)
local RED = Color3.fromRGB(255, 50, 50)

local RecommendedStrengthSignController = {}

-- Weak, so a sign that streams out is simply forgotten.
local signs: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local strength = 0

-- The largest number among the sign's labels - the "Recommended" caption
-- parses to 0, so whichever label holds the figure wins.
local function recommendedFor(sign: Instance): number
	local recommended = 0
	for _, descendant in sign:GetDescendants() do
		if descendant:IsA("TextLabel") then
			recommended = math.max(recommended, NumberFormat.ParseNumber(descendant.Text))
		end
	end
	return recommended
end

local function colorFor(recommended: number): Color3
	local ratio = strength / recommended
	if ratio >= GREEN_FROM_RATIO then
		return GREEN
	elseif ratio >= RED_BELOW_RATIO then
		return ORANGE
	end
	return RED
end

local function paintSign(sign: Instance)
	local recommended = recommendedFor(sign)
	if recommended <= 0 then
		return
	end
	local color = colorFor(recommended)
	for _, descendant in sign:GetDescendants() do
		if descendant:IsA("TextLabel") then
			descendant.TextColor3 = color
		end
	end
end

local function paintAll()
	for sign in signs do
		if sign.Parent then
			paintSign(sign)
		end
	end
end

local function onDescendant(descendant: Instance)
	if not descendant:IsA("TextLabel") then
		return
	end
	local sign = descendant:FindFirstAncestor(SIGN_NAME)
	if not sign then
		return
	end
	signs[sign] = true
	paintSign(sign)
end

function RecommendedStrengthSignController.Start()
	PlayerDataClient.Observe("Strength", function(value)
		strength = value or 0
		paintAll()
	end)

	InstanceUtils.ObservePath(Workspace, { "Map", "Areas" }, function(areas: Instance)
		for _, descendant in areas:GetDescendants() do
			onDescendant(descendant)
		end
		areas.DescendantAdded:Connect(onDescendant)
	end, "RecommendedStrengthSign")
end

return RecommendedStrengthSignController
