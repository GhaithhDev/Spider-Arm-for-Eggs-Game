--!strict
--[[
	SpiderArmWalkMode

	Walking (anything but climbing): each claw rests on the floor under its
	slot's rest point beside the body. When it steps it lands ahead of that
	spot, where the spot will be once the step is over plus a little
	overshoot (StepLead), so the body walks past the planted claw until it
	falls behind and swings ahead again, the way the reference video's arms
	stride. Standing still, that's the spider stance: claws planted around
	the body.

	Every claw keeps to its own side of the body, the side of its slot
	(GRIP_SIDE_*): its spot never crosses the body's middle, and neither does
	anything it grips.

	When there's no floor under the spot near the body's feet (an edge, the
	gap between two cliffs), the claw looks for one on its side: further out
	(GRIP_SIDE_REACH), so over a gap the left claw finds the left cliff and
	the right claw the right one, and back along the way the body came
	(GRIP_BACKTRACK), so walking off a cliff it keeps hold of the edge
	behind (standing still, toward what it already grips instead, so it still
	holds that cliff once the body stops),
	taking the floor nearest its spot; then with rays fanned out from
	its shoulder (GRIP_FAN_*). That's what lets the arms carry the body
	across (SpiderArmSupport, SpiderClimbBridge). With no floor in reach it
	takes a wall, and with nothing it hangs free (SpiderArmDangleMode). A wall
	between the body and the spot pulls the claw in to the wall's foot.

	The resting spot is updated every frame for free; the landing spot needs
	raycasts, so it is only found when the controller asks this mode to
	resolve (stepping or dangling claws every frame, planted ones every few).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmDangleMode = require(script.Parent.SpiderArmDangleMode)
local SpiderArmSupport = require(script.Parent.Parent.SpiderArmSupport)
local SpiderArmSurface = require(script.Parent.Parent.SpiderArmSurface)
local Types = require(script.Parent.Parent.SpiderArmTypes)

-- How far ahead of its resting spot a claw lands, along the ground.
local function StepLead(context: Types.Context): Vector3
	if context.Speed < 0.1 then
		return Vector3.zero
	end
	local direction = context.FlatVelocity / context.Speed
	local lead = context.Speed * (context.StepTime + SpiderArmsConfig.STEP_LEAD)
		+ context.StepDistance * SpiderArmsConfig.STEP_OVERSHOOT
	return direction * math.min(lead, SpiderArmsConfig.MAX_LEAD)
end

-- Floor right under `aim`, if it's near the body's feet (not a drop).
local function FloorUnder(aim: Vector3, feetY: number): RaycastResult?
	local hit = SpiderArmSurface.GroundBelow(aim)
	if hit and hit.Position.Y >= feetY - SpiderArmsConfig.SUPPORT_DROP then
		return hit
	end
	return nil
end

-- Which way is this claw's own side of the body (flat, unit).
local function SideOf(arm: Types.Arm, context: Types.Context): Vector3
	return context.Frame.RightVector * (if arm.Slot.Rest.X < 0 then -1 else 1)
end

-- Whether `point` is on the claw's own side of the body's middle.
local function OnOwnSide(point: Vector3, origin: Vector3, side: Vector3): boolean
	return (point - origin):Dot(side) > 0
end

-- The flat way from the body's middle out to `aim` (unit), or zero right under it.
local function Outward(aim: Vector3, origin: Vector3): Vector3
	local outward = (aim - origin) * Vector3.new(1, 0, 1)
	return if outward.Magnitude > 1e-3 then outward.Unit else Vector3.zero
end

-- Which end of the body the claw's slot sits toward, front or back (flat,
-- unit; zero for a slot level with the body's middle).
local function EndOf(arm: Types.Arm, context: Types.Context): Vector3
	local along = arm.Slot.Rest.Z
	if math.abs(along) < 1e-3 then
		return Vector3.zero
	end
	-- Slot space looks down -Z, so a positive Z rest is behind the body.
	return context.Frame.LookVector * (if along > 0 then -1 else 1)
end

-- Pushes `aim` out to at least GRIP_SIDE_MIN on the claw's own side.
local function KeepToSide(aim: Vector3, origin: Vector3, side: Vector3): Vector3
	local out = (aim - origin):Dot(side)
	if out < SpiderArmsConfig.GRIP_SIDE_MIN then
		return aim + side * (SpiderArmsConfig.GRIP_SIDE_MIN - out)
	end
	return aim
end

-- Floor near the body's feet on the claw's side, within reach of its
-- shoulder: further out from `aim`, or back along `back`, the one nearest `aim`.
local function FloorNearby(aim: Vector3, side: Vector3, back: Vector3, origin: Vector3, shoulder: Vector3, feetY: number): RaycastResult?
	local best: RaycastResult?, bestDistance = nil, math.huge
	local function Try(point: Vector3)
		local hit = FloorUnder(point, feetY)
		if hit and OnOwnSide(hit.Position, origin, side) and (hit.Position - shoulder).Magnitude <= SpiderArmsConfig.MAX_REACH then
			local distance = (hit.Position - aim).Magnitude
			if distance < bestDistance then
				best, bestDistance = hit, distance
			end
		end
	end
	for _, distance in SpiderArmsConfig.GRIP_SIDE_REACH do
		Try(aim + side * distance)
	end
	if back.Magnitude > 0 then
		for _, distance in SpiderArmsConfig.GRIP_BACKTRACK do
			Try(aim + back * distance)
		end
	end
	return best
end

-- Reaches from the shoulder for something to grip near `aim` on the claw's
-- side: the floor hit nearest it, else the nearest wall, within MAX_REACH.
local function ReachFor(shoulder: Vector3, aim: Vector3, origin: Vector3, side: Vector3): RaycastResult?
	local outward = Outward(aim, origin)
	local bestFloor: RaycastResult?, bestWall: RaycastResult? = nil, nil
	local floorDistance, wallDistance = math.huge, math.huge
	local function Try(target: Vector3)
		local direction = target - shoulder
		if direction.Magnitude < 1e-3 then
			return
		end
		local hit = SpiderArmSurface.GripAlong(shoulder, direction.Unit * SpiderArmsConfig.MAX_REACH)
		if not hit or not OnOwnSide(hit.Position, origin, side) then
			return
		end
		local distance = (hit.Position - aim).Magnitude
		if SpiderArmSurface.IsFloor(hit) then
			if distance < floorDistance then
				bestFloor, floorDistance = hit, distance
			end
		elseif distance < wallDistance then
			bestWall, wallDistance = hit, distance
		end
	end
	for _, drop in SpiderArmsConfig.GRIP_FAN_DROPS do
		Try(aim - Vector3.yAxis * drop)
	end
	Try(aim + outward * SpiderArmsConfig.GRIP_FAN_OUTWARD)
	return bestFloor or bestWall
end

-- Finds where the claw lands and fills the desire; false when there's nothing to grip.
local function Resolve(rig: Types.Rig, arm: Types.Arm, context: Types.Context, rest: Vector3): boolean
	local lead = StepLead(context)
	local origin = context.Frame.Position
	local side = SideOf(arm, context)
	local aim = KeepToSide(rest + lead, origin, side)
	local wall = SpiderArmSurface.Blocked(origin, aim)
	if wall then
		aim = wall - (aim - origin).Unit * SpiderArmsConfig.WALL_GAP
		lead = Vector3.zero
	end
	local feetY = SpiderArmSupport.FeetHeight(rig)
	local hit = FloorUnder(aim, feetY)
	local falling = not rig.Supported and context.Velocity.Y < -SpiderArmsConfig.FALLING_SKIP_SPEED
	if not hit and not falling then
		-- Before the first draw the shoulder isn't known yet; reach from the body.
		local shoulder = if arm.ShoulderPosition.Magnitude > 0 then arm.ShoulderPosition else origin
		-- Back the way the body came; standing still (held over a gap), toward
		-- what the claw already grips, so it keeps that cliff rather than letting
		-- go once the body stops, whatever way the body turns. Holding nothing,
		-- toward the claw's own end of the body.
		local back = if context.Speed > 0.1 then -context.FlatVelocity / context.Speed
			elseif not arm.Desire.Free then Outward(arm.Desire.Position, aim)
			else EndOf(arm, context)
		hit = FloorNearby(aim, side, back, origin, shoulder, feetY) or ReachFor(shoulder, aim, origin, side)
		-- A hold found away from the spot is where the claw rests, not a stride ahead of it.
		lead = Vector3.zero
	end
	if not hit then
		return false
	end
	local desire = arm.Desire
	desire.Position = hit.Position
	desire.Rest = hit.Position - lead
	desire.RestOffset = desire.Rest - rest
	desire.Normal = hit.Normal
	desire.Free = false
	desire.Instance = hit.Instance
	desire.Material = hit.Material
	return true
end

local SpiderArmWalkMode: Types.Mode = {
	Name = "Walk",
	Applies = function(): boolean
		return true
	end,
	Desire = function(rig: Types.Rig, arm: Types.Arm, context: Types.Context, resolve: boolean)
		local rest = context.Frame * arm.Slot.Rest
		if resolve or arm.Desire.Free then
			if not Resolve(rig, arm, context, rest) then
				SpiderArmDangleMode.Desire(rig, arm, context, resolve)
			end
			return
		end
		-- Planted and not due a re-check: keep the last landing spot and move the
		-- resting spot along with the body, where it was relative to the slot.
		arm.Desire.Rest = rest + arm.Desire.RestOffset
	end,
}

return SpiderArmWalkMode
