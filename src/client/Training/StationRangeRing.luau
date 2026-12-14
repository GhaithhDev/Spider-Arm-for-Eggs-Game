--[[
	StationRangeRing

	The dashed circle on the floor round the local player's own training
	station's Stand, showing how close they have to get for the server to put
	them on it (TrainingStationConfig.TRIGGER_RADIUS). Cloned from the
	Studio-built Assets.BaseModels.StationRangeRing (pivot at its centre);
	only the dashes' distance from the centre is changed, so restyle the ring
	in Studio. TrainingStationController spawns it with the owner's sign, so
	nobody else sees it.

	Ported from Throw Food's PullUpRangeRing.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)

local StationRangeRing = {}

-- Slides every dash straight out (or in) from the ring's centre until it sits
-- `radius` away, keeping its size, height and turn - so the ring matches the
-- trigger at any radius without stretching the dashes.
local function LayOut(ring: Model, radius: number)
	local center = ring:GetPivot()
	for _, dash in ring:GetChildren() do
		if not dash:IsA("BasePart") then
			continue
		end
		local relative = center:ToObjectSpace(dash.CFrame)
		local flat = Vector3.new(relative.X, 0, relative.Z)
		if flat.Magnitude > 0 then
			local placed = flat.Unit * radius
			dash.CFrame = center * CFrame.new(placed.X, relative.Y, placed.Z) * relative.Rotation
		end
	end
end

-- Puts a ring round the Stand of the station on `marker` (a plot's
-- StationCFrame), at the Stand's floor, under `parent`.
function StationRangeRing.Spawn(parent: Instance, marker: BasePart): Model
	local template = ReplicatedStorage.Shared.Assets.BaseModels:WaitForChild("StationRangeRing") :: Model
	local ring = template:Clone()
	local stand = TrainingStationLayout.StandCFrame(marker.CFrame)
	ring:PivotTo(CFrame.new(stand.Position))
	LayOut(ring, TrainingStationConfig.TRIGGER_RADIUS)
	ring.Parent = parent
	return ring
end

return StationRangeRing
