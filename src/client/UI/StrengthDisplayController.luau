--[[
	StrengthDisplayController

	Writes the Strength stat into HUD.Stats.Strength.Amount. The strength shown is
	PlayerData.Strength minus what's still flying in (UIEffects/StrengthCollect), so a UFO
	or training station gain ticks up as its frames land instead of jumping. It refreshes
	off StrengthCollect.Changed rather than the raw NumberValue because StrengthCollect
	fires that only after its in-flight value is up to date.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Packages
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Controllers
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local StrengthCollect = require(script.Parent.Parent.UIEffects.StrengthCollect)
local UIRef = require(script.Parent.UIRef)

local StrengthDisplayController = {}

local amountLabel: TextLabel

local function Refresh(strengthValue: NumberValue)
	local shown = math.max(strengthValue.Value - StrengthCollect.InFlightValue(), 0)
	amountLabel.Text = NumberFormat.Format(shown)
end

function StrengthDisplayController.Start()
	amountLabel = UIRef.Await({ "HUD", "Stats", "Strength", "Amount" }) :: TextLabel

	local strengthValue = PlayerDataClient.Await("Strength") :: NumberValue

	StrengthCollect.Changed:Connect(function()
		Refresh(strengthValue)
	end)
	Refresh(strengthValue)
end

return StrengthDisplayController
