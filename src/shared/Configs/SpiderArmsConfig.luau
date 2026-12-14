--[[
	SpiderArmsConfig

	Everything about how the spider arms look and move. The arms are cosmetic:
	every client builds every character's arms from that player's
	SpiderArmCount attribute (set by the server) and moves them on its own, so
	nothing here is replicated or trusted.

	An arm is a socket on the character's back, a fixed number of segments laid
	along a curve from that socket to the claw, and the claw (a cup with three
	hinged prongs). Each frame a movement mode (walk, dangle...) says where
	each claw wants to be; the gait decides when a claw lets go and swings to
	its new spot, and the rig draws it.

	Reads Shared.Assets.SpiderArms.<Skin>: Hub, Socket, Segment, Claw, Prong
	(each a BasePart or a Model). Attachments they carry:
	  Hub.Base, Socket.Base  where the piece meets the torso, its LookVector
	                     pointing away from the body
	  Socket.ArmOut      where the arm leaves the socket
	  Segment            (none) its core tube runs along its Z axis
	  Claw.ArmIn         where the arm enters the cup
	  Claw.Tip           level of the prong tips: the point that touches the surface
	  Claw.Prong1..3     each prong's hinge (Z = hinge axis, X = out from the cup)
	  Claw.TrailTop / TrailBottom  ends of the swing Trail (Claw's Trail, Enabled off)
	  Prong.Hinge        the prong's own hinge point
	Meshes come from RobloxDev/Art/SpiderArm/sa_arm_parts.py.
]]

local SpiderArmsConfig = {}

------------------------------------------------------------------------
-- Count and skin
------------------------------------------------------------------------

-- Player attribute (number) the server sets: how many arms that player has.
SpiderArmsConfig.COUNT_ATTRIBUTE = "SpiderArmCount"
-- Player attribute (string) naming the skin folder under Assets.SpiderArms.
-- Missing or unknown means DEFAULT_SKIN.
SpiderArmsConfig.SKIN_ATTRIBUTE = "SpiderArmSkin"

SpiderArmsConfig.START_ARMS = 2 -- arms every player starts with
SpiderArmsConfig.MAX_ARMS = 8 -- the most arms anyone can have (one per Slots entry)
SpiderArmsConfig.DEFAULT_SKIN = "Default"

------------------------------------------------------------------------
-- The body the arms carry
------------------------------------------------------------------------

-- The arms only hold the body up while they have something to stand on.
-- A body is supported while at least SUPPORT_FRACTION of its arms (rounded
-- up, at least one) grip a floor no more than SUPPORT_DROP studs below its
-- feet (a cliff top across a gap counts; ground far below, or a wall, doesn't),
-- or while it climbs. It stays supported for SUPPORT_GRACE seconds after
-- losing that, so the arms' turn-taking never drops it mid-stride.
SpiderArmsConfig.SUPPORT_FRACTION = 0.5
SpiderArmsConfig.SUPPORT_DROP = 3
SpiderArmsConfig.SUPPORT_GRACE = 0.12

-- Studs the arms hold a supported body up off the ground: the owner's client
-- adds this to its character's HipHeight while the arms support it and takes
-- it away (the body settles onto its legs and walks normally) when they don't,
-- moving at LIFT_RATE studs/s. R15 only; R6 bodies stay on their legs.
SpiderArmsConfig.BODY_LIFT = 2.2
SpiderArmsConfig.LIFT_RATE = 10

-- Character attribute (boolean) another system sets while it owns the body:
-- riding a mount, locked on the training station. While true the arms leave the
-- character's pose and facing alone (the arms themselves keep moving).
SpiderArmsConfig.PAUSE_ATTRIBUTE = "SpiderBodyPaused"
-- Character attribute (boolean) a local system sets while it steers the
-- body's rotation itself (admin fly): the local player's body stops turning
-- toward the camera and leaves Humanoid.AutoRotate alone.
SpiderArmsConfig.ROTATION_OWNER_ATTRIBUTE = "RotationOwned"

-- How the carried body hangs, replacing the walk/run animations (R15 only;
-- an R6 character keeps its own animations). Angles in degrees. "Swing" is
-- how far the body's movement (in its own frame, smoothed) pushes a limb at
-- FULL_SWING_SPEED studs/s or faster; slower movement swings it in proportion.
SpiderArmsConfig.BodyPose = {
	-- How quickly the hanging body reacts to a change of movement, as an
	-- exponential rate (per second; the gap shrinks by e^(-rate * seconds)):
	-- lower = the legs keep swinging longer after a stop.
	Follow = 5,
	FULL_SWING_SPEED = 45,
	-- Whole-body tilt toward the movement (forward, sideways).
	LeanForward = 14,
	LeanSide = 16,
	-- Legs trail behind the movement, slightly apart, knees bent.
	HipSwingForward = 38,
	HipSwingSide = 24,
	HipSpread = 7,
	Knee = 22,
	KneeSwing = 18,
	-- Arms hang a little out from the sides and trail the same way.
	ShoulderSwingForward = 26,
	ShoulderSwingSide = 18,
	ShoulderSpread = 10,
	Elbow = 18,
	-- Idle dangle: each limb drifts by up to this much, this many times a second.
	Sway = 5,
	SwaySpeed = 0.5,
}

-- The local player's body turns to face where the camera looks (not where
-- it walks), like the reference. Turn speed as an exponential rate (per
-- second): the remaining angle shrinks by e^(-rate * seconds), so at 10 it's
-- about two thirds of the way round in 0.1 s.
SpiderArmsConfig.FACE_CAMERA_RATE = 10

------------------------------------------------------------------------
-- Look
------------------------------------------------------------------------

-- Name of the Highlight under Shared.Assets.SpiderArms (black outline, no
-- fill) cloned onto the arms container, so every arm and hub is outlined
-- with one Highlight.
SpiderArmsConfig.OUTLINE = "Outline"

-- An arm draws one segment every SEGMENT_SPACING studs along its curve, so
-- its collars read as separate rings, up to SEGMENTS of them; a longer arm
-- spreads those apart. The segment's core tube is 1 stud long, so keep
-- MAX_REACH's curve length under about SEGMENTS * 0.95 studs or the core
-- shows gaps.
SpiderArmsConfig.SEGMENT_SPACING = 0.45
SpiderArmsConfig.SEGMENTS = 36

-- How strongly the arm bows, as fractions of the socket-to-claw distance.
-- Leaving the socket it heads out along the socket's direction for
-- SHOULDER_PULL of that distance; arriving at the claw it comes in along the
-- surface normal from ARRIVE_PULL of it. Higher = rounder, higher arches.
SpiderArmsConfig.SHOULDER_PULL = 0.5
SpiderArmsConfig.ARRIVE_PULL = 0.4
-- Extra height (studs) added to the shoulder bow, so even a claw planted far
-- out arches up over the shoulder first, like the reference's spider stance.
SpiderArmsConfig.SHOULDER_LIFT = 0.8

-- Prong hinge angle in degrees: positive swings the tips outward.
SpiderArmsConfig.PRONG_CLOSED_ANGLE = -12 -- gripping a surface
SpiderArmsConfig.PRONG_OPEN_ANGLE = 28 -- swinging or dangling
-- How fast the prongs open (per second, as a fraction of the full travel).
-- Closing is a spring instead, so it snaps shut on landing (PLANT_SNAP).
SpiderArmsConfig.PRONG_OPEN_RATE = 6
-- The hinge never goes outside this range (degrees), whatever a long frame does.
SpiderArmsConfig.PRONG_ANGLE_RANGE = NumberRange.new(-40, 60)

-- Where the hub sits: its Base on the torso's back face, raised by this
-- fraction of the torso's height.
SpiderArmsConfig.HUB_HEIGHT = 0.1

-- Arm slots in the order arms are added: a player with N arms uses the first
-- N. Positions are fractions of the torso's size from its centre (X right, Y
-- up, Z toward the back), so they fit R6, R15 and scaled avatars.
--   Socket     where the socket's Base sits on the torso (Z 0.5 = the back face)
--   Direction  which way the arm leaves the socket, in torso space
--   Rest       where the claw rests on the ground, in studs from the
--              HumanoidRootPart (X right, Z forward is negative)
--   Group      gait group: a claw only lifts while every claw of the other
--              group is planted, so the arms take turns
--   Dangle     where the claw hangs while airborne, in studs from the
--              HumanoidRootPart
--   Guard      where the claw waits between punches on a training station, in
--              studs from the HumanoidRootPart (Z forward is negative). Wide
--              out to the sides, top socket highest and ~1.4 studs between
--              heights, so each arm takes its own path round the body and no
--              two claws (1.2 studs wide) overlap.
export type Slot = {
	Socket: Vector3,
	Direction: Vector3,
	Rest: Vector3,
	Group: number,
	Dangle: Vector3,
	Guard: Vector3,
}
SpiderArmsConfig.Slots = {
	{ Socket = Vector3.new(-0.42, 0.32, 0.5), Direction = Vector3.new(-0.9, 0.35, 0.25), Rest = Vector3.new(-5.5, 0, -1.5), Group = 1, Dangle = Vector3.new(-3.5, 1.5, 1.2), Guard = Vector3.new(-3, 2.6, -2) },
	{ Socket = Vector3.new(0.42, 0.32, 0.5), Direction = Vector3.new(0.9, 0.35, 0.25), Rest = Vector3.new(5.5, 0, -1.5), Group = 2, Dangle = Vector3.new(3.5, 1.5, 1.2), Guard = Vector3.new(3, 2.6, -2) },
	{ Socket = Vector3.new(-0.38, 0.02, 0.5), Direction = Vector3.new(-0.9, 0.15, 0.4), Rest = Vector3.new(-6, 0, 1), Group = 2, Dangle = Vector3.new(-3.7, 0.2, 1.8), Guard = Vector3.new(-3.4, 1.2, -1.6) },
	{ Socket = Vector3.new(0.38, 0.02, 0.5), Direction = Vector3.new(0.9, 0.15, 0.4), Rest = Vector3.new(6, 0, 1), Group = 1, Dangle = Vector3.new(3.7, 0.2, 1.8), Guard = Vector3.new(3.4, 1.2, -1.6) },
	{ Socket = Vector3.new(-0.34, -0.26, 0.5), Direction = Vector3.new(-0.85, 0, 0.55), Rest = Vector3.new(-5.5, 0, 3.5), Group = 1, Dangle = Vector3.new(-3.2, -1, 2.4), Guard = Vector3.new(-3.1, -0.2, -1.8) },
	{ Socket = Vector3.new(0.34, -0.26, 0.5), Direction = Vector3.new(0.85, 0, 0.55), Rest = Vector3.new(5.5, 0, 3.5), Group = 2, Dangle = Vector3.new(3.2, -1, 2.4), Guard = Vector3.new(3.1, -0.2, -1.8) },
	{ Socket = Vector3.new(-0.28, -0.48, 0.5), Direction = Vector3.new(-0.7, -0.2, 0.7), Rest = Vector3.new(-4, 0, 5.5), Group = 2, Dangle = Vector3.new(-2.6, -2, 2.8), Guard = Vector3.new(-2.4, -1.5, -2.2) },
	{ Socket = Vector3.new(0.28, -0.48, 0.5), Direction = Vector3.new(0.7, -0.2, 0.7), Rest = Vector3.new(4, 0, 5.5), Group = 1, Dangle = Vector3.new(2.6, -2, 2.8), Guard = Vector3.new(2.4, -1.5, -2.2) },
} :: { Slot }

------------------------------------------------------------------------
-- Walking
------------------------------------------------------------------------

-- Studs above a claw's rest point to start the ground ray, and how far down
-- it looks. A claw whose ground is further down than this dangles instead.
SpiderArmsConfig.GROUND_PROBE_UP = 6
SpiderArmsConfig.GROUND_PROBE_DOWN = 14
-- A root part that moves this many studs further in one frame than its own
-- velocity explains was teleported: the claws let go and re-find the ground
-- instead of swinging across the map.
SpiderArmsConfig.TELEPORT_DISTANCE = 30

-- A claw whose spot is behind a wall plants this many studs short of the wall
-- (studs), so the claw doesn't clip into it.
SpiderArmsConfig.WALL_GAP = 1.2
-- A climbing claw whose spot is off the wall's edge tries this fraction of
-- the way back toward the body before hanging free.
SpiderArmsConfig.LEDGE_PULL_IN = 0.5

-- Where a walking claw grips when there's no floor right under its spot near
-- the body's feet (an edge, a gap between two cliffs): rays from its shoulder
-- toward its spot lowered by each of GRIP_FAN_DROPS studs, and toward its
-- spot pushed GRIP_FAN_OUTWARD studs further from the body. The claw takes
-- the floor hit nearest its spot (a wall hit only if there's no floor),
-- within MAX_REACH of its shoulder.
SpiderArmsConfig.GRIP_FAN_DROPS = { 0, 2.5, 5, 8 }
SpiderArmsConfig.GRIP_FAN_OUTWARD = 2.5
-- Before fanning out, a claw whose spot is past an edge looks for floor near
-- the body's feet back along the way the body came (each of these many studs
-- back from its spot), so walking off a cliff it keeps a hold on the edge
-- behind and carries the body out over the drop until the edge is out of reach.
-- Standing still it looks toward what it already grips instead (or, holding
-- nothing, toward its own end of the body), so a body held still over a gap
-- keeps its hold.
SpiderArmsConfig.GRIP_BACKTRACK = { 3, 6, 9, 12, 15, 18, 21 }
-- Each claw keeps to its own side of the body (the side of its slot): its
-- spot stays at least GRIP_SIDE_MIN studs out from the body's middle on that
-- side (a sideways stride can't push it across), and it never grips anything
-- past the middle. Over a gap it also looks further out on its own side,
-- each of GRIP_SIDE_REACH studs past its spot, so the left arm finds the left
-- cliff and the right arm the right one.
SpiderArmsConfig.GRIP_SIDE_MIN = 1.5
SpiderArmsConfig.GRIP_SIDE_REACH = { 2, 4, 6, 8, 10 }
-- A body the arms aren't holding up that's falling faster than this (studs/s)
-- skips the backtrack and fan searches: nothing will hold it mid-fall, and
-- they're the costly part (up to about twenty rays a claw).
SpiderArmsConfig.FALLING_SKIP_SPEED = 25

-- Steepest ground a claw plants on: the surface normal's minimum Y (0.5 = 60 degrees).
SpiderArmsConfig.MIN_GROUND_NORMAL_Y = 0.5

-- Furthest a planted claw may be from its socket (studs) before it's
-- forced to step, whatever its group's turn.
SpiderArmsConfig.MAX_REACH = 16

-- A planted claw steps once it is this many studs from its resting spot
-- beside the body. Scaled up with speed (STEP_DISTANCE_PER_SPEED studs per
-- stud/s of walking speed) so fast players take long strides, not a blur of
-- tiny ones, up to STEP_DISTANCE_MAX (keep it under MAX_REACH).
SpiderArmsConfig.STEP_DISTANCE = 3
SpiderArmsConfig.STEP_DISTANCE_PER_SPEED = 0.12
SpiderArmsConfig.STEP_DISTANCE_MAX = 10

-- How long a step's swing takes (seconds): STEP_TIME at REFERENCE_SPEED
-- (studs/s), shorter in proportion as the player gets faster, never outside
-- STEP_TIME_RANGE.
-- Players start at WalkSpeed 50 (WalkSpeedConfig) and reach 500; past a few
-- hundred the arms are a blur by design (the reference game has a Slow Mode).
SpiderArmsConfig.STEP_TIME = 0.14
SpiderArmsConfig.REFERENCE_SPEED = 50
SpiderArmsConfig.STEP_TIME_RANGE = NumberRange.new(0.06, 0.3)

-- Where a stepping claw lands, ahead of its resting spot: where that spot
-- will be when the step ends, plus STEP_LEAD more seconds of the player's
-- movement, plus STEP_OVERSHOOT of a stride, so it lands in front and the
-- body walks past it. Never more than MAX_LEAD studs ahead.
SpiderArmsConfig.STEP_LEAD = 0.05
SpiderArmsConfig.STEP_OVERSHOOT = 0.4
SpiderArmsConfig.MAX_LEAD = 9

-- Height of a step's arc: this fraction of the step's length, at least
-- LIFT_RANGE.Min and at most LIFT_RANGE.Max studs. The reference's swinging
-- arm arcs high over the shoulder.
SpiderArmsConfig.LIFT_PER_STUD = 0.45
SpiderArmsConfig.LIFT_RANGE = NumberRange.new(1.2, 5)

-- A planted claw never lets go to land within this many studs of where it
-- already is: re-gripping the same spot would only look like twitching.
SpiderArmsConfig.STEP_MIN_MOVE = 1

-- Most claws in the air at once, as a fraction of the arm count (rounded up).
SpiderArmsConfig.MAX_STEPPING_FRACTION = 0.5

------------------------------------------------------------------------
-- Dangling (jumping, falling, nothing in reach)
------------------------------------------------------------------------

-- A free claw moves with this fraction of the body's own movement each frame
-- (1 = rigidly attached), then closes the gap to its dangle point at the
-- exponential rate DANGLE_FOLLOW (per second; the gap shrinks by
-- e^(-rate * seconds); higher = stiffer, lower = floppier trailing).
SpiderArmsConfig.DANGLE_CARRY = 0.85
SpiderArmsConfig.DANGLE_FOLLOW = 9
-- Idle sway of a dangling claw: amplitude (studs) and speed (cycles per second).
SpiderArmsConfig.DANGLE_SWAY = 0.6
SpiderArmsConfig.DANGLE_SWAY_SPEED = 0.7

------------------------------------------------------------------------
-- Plant juice (when a claw lands)
------------------------------------------------------------------------

-- Prongs snap shut with a spring that overshoots past PRONG_CLOSED_ANGLE:
-- Frequency in Hz, Damping (lower = more wobble).
SpiderArmsConfig.PLANT_SNAP = { Frequency = 5, Damping = 0.45 }

-- Dust puff where a claw lands: Shared.Assets.VFX.<PLANT_DUST> (a VFXUtils
-- burst; emitters with a Tint attribute take the ground's colour). Scale
-- multiplies its particle counts. Only for claws within PLANT_FX_DISTANCE of
-- the camera (PLANT_FX_DISTANCE_OTHERS for other players' arms), and at most
-- one dust puff and one sound per rig every PLANT_FX_COOLDOWN seconds: 8
-- arms at full speed plant over a dozen times a second.
SpiderArmsConfig.PLANT_DUST = "ArmPlantDust"
SpiderArmsConfig.PLANT_DUST_SCALE = 1
-- Sound for the local player's own claws landing (SoundService.SFX path), with
-- a random pitch from PLANT_SOUND_PITCH and its volume scaled by
-- PLANT_SOUND_VOLUME (it plays every step, so keep it soft). nil turns it off.
-- Placeholder: a keyboard thock until a claw clack is added.
SpiderArmsConfig.PLANT_SOUND = "Keyboard/Topre"
SpiderArmsConfig.PLANT_SOUND_PITCH = NumberRange.new(0.75, 0.95)
SpiderArmsConfig.PLANT_SOUND_VOLUME = 0.35
SpiderArmsConfig.PLANT_FX_DISTANCE = 80
SpiderArmsConfig.PLANT_FX_DISTANCE_OTHERS = 40
SpiderArmsConfig.PLANT_FX_COOLDOWN = 0.1

------------------------------------------------------------------------
-- Drawing distance
------------------------------------------------------------------------

-- Characters further than DRAW_DISTANCE from the camera (studs) have their
-- arms hidden and not simulated; they come back inside DRAW_DISTANCE and only
-- hide again past DRAW_DISTANCE + DRAW_DISTANCE_MARGIN, so a camera hovering
-- at the edge doesn't flicker them.
SpiderArmsConfig.DRAW_DISTANCE = 200
SpiderArmsConfig.DRAW_DISTANCE_MARGIN = 20

-- How often (in frames) a planted claw re-checks the ground under its spot:
-- every RESOLVE_INTERVAL frames for characters within LOD_DISTANCE studs of
-- the camera, every FAR_RESOLVE_INTERVAL beyond. Stepping and dangling claws
-- check every frame.
SpiderArmsConfig.RESOLVE_INTERVAL = 4
SpiderArmsConfig.FAR_RESOLVE_INTERVAL = 10
SpiderArmsConfig.LOD_DISTANCE = 100

-- Most rigs built in one frame (each is a few hundred parts), so joining a
-- full server doesn't hitch.
SpiderArmsConfig.BUILDS_PER_FRAME = 2

-- Longest frame (seconds) the arms simulate in one go; a longer hitch is
-- treated as this long, so steps never jump. Keep it above a slow phone's
-- frame time (15 fps = 0.067 s), or the arms fall behind the body there.
SpiderArmsConfig.MAX_FRAME_TIME = 0.1

return SpiderArmsConfig
