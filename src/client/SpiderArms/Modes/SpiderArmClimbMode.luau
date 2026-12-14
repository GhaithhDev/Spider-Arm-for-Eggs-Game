--!strict
--[[
	SpiderArmClimbMode

	On a wall: while a character climbs (SpiderClimbConfig.CLIMBING_ATTRIBUTE,
	replicated by the server) and there's a wall in front of its body, each
	claw grips the wall's face around the body, hand over hand like the
	reference video. The slot's rest point is laid onto the wall: its
	sideways offset stays sideways, and resting forward on the ground becomes
	reaching up the wall (back becomes down). Moving, a claw lands ahead of
	its spot along the climb, the same stride rule as walking, so the leading
	claw reaches far in the climb's direction and the others trail.

	The wall is found once per character per frame (a ray along the way its
	body faces, which the climb keeps square to the wall); claws are placed
	by rays back onto the face. Every distance is in the configs.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Modules
local SpiderArmDangleMode = require(script.Parent.SpiderArmDangleMode)
local SpiderArmSupport = require(script.Parent.Parent.SpiderArmSupport)
local SpiderArmSurface = require(script.Parent.Parent.SpiderArmSurface)
local Types = require(script.Parent.Parent.SpiderArmTypes)

type Wall = { Normal: Vector3, Up: Vector3, Right: Vector3, Base: Vector3 }

-- This frame's wall per climbing rig (set in Applies, read in Desire).
local walls: { [Types.Rig]: Wall } = setmetatable({}, { __mode = "k" }) :: any

local function FindWall(rig: Types.Rig): Wall?
	local root = rig.Root
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if facing.Magnitude < 1e-3 then
		return nil
	end
	local hit = SpiderArmSurface.WallAlong(root.Position, facing.Unit * (SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.ARM_WALL_SEARCH))
	if not hit then
		return nil
	end
	local normal = hit.Normal
	local up, right = SpiderArmSurface.WallAxes(normal)
	return {
		Normal = normal,
		Up = up,
		Right = right,
		-- The root laid onto the wall's plane.
		Base = root.Position - normal * (root.Position - hit.Position):Dot(normal),
	}
end

-- The body's movement along the wall's face.
local function AlongWall(context: Types.Context, wall: Wall): Vector3
	return context.Velocity - wall.Normal * context.Velocity:Dot(wall.Normal)
end

-- How far ahead along the climb a claw lands.
local function StepLead(context: Types.Context, wall: Wall): Vector3
	local along = AlongWall(context, wall)
	local speed = along.Magnitude
	if speed < 0.1 then
		return Vector3.zero
	end
	local lead = speed * (context.StepTime + SpiderArmsConfig.STEP_LEAD) + context.StepDistance * SpiderArmsConfig.STEP_OVERSHOOT
	return along / speed * math.min(lead, SpiderArmsConfig.MAX_LEAD)
end

-- The wall's face behind `point`.
local function FaceAt(point: Vector3, wall: Wall): RaycastResult?
	local out = SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.ARM_WALL_SEARCH
	return SpiderArmSurface.WallAlong(point + wall.Normal * out, -wall.Normal * (out * 2))
end

local SpiderArmClimbMode: Types.Mode = {
	Name = "Climb",
	Applies = function(rig: Types.Rig, _context: Types.Context): boolean
		if not SpiderArmSupport.IsClimbing(rig) then
			walls[rig] = nil
			return false
		end
		local wall = FindWall(rig)
		walls[rig] = wall
		return wall ~= nil
	end,
	SurfaceSpeed = function(rig: Types.Rig, context: Types.Context): number
		local wall = walls[rig]
		return if wall then AlongWall(context, wall).Magnitude else context.Speed
	end,
	Desire = function(rig: Types.Rig, arm: Types.Arm, context: Types.Context, resolve: boolean)
		local wall = walls[rig]
		if not wall then
			SpiderArmDangleMode.Desire(rig, arm, context, resolve)
			return
		end
		local slot = arm.Slot
		local slotRest = wall.Base + wall.Right * slot.Rest.X + wall.Up * -slot.Rest.Z
		if not resolve and not arm.Desire.Free then
			arm.Desire.Rest = slotRest + arm.Desire.RestOffset
			return
		end
		local rest = slotRest
		local lead = StepLead(context, wall)
		local hit = FaceAt(rest + lead, wall)
		if not hit then
			-- Past an edge of the wall: try nearer the body.
			rest = rest:Lerp(wall.Base, SpiderArmsConfig.LEDGE_PULL_IN)
			lead *= 1 - SpiderArmsConfig.LEDGE_PULL_IN
			hit = FaceAt(rest + lead, wall)
		end
		if not hit then
			SpiderArmDangleMode.Desire(rig, arm, context, resolve)
			return
		end
		local desire = arm.Desire
		desire.Position = hit.Position
		desire.Rest = hit.Position - lead
		desire.RestOffset = desire.Rest - slotRest
		desire.Normal = hit.Normal
		desire.Free = false
		desire.Instance = hit.Instance
		desire.Material = hit.Material
	end,
}

return SpiderArmClimbMode
