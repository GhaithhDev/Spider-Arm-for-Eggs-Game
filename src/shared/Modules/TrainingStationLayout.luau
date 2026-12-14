--[[
	TrainingStationLayout

	Where a plot's training station is, read the same way by the server (the
	lock) and every client (the model, the arms' targets): the model pivots
	onto the plot's StationCFrame marker, and its own Studio-built template
	says where on it the trainee stands and where its targets are.

	Reads from ReplicatedStorage.Shared.Assets.BaseModels.TrainingStation:
	  Root            the model's PrimaryPart (invisible, pivot)
	  Root.Stand      Attachment: the trainee's feet, looking at the targets
	  Targets.<name>  Models, each with a Face Attachment on the side punched
	and Workspace.Functional.BaseItemsSpawnCFrames.<plot>.StationCFrame.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local PlotConfig = require(ReplicatedStorage.Shared.Configs.PlotConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

local TrainingStationLayout = {}

local template: Model? = nil
local standOffset: CFrame? = nil

-- The Studio-built station model every plot clones.
function TrainingStationLayout.Template(): Model
	if not template then
		template = ReplicatedStorage.Shared.Assets.BaseModels:WaitForChild("TrainingStation") :: Model
	end
	return template :: Model
end

-- The plot number in a plot folder's name ("Plot3" -> "3").
function TrainingStationLayout.PlotNumber(plotFolder: Instance): string?
	return plotFolder.Name:match("%d+")
end

-- The plot folder `player` owns, if any.
function TrainingStationLayout.OwnedPlot(player: Player): Instance?
	local plots = Workspace:FindFirstChild("Functional")
	plots = plots and plots:FindFirstChild("Spawns")
	plots = plots and plots:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plotFolder in plots:GetChildren() do
		if plotFolder:GetAttribute(PlotConfig.OWNER_ATTRIBUTE) == player.UserId then
			return plotFolder
		end
	end
	return nil
end

-- The marker a plot's station stands on (its model's pivot), if the plot has one.
function TrainingStationLayout.Marker(plotNumber: string): BasePart?
	local markers = Workspace:FindFirstChild("Functional")
	markers = markers and markers:FindFirstChild("BaseItemsSpawnCFrames")
	local plotMarkers = markers and markers:FindFirstChild(plotNumber)
	return plotMarkers and (plotMarkers:FindFirstChild(TrainingStationConfig.STATION_MARKER) :: BasePart?)
end

-- Where the trainee's feet go on a station pivoted at `stationCFrame`,
-- looking at the targets.
function TrainingStationLayout.StandCFrame(stationCFrame: CFrame): CFrame
	if not standOffset then
		local model = TrainingStationLayout.Template()
		local root = model.PrimaryPart or model:FindFirstChild("Root")
		local stand = root and root:FindFirstChild("Stand")
		standOffset = if stand and stand:IsA("Attachment") then model:GetPivot():ToObjectSpace(stand.WorldCFrame) else CFrame.identity
	end
	return stationCFrame * (standOffset :: CFrame)
end

-- The Face attachment of every target on a placed station model.
function TrainingStationLayout.TargetFaces(model: Model): { Attachment }
	local faces = {}
	local targets = model:FindFirstChild("Targets")
	if targets then
		for _, target in targets:GetChildren() do
			local face = target:FindFirstChild("Face", true)
			if face and face:IsA("Attachment") then
				table.insert(faces, face)
			end
		end
	end
	return faces
end

return TrainingStationLayout
