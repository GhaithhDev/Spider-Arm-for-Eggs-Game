--!strict
--[[
	SpiderArmSurface

	The raycasts the arms use to find something to grip. One shared
	RaycastParams ignores every player character and anything that can't be
	collided with (zones, triggers); hits on other creatures (any model with
	a Humanoid: NPC animals, guards) are thrown away too, since they walk off
	and would leave a claw gripping air. So claws only plant on the solid,
	still world. SpiderArmsController keeps the character list current
	through SetIgnored. The climb's queries (what counts as a wall, a floor to
	climb onto, sweeping the body along a wall) use the same rules.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

local SpiderArmSurface = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

-- Replaces the list of instances (characters, the arms' own folder) rays ignore.
function SpiderArmSurface.SetIgnored(instances: { Instance })
	params.FilterDescendantsInstances = instances
end

-- Whether `instance` belongs to a creature (a model with a Humanoid).
local function IsCreature(instance: Instance): boolean
	local model = instance:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Solid, walkable ground straight below `point`: looks from
-- GROUND_PROBE_UP studs above it down to GROUND_PROBE_DOWN below it. Too-steep
-- surfaces don't count.
function SpiderArmSurface.GroundBelow(point: Vector3): RaycastResult?
	local up = SpiderArmsConfig.GROUND_PROBE_UP
	local result = Workspace:Raycast(point + Vector3.yAxis * up, Vector3.yAxis * -(up + SpiderArmsConfig.GROUND_PROBE_DOWN), params)
	if result and result.Normal.Y >= SpiderArmsConfig.MIN_GROUND_NORMAL_Y and not IsCreature(result.Instance) then
		return result
	end
	return nil
end

-- Where the straight line from `origin` to `target` first hits something
-- solid, or nil when it's clear.
function SpiderArmSurface.Blocked(origin: Vector3, target: Vector3): Vector3?
	local result = Workspace:Raycast(origin, target - origin, params)
	if result and not IsCreature(result.Instance) then
		return result.Position
	end
	return nil
end

-- Whether a ray hit a floor a claw can stand on (not too steep).
function SpiderArmSurface.IsFloor(result: RaycastResult): boolean
	return result.Normal.Y >= SpiderArmsConfig.MIN_GROUND_NORMAL_Y
end

-- The first thing along `direction` from `origin`, if a claw can grip it: a
-- floor or a climbable wall (never a ceiling, a creature or something nearly
-- invisible).
function SpiderArmSurface.GripAlong(origin: Vector3, direction: Vector3): RaycastResult?
	local result = Workspace:Raycast(origin, direction, params)
	if not result or IsCreature(result.Instance) then
		return nil
	end
	if SpiderArmSurface.IsFloor(result) then
		local instance = result.Instance
		if instance:IsA("BasePart") and not instance:IsA("Terrain") and instance.Transparency > SpiderClimbConfig.MAX_TRANSPARENCY then
			return nil
		end
		return result
	end
	return if SpiderArmSurface.IsClimbable(result) then result else nil
end

------------------------------------------------------------------------
-- Climbing (SpiderClimbConfig)
------------------------------------------------------------------------

-- Whether a ray hit something the arms can climb: visible, not a creature,
-- and steep enough to be a wall (collidability is already in the params).
function SpiderArmSurface.IsClimbable(result: RaycastResult): boolean
	local instance = result.Instance
	if instance:IsA("BasePart") and not instance:IsA("Terrain") and instance.Transparency > SpiderClimbConfig.MAX_TRANSPARENCY then
		return false
	end
	return math.abs(result.Normal.Y) <= SpiderClimbConfig.MAX_WALL_NORMAL_Y and not IsCreature(instance)
end

-- A wall's up (world up laid flat on it) and the right of someone facing it.
function SpiderArmSurface.WallAxes(normal: Vector3): (Vector3, Vector3)
	local up = Vector3.yAxis - normal * normal.Y
	up = if up.Magnitude > 1e-3 then up.Unit else Vector3.zAxis
	return up, (-normal):Cross(up).Unit
end

-- The first thing along `direction` from `origin`, if it's a climbable wall.
function SpiderArmSurface.WallAlong(origin: Vector3, direction: Vector3): RaycastResult?
	local result = Workspace:Raycast(origin, direction, params)
	if result and SpiderArmSurface.IsClimbable(result) then
		return result
	end
	return nil
end

-- The first thing along `direction` from `origin`, if it's a floor to stand on.
function SpiderArmSurface.FloorAlong(origin: Vector3, direction: Vector3): RaycastResult?
	local result = Workspace:Raycast(origin, direction, params)
	if result and result.Normal.Y >= SpiderClimbConfig.MIN_FLOOR_NORMAL_Y and not IsCreature(result.Instance) then
		return result
	end
	return nil
end

-- Moves a `size` box at `from` along `step`, cut short just before the first
-- solid thing it would hit. A box already overlapping something can still
-- move out of it (a shape cast ignores what it starts inside).
function SpiderArmSurface.Sweep(from: CFrame, size: Vector3, step: Vector3): Vector3
	local distance = step.Magnitude
	if distance < 1e-4 then
		return step
	end
	local result = Workspace:Blockcast(from, size, step, params)
	if not result then
		return step
	end
	return step.Unit * math.max(result.Distance - SpiderClimbConfig.SWEEP_SKIN, 0)
end

-- The colour of whatever a ray hit, for tinting the landing dust.
function SpiderArmSurface.ColourOf(instance: Instance?, material: Enum.Material?): Color3?
	if instance and instance:IsA("Terrain") and material then
		-- GetMaterialColor only knows terrain materials; anything else keeps the dust's own colour.
		local ok, colour = pcall((instance :: Terrain).GetMaterialColor, instance :: Terrain, material)
		return if ok then colour else nil
	elseif instance and instance:IsA("BasePart") then
		return instance.Color
	end
	return nil
end

return SpiderArmSurface
