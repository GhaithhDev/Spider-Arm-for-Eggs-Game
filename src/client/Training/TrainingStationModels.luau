--[[
	TrainingStationModels

	The training station on every owned plot, for everyone - not just the
	owner - so a player training is seen punching real targets instead of
	thin air. Client-rendered: each client clones BaseModels.TrainingStation
	onto every owned plot's StationCFrame marker and colours it for the
	owner's PlayerData.StationLevel (which replicates to every client). Each
	part's ColorRole attribute picks its colour from the level's Colors.
	Leveling up puffs the station under a white glow and recolours it at the
	peak, on every client watching.

	The owner's upgrade sign and ring stay owner-only
	(TrainingStationController). The server's lock reads the template and the
	marker, so it never depends on these models.

	Reads from ReplicatedStorage.Shared.Assets.BaseModels.TrainingStation
	and Workspace.Functional.BaseItemsSpawnCFrames.<plot>.StationCFrame.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local PlotConfig = require(ReplicatedStorage.Shared.Configs.PlotConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)

--//Packages
local ModelUtils = require(ReplicatedStorage.Shared.Packages.ModelUtils)
local TweenUtils = require(ReplicatedStorage.Shared.Packages.TweenUtils)

local TrainingStationModels = {}

type PlotState = {
	Container: Folder,
	Model: Model,
	PlotNumber: string,
	LevelConnection: RBXScriptConnection,
}

local plotStates: { [Instance]: PlotState } = {}
-- Bumped on every owner change, so a setup still waiting on the previous
-- owner's data can tell it's stale and stand down.
local plotTokens: { [Instance]: number } = {}

-- Paints every part with a ColorRole attribute in that role's colour for `level`.
function TrainingStationModels.Recolour(model: Model, level: number)
	local config = TrainingStationConfig.Levels[level] or TrainingStationConfig.Levels[1]
	for _, part in model:GetDescendants() do
		local role = part:IsA("BasePart") and part:GetAttribute("ColorRole")
		local colour = role and config.Colors[role]
		if colour then
			(part :: BasePart).Color = colour
		end
	end
end

-- The level-up moment: puff up under a white glow, recolour at the peak,
-- spring back as the glow fades.
local function PlayLevelUp(model: Model, level: number)
	local juice = TrainingStationConfig.LEVEL_UP
	local highlight = Instance.new("Highlight")
	highlight.FillColor = juice.GLOW_COLOR
	highlight.OutlineColor = juice.GLOW_COLOR
	highlight.FillTransparency = juice.GLOW_TRANSPARENCY
	highlight.OutlineTransparency = juice.GLOW_OUTLINE_TRANSPARENCY
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	local baseScale = model:GetScale()
	ModelUtils.TweenScale(model, baseScale * juice.POP_SCALE, juice.POP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function()
		TrainingStationModels.Recolour(model, level)
		ModelUtils.TweenScale(model, baseScale, juice.SETTLE_TIME, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
		local fade = TweenUtils.Play(highlight, juice.GLOW_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
			FillTransparency = 1,
			OutlineTransparency = 1,
		})
		fade.Completed:Once(function()
			highlight:Destroy()
		end)
	end)
end

local function ClearPlot(plotFolder: Instance)
	local state = plotStates[plotFolder]
	if not state then
		return
	end
	plotStates[plotFolder] = nil
	state.LevelConnection:Disconnect()
	state.Container:Destroy()
end

-- The plot's Owner attribute can reach this client before the owner's Player
-- does, so wait for them - nil once the plot has moved on to someone else.
local function AwaitOwner(plotFolder: Instance, ownerId: number, token: number): Player?
	local owner = Players:GetPlayerByUserId(ownerId)
	while not owner and plotTokens[plotFolder] == token do
		Players.PlayerAdded:Wait()
		owner = Players:GetPlayerByUserId(ownerId)
	end
	return if plotTokens[plotFolder] == token then owner else nil
end

-- Yields for the owner, their data and the marker; `token` says whether this
-- plot still belongs to the owner it was started for once those arrive.
local function SetupPlot(plotFolder: Instance, ownerId: number, token: number)
	local owner = AwaitOwner(plotFolder, ownerId, token)
	local plotNumber = TrainingStationLayout.PlotNumber(plotFolder)
	if not owner or not plotNumber then
		return
	end
	local levelValue = owner:WaitForChild("PlayerData"):WaitForChild("StationLevel") :: NumberValue
	local markers = Workspace:WaitForChild("Functional"):WaitForChild("BaseItemsSpawnCFrames"):WaitForChild(plotNumber)
	local marker = markers:WaitForChild(TrainingStationConfig.STATION_MARKER) :: BasePart
	if plotTokens[plotFolder] ~= token or not owner.Parent then
		return
	end

	local container = Instance.new("Folder")
	container.Name = "ClientTrainingStation"
	container.Parent = plotFolder

	local model = TrainingStationLayout.Template():Clone()
	model:PivotTo(marker.CFrame)
	TrainingStationModels.Recolour(model, levelValue.Value)
	model.Parent = container

	plotStates[plotFolder] = {
		Container = container,
		Model = model,
		PlotNumber = plotNumber,
		LevelConnection = levelValue:GetPropertyChangedSignal("Value"):Connect(function()
			PlayLevelUp(model, levelValue.Value)
		end),
	}
end

local function RefreshPlot(plotFolder: Instance)
	local token = (plotTokens[plotFolder] or 0) + 1
	plotTokens[plotFolder] = token
	ClearPlot(plotFolder)

	local ownerId = plotFolder:GetAttribute(PlotConfig.OWNER_ATTRIBUTE)
	if typeof(ownerId) == "number" and ownerId ~= PlotConfig.UNOWNED_OWNER_ID then
		task.spawn(SetupPlot, plotFolder, ownerId, token)
	end
end

-- The station model standing on plot `plotNumber`, if it's placed.
function TrainingStationModels.Get(plotNumber: string): Model?
	for _, state in plotStates do
		if state.PlotNumber == plotNumber then
			return state.Model
		end
	end
	return nil
end

-- The local player's own station model, if it's placed.
function TrainingStationModels.GetLocal(): Model?
	local plot = TrainingStationLayout.OwnedPlot(Players.LocalPlayer)
	local state = plot and plotStates[plot]
	return state and state.Model
end

function TrainingStationModels.Start()
	local plotsFolder = Workspace:WaitForChild("Functional"):WaitForChild("Spawns"):WaitForChild("Plots")

	local function ListenToPlot(plotFolder: Instance)
		RefreshPlot(plotFolder)
		plotFolder:GetAttributeChangedSignal(PlotConfig.OWNER_ATTRIBUTE):Connect(function()
			RefreshPlot(plotFolder)
		end)
	end

	for _, plotFolder in plotsFolder:GetChildren() do
		ListenToPlot(plotFolder)
	end
	plotsFolder.ChildAdded:Connect(ListenToPlot)
end

return TrainingStationModels
