--[[
	SpiderClimbConfig

	Climbing with the spider arms: hold jump (Space, the mobile jump button,
	the gamepad's A) next to any visible, collidable surface and the arms
	grab it; move to climb up, down, left and right along it, round its
	corners and over its top. Let go of jump to drop. There's no stamina.
	Jumping itself is gone for anyone the arms are carrying: the jump input
	only climbs.

	Read by the client's SpiderClimb modules, the arms' climb mode and the
	server's SpiderArmsService (which replicates who is climbing).
]]

local SpiderClimbConfig = {}

------------------------------------------------------------------------
-- What can be climbed
------------------------------------------------------------------------

-- A surface counts as a wall when it is collidable (CanCollide), more
-- visible than this Transparency (invisible barriers and zones don't count),
-- not part of a player or creature, and steep: the absolute Y of its normal
-- at most MAX_WALL_NORMAL_Y (0.7 = about 45 degrees from vertical or
-- steeper; flatter is floor, more overhanging is ceiling).
SpiderClimbConfig.MAX_TRANSPARENCY = 0.9
SpiderClimbConfig.MAX_WALL_NORMAL_Y = 0.7

-- How far in front of the body (studs, from the root, horizontally) the arms
-- can grab a wall to start climbing: along the way the body faces and the way
-- it's moving.
SpiderClimbConfig.GRAB_REACH = 4.5

------------------------------------------------------------------------
-- On the wall
------------------------------------------------------------------------

-- Studs between the wall's surface and the body's root while climbing.
SpiderClimbConfig.WALL_OFFSET = 1.4

-- Every client's arms look for a climbing character's wall this many studs
-- past WALL_OFFSET in front of its body, and lay their claws onto that face
-- from as far out.
SpiderClimbConfig.ARM_WALL_SEARCH = 3

-- Climb speed is the player's WalkSpeed times CLIMB_SPEED_FACTOR, at most
-- MAX_CLIMB_SPEED studs/s; sideways is SIDEWAYS_FACTOR of that, at most
-- MAX_SIDEWAYS_SPEED, so a high Strength stat can't fling a climber off an edge.
SpiderClimbConfig.CLIMB_SPEED_FACTOR = 0.6
SpiderClimbConfig.MAX_CLIMB_SPEED = 90
SpiderClimbConfig.SIDEWAYS_FACTOR = 0.8
SpiderClimbConfig.MAX_SIDEWAYS_SPEED = 60

-- Each step re-finds the wall by looking back at it from where the body is
-- heading, this many studs past WALL_OFFSET, so the climb follows bumps,
-- slopes and curved surfaces.
SpiderClimbConfig.WALL_PROBE = 1.6

-- A wall the body runs into while climbing (an inside corner) is switched to
-- when its face turns at least this many degrees from the current one.
SpiderClimbConfig.INNER_CORNER_ANGLE = 25

-- Size (studs: across, up, out from the wall) of the box swept along each
-- step so ledges and beams stop the body; collisions are off while climbing.
SpiderClimbConfig.BODY_BOX = Vector3.new(2.6, 4.6, 1)

-- A step blocked by something sticking out of the wall (a lip, trim, a
-- pillar) climbs out onto that thing's own face when it sticks out at most
-- this many studs further than the wall the body holds; anything deeper
-- stops the body like a ledge.
SpiderClimbConfig.MAX_STEP_OUT = 3
-- ...and at least this many studs (less is the same face, not a lip).
SpiderClimbConfig.MIN_STEP_OUT = 0.05

-- How far the stick or keys must be pushed (0..1) to count as climbing over
-- a top edge or round a side corner, so a slight drift doesn't trigger either.
SpiderClimbConfig.EDGE_INPUT = 0.3

-- Studs a swept body stops short of whatever it would hit.
SpiderClimbConfig.SWEEP_SKIN = 0.05

-- How the body is held: AlignPosition responsiveness (higher = snappier
-- following of the climb target) and AlignOrientation responsiveness, both
-- with MAX_FORCE as their force/torque limit.
SpiderClimbConfig.POSITION_RESPONSIVENESS = 120
SpiderClimbConfig.TURN_RESPONSIVENESS = 25
SpiderClimbConfig.MAX_FORCE = 1e7

-- Something else moved the body (a teleport, a knockback) when it ends up
-- this many studs from where the climb is holding it: the arms let go.
SpiderClimbConfig.DRIFT_LIMIT = 10

------------------------------------------------------------------------
-- Getting off
------------------------------------------------------------------------

-- Climbing up past a wall's top edge: if there's a floor (a surface whose
-- normal Y is at least MIN_FLOOR_NORMAL_Y) within LEDGE_REACH studs past the
-- edge, the arms haul the body over onto it, going up then in, over
-- MANTLE_TIME seconds. The body lands LEDGE_IN studs in from the edge.
SpiderClimbConfig.LEDGE_REACH = 4
SpiderClimbConfig.LEDGE_IN = 2.5
SpiderClimbConfig.MIN_FLOOR_NORMAL_Y = 0.6
SpiderClimbConfig.MANTLE_TIME = 0.35
-- Studs the body rises above the floor's height before moving in over it, to clear the lip.
SpiderClimbConfig.MANTLE_CLEARANCE = 0.6

-- Climbing down: the climb ends (the body is carried on the ground again)
-- once there's ground within the body's hip height plus this many studs
-- below the root.
SpiderClimbConfig.GROUND_SLACK = 0.6

-- Seconds after letting go before the same jump hold can grab a wall again,
-- so releasing at a wall doesn't instantly re-grab it.
SpiderClimbConfig.REGRAB_COOLDOWN = 0.25

------------------------------------------------------------------------
-- Bridging (carried over a gap)
------------------------------------------------------------------------

-- Walking off an edge while the arms still hold the body up (a claw on each
-- cliff), the body is carried at the height it left the ground, moving at
-- its WalkSpeed times BRIDGE_SPEED_FACTOR, until there's ground near its
-- feet again (no more than SpiderArmsConfig.SUPPORT_DROP below them: a small
-- step down is just walking, not a gap) or the arms lose their hold and it
-- drops onto its legs.
SpiderClimbConfig.BRIDGE_SPEED_FACTOR = 1
-- Never faster than this (studs/s), so a high Strength stat can't fling the
-- body across a gap before the arms can keep up.
SpiderClimbConfig.MAX_BRIDGE_SPEED = 60

------------------------------------------------------------------------
-- Replication
------------------------------------------------------------------------

-- Character attribute (boolean) the server sets while a player climbs, so
-- every client's arms grip the wall instead of the ground.
SpiderClimbConfig.CLIMBING_ATTRIBUTE = "SpiderClimbing"
-- The climber's own client keeps its climbing state in this client-only
-- attribute instead (set the moment it grabs or lets go, never overwritten
-- by the server's copy arriving a round trip later).
SpiderClimbConfig.LOCAL_CLIMBING_ATTRIBUTE = "SpiderClimbingHere"
-- Fewest seconds between climb start/stop requests the server accepts from
-- one player.
SpiderClimbConfig.REQUEST_COOLDOWN = 0.25

return SpiderClimbConfig
