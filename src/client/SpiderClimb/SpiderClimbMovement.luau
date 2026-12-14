--!strict
--[[
	SpiderClimbMovement

	One frame of climbing along whatever wall the arms hold. Up/down and
	left/right input moves the body across the wall's face (left and right
	are the climber's own, facing the wall, whichever way the camera points).
	The wall is found again under each step, so the climb follows bumps,
	slopes and curves:
	  - running into another wall (an inside corner) switches onto it,
	  - stepping past a side edge wraps round the outside corner,
	  - climbing past the top onto a floor hands over to the climb over the
	    ledge (SpiderClimbMantle),
	  - climbing down onto the ground ends the climb,
	  - nothing to hold any more (the wall moved or vanished) lets go.
	  - a step blocked by something sticking out of the wall (a lip under the
	    top, trim, a pillar) steps out onto that thing's face,
	A box the size of the body is swept along each step (sideways and up/down
	separately, so it slides along a ledge rather than sticking), since the
	body's collisions are off while climbing.

	Every distance is in SpiderClimbConfig.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Modules
local SpiderArmSurface = require(script.Parent.Parent.SpiderArms.SpiderArmSurface)

export type Wall = {
	-- Out of the wall, at the spot the body holds.
	Normal: Vector3,
	-- Where the root is held: WALL_OFFSET out from the wall.
	Target: Vector3,
}

-- What a frame of climbing came to.
export type Outcome = "Climbing" | "Grounded" | "Ledge" | "Lost"

local SpiderClimbMovement = {}

-- The root's CFrame for holding `wall`: at its target, upright, facing it.
function SpiderClimbMovement.Facing(wall: Wall): CFrame
	local inward = -wall.Normal * Vector3.new(1, 0, 1)
	if inward.Magnitude < 1e-3 then
		inward = -Vector3.zAxis
	end
	return CFrame.lookAlong(wall.Target, inward.Unit)
end

-- Holds onto a wall hit: the root sits WALL_OFFSET out from it.
function SpiderClimbMovement.FromHit(hit: RaycastResult): Wall
	return { Normal = hit.Normal, Target = hit.Position + hit.Normal * SpiderClimbConfig.WALL_OFFSET }
end

-- Climb speeds (studs/s) for a body walking at `walkSpeed`: (up/down, sideways).
function SpiderClimbMovement.Speeds(walkSpeed: number): (number, number)
	local climb = math.min(walkSpeed * SpiderClimbConfig.CLIMB_SPEED_FACTOR, SpiderClimbConfig.MAX_CLIMB_SPEED)
	local sideways = math.min(climb * SpiderClimbConfig.SIDEWAYS_FACTOR, SpiderClimbConfig.MAX_SIDEWAYS_SPEED)
	return climb, sideways
end

-- The wall face behind `position`, looking back along -normal.
local function WallBehind(position: Vector3, normal: Vector3): RaycastResult?
	return SpiderArmSurface.WallAlong(position, -normal * (SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.WALL_PROBE))
end

-- A wall straight ahead of the step (an inside corner) to switch onto.
local function InsideCorner(wall: Wall, step: Vector3): RaycastResult?
	local hit = SpiderArmSurface.WallAlong(wall.Target, step.Unit * (step.Magnitude + SpiderClimbConfig.WALL_OFFSET))
	if hit and math.deg(math.acos(math.clamp(hit.Normal:Dot(wall.Normal), -1, 1))) >= SpiderClimbConfig.INNER_CORNER_ANGLE then
		return hit
	end
	return nil
end

-- The face round the corner past a side edge: look back from just beyond the
-- edge toward where the body came from.
local function OutsideCorner(wall: Wall, candidate: Vector3, sideways: Vector3): RaycastResult?
	local behind = candidate - wall.Normal * (SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.WALL_PROBE * 0.5)
	return SpiderArmSurface.WallAlong(behind, -sideways.Unit * (SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.WALL_PROBE))
end

-- Something sticking out of the wall blocked a step along `direction`: find
-- that thing's face just past the body's box, and if it stands out from the
-- wall by no more than MAX_STEP_OUT, move the hold out onto it.
local function StepOut(wall: Wall, direction: Vector3, reach: number): boolean
	local out = SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.MAX_STEP_OUT
	local origin = wall.Target + direction * reach + wall.Normal * (out - SpiderClimbConfig.WALL_OFFSET)
	local face = SpiderArmSurface.WallAlong(origin, -wall.Normal * (out + SpiderClimbConfig.WALL_PROBE))
	if not face then
		return false
	end
	-- How much further out than the held wall the face stands.
	local standsOut = (face.Position - (wall.Target - wall.Normal * SpiderClimbConfig.WALL_OFFSET)):Dot(wall.Normal)
	if standsOut < SpiderClimbConfig.MIN_STEP_OUT or standsOut > SpiderClimbConfig.MAX_STEP_OUT then
		return false
	end
	wall.Normal = face.Normal
	wall.Target += wall.Normal * standsOut
	return true
end

-- A floor just over the top edge to climb onto: looked for from above, a
-- little in from the edge.
function SpiderClimbMovement.LedgeTop(wall: Wall): RaycastResult?
	local over = wall.Target - wall.Normal * (SpiderClimbConfig.WALL_OFFSET + SpiderClimbConfig.LEDGE_IN)
		+ Vector3.yAxis * SpiderClimbConfig.LEDGE_REACH
	local floor = SpiderArmSurface.FloorAlong(over, -Vector3.yAxis * (SpiderClimbConfig.LEDGE_REACH * 2))
	if floor and floor.Position.Y > wall.Target.Y - SpiderClimbConfig.LEDGE_REACH then
		return floor
	end
	return nil
end

-- Moves `wall` one frame along its face for `input` (X right, Y up) at the
-- given speeds. `standHeight` is how far the root sits above the ground when
-- standing. Updates `wall` in place. For "Ledge", also returns the floor to
-- climb onto.
function SpiderClimbMovement.Step(wall: Wall, input: Vector2, climbSpeed: number, sidewaysSpeed: number, standHeight: number, dt: number): (Outcome, RaycastResult?)
	local up, right = SpiderArmSurface.WallAxes(wall.Normal)
	local step = (right * input.X * sidewaysSpeed + up * input.Y * climbSpeed) * dt
	if step.Magnitude < 1e-4 then
		-- Holding still: just make sure there's still something to hold.
		return if WallBehind(wall.Target, wall.Normal) then "Climbing" else "Lost"
	end

	if input.Y < 0 and SpiderArmSurface.FloorAlong(wall.Target, -Vector3.yAxis * (standHeight + SpiderClimbConfig.GROUND_SLACK)) then
		return "Grounded"
	end

	local corner = InsideCorner(wall, step)
	if corner then
		local switched = SpiderClimbMovement.FromHit(corner)
		wall.Normal, wall.Target = switched.Normal, switched.Target
		return "Climbing"
	end

	local box = CFrame.lookAlong(wall.Target, -wall.Normal, up)
	local wantSideways = right * step:Dot(right)
	local wantVertical = up * step:Dot(up)
	local sideways = SpiderArmSurface.Sweep(box, SpiderClimbConfig.BODY_BOX, wantSideways)
	local vertical = SpiderArmSurface.Sweep(box + sideways, SpiderClimbConfig.BODY_BOX, wantVertical)

	-- Blocked by something sticking out: climb out onto it.
	local half = SpiderClimbConfig.BODY_BOX / 2
	if wantVertical.Magnitude > 1e-4 and vertical.Magnitude < wantVertical.Magnitude - 1e-3
		and StepOut(wall, wantVertical.Unit, half.Y + wantVertical.Magnitude + SpiderClimbConfig.WALL_PROBE)
	then
		return "Climbing"
	end
	if wantSideways.Magnitude > 1e-4 and sideways.Magnitude < wantSideways.Magnitude - 1e-3
		and StepOut(wall, wantSideways.Unit, half.X + wantSideways.Magnitude + SpiderClimbConfig.WALL_PROBE)
	then
		return "Climbing"
	end
	local candidate = wall.Target + sideways + vertical

	local face = WallBehind(candidate, wall.Normal)
	if face then
		local moved = SpiderClimbMovement.FromHit(face)
		wall.Normal, wall.Target = moved.Normal, moved.Target
		return "Climbing"
	end

	-- Past an edge of the face.
	if input.Y > SpiderClimbConfig.EDGE_INPUT then
		local floor = SpiderClimbMovement.LedgeTop(wall)
		if floor then
			return "Ledge", floor
		end
	end
	if math.abs(input.X) > SpiderClimbConfig.EDGE_INPUT and sideways.Magnitude > 1e-4 then
		local round = OutsideCorner(wall, candidate, sideways)
		if round then
			local wrapped = SpiderClimbMovement.FromHit(round)
			wall.Normal, wall.Target = wrapped.Normal, wrapped.Target
			return "Climbing"
		end
	end
	-- Nowhere to go that way: stay put, still holding the current face (if
	-- it's still there: a wall that moved or vanished lets go).
	return if WallBehind(wall.Target, wall.Normal) then "Climbing" else "Lost"
end

return SpiderClimbMovement
