--[[
	FreezeGuardsController

	The HUD.Monetization.FreezeGuards button: click -> ask the server
	to prompt the FreezeGuards dev product (FreezeGuardsService). Nothing on
	the icon changes after a purchase - the freeze itself is world-visible
	and the countdown is the "Guards Frozen" row in ActiveBoosts - so unlike
	StrengthPassController there's no refresh to do on PromptProductPurchaseFinished.

	While the player has free uses banked (FreeFreezeGuards, from free gifts)
	the Robux price is swapped for the FREE label and a click spends one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Packages.Net)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local UIRef = require(script.Parent.Parent.UI.UIRef)

local FreezeGuardsController = {}

function FreezeGuardsController.Start()
	local button = UIRef.Await({ "HUD", "Monetization", "FreezeGuards" })

	button.Activated:Connect(function()
		Net:RemoteEvent(RemoteConfig.Shop.RequestFreezeGuards.Name):FireServer()
	end)

	local icon = button:WaitForChild("Icon")
	local robuxIcon = icon:WaitForChild("RobuxIcon")
	local robuxPrice = icon:WaitForChild("RobuxPrice")
	local freeLabel = icon:WaitForChild("FreeLabel")
	PlayerDataClient.Observe("FreeFreezeGuards", function(freeUses: number?)
		local hasFree = (freeUses or 0) > 0
		robuxIcon.Visible = not hasFree
		robuxPrice.Visible = not hasFree
		freeLabel.Visible = hasFree
		freeLabel.Text = if (freeUses or 0) > 1 then `FREE x{freeUses}` else "FREE"
	end)
end

return FreezeGuardsController
