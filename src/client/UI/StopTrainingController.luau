--[[
	StopTrainingController

	The HUD's STOP button (hand-built in Studio): shown only while
	PlayerData.OnStation is true. Pressing it - or jumping, on any input:
	keyboard, gamepad or the touch jump button - asks the server to take the
	player off the training station (Station.RequestStopTraining), which
	covers the screen and stands them in front of it. Jump is zeroed on the
	station, so the jump itself never happens. While the Flappy Bird mini game
	has the jump input (FlappyBirdInput), a jump is a flap, not a stop.

	Reads from StarterGui.HUD:
	  StopTraining   Frame; the TextButton inside it is what's pressed

	Ported from Throw Food's StopTrainingController.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

--//Controllers
local FlappyBirdInput = require(script.Parent.Parent.MiniGames.FlappyBirdInput)
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local UIRef = require(script.Parent.UIRef)

local StopTrainingController = {}

local onStation: BoolValue
-- Set once a stop has been asked for, until the station lets go - holding
-- jump fires JumpRequest every frame.
local requested = false

local function RequestStop()
	if not onStation.Value or requested then
		return
	end
	requested = true
	Net:RemoteEvent(RemoteConfig.Station.RequestStopTraining.Name):FireServer()
end

function StopTrainingController.Start()
	local frame = UIRef.Await({ "HUD", "StopTraining" }) :: GuiObject
	local button = frame:WaitForChild("TextButton") :: GuiButton
	onStation = PlayerDataClient.Await(TrainingStationConfig.ON_STATION_VALUE) :: BoolValue

	local function Refresh()
		frame.Visible = onStation.Value
		if not onStation.Value then
			requested = false
		end
	end
	onStation.Changed:Connect(Refresh)
	Refresh()

	button.Activated:Connect(RequestStop)
	UserInputService.JumpRequest:Connect(function()
		if not FlappyBirdInput.IsEnabled() then
			RequestStop()
		end
	end)
end

return StopTrainingController
