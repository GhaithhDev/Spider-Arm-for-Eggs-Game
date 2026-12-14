--!strict
--[[
	SpiderClimbBridge

	One frame of being carried over a gap: the arms grip the floor on either
	side (a cliff each) and walk the body across at the height it left the
	ground. Movement input moves it level, at its WalkSpeed
	(BRIDGE_SPEED_FACTOR); it keeps facing where the camera looks, the same
	turn as walking (SpiderArmFacing.TowardCamera). A box the size of the body
	is swept along each step, since collisions are off while the body is held.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Modules
local SpiderArmFacing = require(script.Parent.Parent.SpiderArms.SpiderArmFacing)
local SpiderArmSurface = require(script.Parent.Parent.SpiderArms.SpiderArmSurface)

export type Bridge = {
	-- Where the root is held, and the flat way the body faces.
	Target: Vector3,
	Look: Vector3,
}

local SpiderClimbBridge = {}

-- Starts carrying the body from where its root is now.
function SpiderClimbBridge.new(root: BasePart): Bridge
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return {
		Target = root.Position,
		Look = if look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis,
	}
end

-- The root's CFrame for this frame of the bridge.
function SpiderClimbBridge.Facing(bridge: Bridge): CFrame
	return CFrame.lookAlong(bridge.Target, bridge.Look)
end

-- Moves the bridge one frame along `moveDirection` (Humanoid.MoveDirection)
-- for a body walking at `walkSpeed`.
function SpiderClimbBridge.Step(bridge: Bridge, moveDirection: Vector3, walkSpeed: number, dt: number)
	local flat = moveDirection * Vector3.new(1, 0, 1)
	if flat.Magnitude > 1e-3 then
		local speed = math.min(walkSpeed * SpiderClimbConfig.BRIDGE_SPEED_FACTOR, SpiderClimbConfig.MAX_BRIDGE_SPEED)
		local step = flat * (speed * dt)
		bridge.Target += SpiderArmSurface.Sweep(SpiderClimbBridge.Facing(bridge), SpiderClimbConfig.BODY_BOX, step)
	end
	bridge.Look = SpiderArmFacing.TowardCamera(bridge.Look, dt) or bridge.Look
end

return SpiderClimbBridge
