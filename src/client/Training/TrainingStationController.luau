--[[
	TrainingStationController

	The owner's side of their training station: when the local player's own
	plot is (re)assigned, clones UpgradeStationSign at the plot's
	UpgradeStationSignCFrame marker and the dashed range ring round the
	station's Stand (StationRangeRing), both only in the owner's own Instance
	tree. Wires the sign's button (its SurfaceGui lives on the sign's Anchor
	part) to the upgrade remote, hangs the "you can afford this" "!" off that
	Anchor through AffordNoticeController, and refreshes the price and level
	text whenever PlayerData.StationLevel changes.

	The station model itself is everyone's to see (TrainingStationModels).

	Reads from ReplicatedStorage.Shared.Assets.BaseModels.UpgradeStationSign:
	  Anchor.UpgradeStationGui.Frame.UpgradeButton.UpgradePrice   TextLabel
	  Anchor.UpgradeStationGui.Frame.Frame.UpgradeCounter          TextLabel
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local AffordabilityConfig = require(ReplicatedStorage.Shared.Configs.AffordabilityConfig)
local PlotConfig = require(ReplicatedStorage.Shared.Configs.PlotConfig)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Controllers
local AffordNoticeController = require(script.Parent.Parent.UI.AffordNoticeController)
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local StationRangeRing = require(script.Parent.StationRangeRing)

local BaseModels = ReplicatedStorage.Shared.Assets.BaseModels

local localPlayer = Players.LocalPlayer

local TrainingStationController = {}

local setupContainer: Folder? = nil -- this assignment's cloned sign and ring
local signText: { Price: TextLabel, Counter: TextLabel }? = nil
local ownedPlotFolder: Instance? = nil
local levelValue: NumberValue? = nil

local function ClearSetup()
	if setupContainer then
		setupContainer:Destroy()
	end
	setupContainer = nil
	signText = nil
	ownedPlotFolder = nil
end

local function RefreshSignText()
	local text = signText
	if not text or not levelValue then
		return
	end
	local level = levelValue.Value
	if level >= TrainingStationConfig.MAX_LEVEL then
		text.Price.Text = "MAX"
		text.Counter.Text = `{level} (MAX)`
		return
	end
	local nextLevel = TrainingStationConfig.Levels[level + 1]
	text.Price.Text = `${NumberFormat.Format(nextLevel.UpgradeCost or 0)}`
	text.Counter.Text = `{level} > {level + 1}`
end

local function SpawnSetup(plotFolder: Instance)
	ClearSetup()
	local plotNumber = TrainingStationLayout.PlotNumber(plotFolder)
	local markers = plotNumber
		and Workspace:WaitForChild("Functional"):WaitForChild("BaseItemsSpawnCFrames"):FindFirstChild(plotNumber)
	if not markers then
		warn(`TrainingStationController: no BaseItemsSpawnCFrames markers found for plot '{plotFolder.Name}'`)
		return
	end

	local container = Instance.new("Folder")
	container.Name = "ClientStationSetup"
	container.Parent = plotFolder
	setupContainer = container
	ownedPlotFolder = plotFolder

	local sign = BaseModels.UpgradeStationSign:Clone()
	sign:PivotTo((markers:WaitForChild(TrainingStationConfig.SIGN_MARKER) :: BasePart).CFrame)
	sign.Parent = container
	local anchor = sign.Anchor :: BasePart
	local frame = anchor.UpgradeStationGui.Frame
	local button = frame.UpgradeButton :: TextButton
	signText = {
		Price = button.UpgradePrice :: TextLabel,
		Counter = frame.Frame.UpgradeCounter :: TextLabel,
	}
	button.Activated:Connect(function()
		Net:RemoteEvent(RemoteConfig.Station.RequestUpgrade.Name):FireServer()
	end)
	-- Goes away with the sign (it's parented under the Anchor).
	AffordNoticeController.Attach(anchor, { "StationUpgrade" }, AffordabilityConfig.NOTICE_SIZE_PLOT_SIGN)

	StationRangeRing.Spawn(container, markers:WaitForChild(TrainingStationConfig.STATION_MARKER) :: BasePart)
	RefreshSignText()
end

local function SetupPlot(plotFolder: Instance)
	if plotFolder:GetAttribute(PlotConfig.OWNER_ATTRIBUTE) ~= localPlayer.UserId then
		-- Only tear down if this is the plot our setup belongs to; every other
		-- player's plot passes through here too.
		if ownedPlotFolder == plotFolder then
			ClearSetup()
		end
		return
	end
	SpawnSetup(plotFolder)
end

function TrainingStationController.Start()
	levelValue = PlayerDataClient.Await("StationLevel") :: NumberValue
	;(levelValue :: NumberValue):GetPropertyChangedSignal("Value"):Connect(RefreshSignText)

	local plotsFolder = Workspace:WaitForChild("Functional"):WaitForChild("Spawns"):WaitForChild("Plots")
	local function ListenToPlot(plotFolder: Instance)
		SetupPlot(plotFolder)
		plotFolder:GetAttributeChangedSignal(PlotConfig.OWNER_ATTRIBUTE):Connect(function()
			SetupPlot(plotFolder)
		end)
	end
	for _, plotFolder in plotsFolder:GetChildren() do
		ListenToPlot(plotFolder)
	end
	plotsFolder.ChildAdded:Connect(ListenToPlot)
end

return TrainingStationController
