--!strict
--[[
	SpiderArmTypes

	The shapes shared by the spider-arm modules: a rig (one character's arms),
	each arm's moving state, the per-frame context the movement modes read,
	and the mode interface itself, so a new mode (climbing, training, carrying
	an egg) is one more module that fills in a Desire.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

-- A cloned template (a BasePart or a Model) that moves as one: Parts[k] sits
-- at the piece's CFrame * Offsets[k].
export type Piece = {
	Root: BasePart,
	Parts: { BasePart },
	Offsets: { CFrame },
	-- Every Attachment in the template, by name, in the root part's frame,
	-- and its inverse (both read once at build time).
	Attachments: { [string]: CFrame },
	Inverses: { [string]: CFrame },
	Trail: Trail?,
}

-- Where a mode wants an arm's claw this frame.
export type Desire = {
	-- The claw's resting spot beside the body. The gait measures "fallen
	-- behind" from here, so a planted claw trails behind the body before
	-- swinging ahead again. Cheap: updated every frame without raycasts.
	Rest: Vector3,
	-- Rest relative to the slot's own spot beside the body, kept between
	-- re-checks so a grip found away from that spot (a cliff out to the side,
	-- the edge behind, a wall's foot) stays the resting spot as the body moves,
	-- instead of snapping back to the slot's spot and triggering a step.
	RestOffset: Vector3,
	-- Where the claw lands if it steps now (ahead of Rest when moving). Found
	-- by raycasts, so only refreshed on frames the mode is asked to resolve.
	Position: Vector3,
	-- The surface's normal (or the way the claw should face away from, when free).
	Normal: Vector3,
	-- True when there's nothing to grip: the claw hangs free instead of planting.
	Free: boolean,
	-- What the claw would grip, for the landing dust's colour.
	Instance: Instance?,
	Material: Enum.Material?,
	-- The mode places the claw itself this frame (a training punch): the gait
	-- puts the tip exactly at Position, facing Normal, with no stepping. Reset
	-- every frame, so only a mode that sets it gets it.
	Direct: boolean,
	-- With Direct: prongs shut (gripping) or open, and the swing trail on.
	Grip: boolean,
	Trail: boolean,
}

export type Arm = {
	Slot: SpiderArmsConfig.Slot,
	Socket: Piece,
	Segments: { Piece },
	Claw: Piece,
	Prongs: { Piece },
	Desire: Desire,

	-- Where the claw's tip is and which way the surface under it faces.
	Tip: Vector3,
	Normal: Vector3,
	-- Planted: holding still in world space on a surface.
	Planted: boolean,
	-- Stepping: swinging from From to To over StepTime seconds.
	Stepping: boolean,
	StepT: number,
	StepTime: number,
	From: Vector3,
	To: Vector3,
	FromNormal: Vector3,
	ToNormal: Vector3,
	Lift: number,
	LiftDirection: Vector3,
	-- Prong hinge angle (degrees) and its spring's velocity.
	ProngAngle: number,
	ProngVelocity: number,
	-- Where the arm leaves its socket this frame (set by the rig's render).
	ShoulderPosition: Vector3,
	-- How many of Segments are drawn at the arm's current length.
	ShownSegments: number,
	-- Set by the gait when a planted claw is due a step but its landing spot
	-- is stale: the next frame re-checks it rather than waiting its turn.
	NeedsResolve: boolean,
}

export type Rig = {
	Player: Player,
	Character: Model,
	Root: BasePart,
	Torso: BasePart,
	Humanoid: Humanoid,
	-- What the rig was built for; a new character with the same count and
	-- skin reuses the rig instead of cloning it again.
	Count: number,
	Skin: string,
	Folder: Folder,
	Hub: Piece,
	Arms: { Arm },
	-- This frame's parts and CFrames for BulkMoveTo (refilled every frame,
	-- only what's drawn).
	Parts: { BasePart },
	CFrames: { CFrame },
	Visible: boolean,
	IsLocal: boolean,
	-- The root part's position last frame, to spot teleports.
	LastRootPosition: Vector3,
	-- os.clock() of the last landing dust/sound, to throttle them.
	LastPlantFeedback: number,
	-- Whether the arms hold the body up (SpiderArmSupport), and since when
	-- they've had too little grip (os.clock(); nil while they have enough).
	Supported: boolean,
	UnsupportedSince: number?,
	-- The mode that drove the rig last frame (its Name).
	ModeName: string,
}

-- What the modes and the gait read each frame for one rig.
export type Context = {
	Time: number,
	DeltaTime: number,
	-- How far the root part moved since last frame (studs).
	Moved: Vector3,
	-- The root part's CFrame turned upright (yaw only), so slots don't tilt with the body.
	Frame: CFrame,
	Velocity: Vector3,
	-- Velocity along the ground, and its size (studs/s).
	FlatVelocity: Vector3,
	Speed: number,
	StepTime: number,
	StepDistance: number,
}

export type Mode = {
	Name: string,
	-- Whether this mode drives the rig this frame (modes are tried in order).
	Applies: (rig: Rig, context: Context) -> boolean,
	-- Fills arm.Desire. When `resolve` is false the mode only updates the
	-- cheap fields (Rest) and keeps the rest of last frame's Desire, so
	-- planted claws don't raycast every frame.
	Desire: (rig: Rig, arm: Arm, context: Context, resolve: boolean) -> (),
	-- How fast the body moves across the surface this mode walks on (studs/s),
	-- when that isn't its speed along the ground (climbing a wall). The
	-- stride length and step time follow it.
	SurfaceSpeed: ((rig: Rig, context: Context) -> number)?,
	-- Set by a mode that places the claws itself (Desire.Direct): when the rig
	-- leaves it, the gait forgets every plant so the claws find the ground again.
	ResetOnExit: boolean?,
}

return {}
