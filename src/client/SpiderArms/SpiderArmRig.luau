--!strict
--[[
	SpiderArmRig

	One character's spider arms, as the player sees them: a hub disc on the
	back, and per arm a socket, a row of segments bowing out to the claw, the
	claw cup and its three prongs. New builds them from the skin's templates
	(Shared.Assets.SpiderArms.<Skin>); Render places every drawn part from
	each arm's state (tip, surface normal, prong angle) in one BulkMoveTo.
	Rebind moves an existing rig onto a respawned character instead of
	cloning a few hundred parts again.

	Where the arms are is decided elsewhere (the modes and SpiderArmGait);
	this module only draws it. The torso drives the hub and sockets, so they
	follow the character's animations.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmCurve = require(script.Parent.SpiderArmCurve)
local SpiderArmPiece = require(script.Parent.SpiderArmPiece)
local Types = require(script.Parent.SpiderArmTypes)

local TEMPLATE_NAMES = { "Hub", "Socket", "Segment", "Claw", "Prong" }
local PRONG_MOUNTS = { "Prong1", "Prong2", "Prong3" }
-- Attachments the rig lines pieces up by; a template missing one is a setup error.
local REQUIRED_ATTACHMENTS = {
	Hub = { "Base" },
	Socket = { "Base", "ArmOut" },
	Claw = { "ArmIn", "Tip", "Prong1", "Prong2", "Prong3" },
	Prong = { "Hinge" },
}
-- Turns a mount on the torso's back face to look out backward (the torso's +Z).
local FACE_BACK = CFrame.Angles(0, math.pi, 0)

local SpiderArmRig = {}

-- One skin's templates, by role.
export type Templates = { Name: string, Hub: Instance, Socket: Instance, Segment: Instance, Claw: Instance, Prong: Instance }

-- Scratch list of segment CFrames, reused every frame.
local segmentCFrames: { CFrame } = {}

-- The skin's templates, or nil (with the reason) when they can't be used.
function SpiderArmRig.Templates(skin: string?): (Templates?, string?)
	local assets = ReplicatedStorage.Shared:FindFirstChild("Assets")
	local root = assets and assets:FindFirstChild("SpiderArms")
	if not root then
		return nil, "Shared.Assets.SpiderArms is missing"
	end
	local folder = (skin and root:FindFirstChild(skin)) or root:FindFirstChild(SpiderArmsConfig.DEFAULT_SKIN)
	if not folder then
		return nil, `Shared.Assets.SpiderArms has no {skin or SpiderArmsConfig.DEFAULT_SKIN} skin`
	end
	local found: { [string]: Instance } = {}
	for _, name in TEMPLATE_NAMES do
		local template = folder:FindFirstChild(name)
		if not template then
			return nil, `{folder:GetFullName()} has no {name}`
		end
		for _, attachment in REQUIRED_ATTACHMENTS[name] or {} do
			if not template:FindFirstChild(attachment, true) then
				return nil, `{folder:GetFullName()}.{name} has no {attachment} attachment`
			end
		end
		found[name] = template
	end
	return {
		Name = folder.Name,
		Hub = found.Hub,
		Socket = found.Socket,
		Segment = found.Segment,
		Claw = found.Claw,
		Prong = found.Prong,
	}
end

local function NewArm(slot: SpiderArmsConfig.Slot, templates: Templates, folder: Folder): Types.Arm
	local segments = table.create(SpiderArmsConfig.SEGMENTS)
	for _ = 1, SpiderArmsConfig.SEGMENTS do
		table.insert(segments, SpiderArmPiece.new(templates.Segment, folder))
	end
	local prongs = {}
	for _ = 1, #PRONG_MOUNTS do
		table.insert(prongs, SpiderArmPiece.new(templates.Prong, folder))
	end
	return {
		Slot = slot,
		Socket = SpiderArmPiece.new(templates.Socket, folder),
		Segments = segments,
		Claw = SpiderArmPiece.new(templates.Claw, folder),
		Prongs = prongs,
		Desire = {
			Rest = Vector3.zero,
			RestOffset = Vector3.zero,
			Position = Vector3.zero,
			Normal = Vector3.yAxis,
			Free = true,
			Direct = false,
			Grip = false,
			Trail = false,
		},
		Tip = Vector3.zero,
		Normal = Vector3.yAxis,
		Planted = false,
		Stepping = false,
		StepT = 0,
		StepTime = SpiderArmsConfig.STEP_TIME,
		From = Vector3.zero,
		To = Vector3.zero,
		FromNormal = Vector3.yAxis,
		ToNormal = Vector3.yAxis,
		Lift = 0,
		LiftDirection = Vector3.yAxis,
		ProngAngle = SpiderArmsConfig.PRONG_OPEN_ANGLE,
		ProngVelocity = 0,
		ShoulderPosition = Vector3.zero,
		ShownSegments = SpiderArmsConfig.SEGMENTS,
		NeedsResolve = false,
	}
end

-- Builds `count` arms for `character` from `templates`. The rig starts
-- hidden (unparented) until SetVisible shows it; the arms start dangling.
function SpiderArmRig.new(player: Player, character: Model, root: BasePart, torso: BasePart, humanoid: Humanoid, count: number, templates: Templates): Types.Rig
	local folder = Instance.new("Folder")
	folder.Name = player.Name
	local rig: Types.Rig = {
		Player = player,
		Character = character,
		Root = root,
		Torso = torso,
		Humanoid = humanoid,
		Count = count,
		Skin = templates.Name,
		Folder = folder,
		Hub = SpiderArmPiece.new(templates.Hub, folder),
		Arms = {},
		Parts = {},
		CFrames = {},
		Visible = false,
		IsLocal = player == Players.LocalPlayer,
		LastRootPosition = root.Position,
		LastPlantFeedback = 0,
		Supported = false,
		UnsupportedSince = nil,
		ModeName = "",
	}
	for k = 1, math.min(count, #SpiderArmsConfig.Slots) do
		local arm = NewArm(SpiderArmsConfig.Slots[k], templates, folder)
		arm.Tip = root.CFrame * arm.Slot.Dangle
		table.insert(rig.Arms, arm)
	end
	return rig
end

-- Moves the rig onto a new character (a respawn) without rebuilding it.
-- The caller resets the gait.
function SpiderArmRig.Rebind(rig: Types.Rig, character: Model, root: BasePart, torso: BasePart, humanoid: Humanoid)
	rig.Character = character
	rig.Root = root
	rig.Torso = torso
	rig.Humanoid = humanoid
	rig.Supported = false
	rig.UnsupportedSince = nil
end

function SpiderArmRig.SetVisible(rig: Types.Rig, visible: boolean, container: Instance)
	if rig.Visible == visible then
		return
	end
	rig.Visible = visible
	rig.Folder.Parent = if visible then container else nil
end

-- Where arm `arm`'s socket meets the torso this frame, looking the way the arm leaves.
local function SocketMount(torsoCFrame: CFrame, torsoSize: Vector3, arm: Types.Arm): CFrame
	local position = torsoCFrame * (arm.Slot.Socket * torsoSize)
	return CFrame.lookAlong(position, torsoCFrame:VectorToWorldSpace(arm.Slot.Direction.Unit), torsoCFrame.UpVector)
end

-- Shows the first `count` segments of `arm` and hides the rest, touching
-- only the ones whose state changed.
local function ShowSegments(arm: Types.Arm, count: number)
	local shown = arm.ShownSegments
	if count == shown then
		return
	end
	for k = math.min(count, shown) + 1, math.max(count, shown) do
		SpiderArmPiece.SetHidden(arm.Segments[k], k > count)
	end
	arm.ShownSegments = count
end

-- The claw cup's CFrame: its up along `up`, turned to face away from the
-- shoulder, and placed so its Tip attachment sits on `tip`.
local function ClawCFrame(claw: Types.Piece, tip: Vector3, up: Vector3, shoulder: Vector3): CFrame
	local across = up:Cross(tip - shoulder)
	if across.Magnitude < 1e-3 then
		across = up:Cross(Vector3.xAxis)
		if across.Magnitude < 1e-3 then
			across = up:Cross(Vector3.zAxis)
		end
	end
	local right = across.Unit
	local rotation = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
	local tipOffset = SpiderArmPiece.Attachment(claw, "Tip").Position
	return rotation + (tip - rotation:VectorToWorldSpace(tipOffset))
end

local function RenderArm(rig: Types.Rig, arm: Types.Arm, torsoCFrame: CFrame, torsoSize: Vector3)
	local parts, cframes = rig.Parts, rig.CFrames
	local socketMount = SocketMount(torsoCFrame, torsoSize, arm)
	local socketRoot = SpiderArmPiece.Mounted(arm.Socket, socketMount)
	SpiderArmPiece.Place(arm.Socket, socketRoot, parts, cframes)
	local shoulder = (socketRoot * SpiderArmPiece.Attachment(arm.Socket, "ArmOut")).Position
	arm.ShoulderPosition = shoulder

	local up = if arm.Normal.Magnitude > 1e-3 then arm.Normal.Unit else Vector3.yAxis
	local clawCFrame = ClawCFrame(arm.Claw, arm.Tip, up, shoulder)
	SpiderArmPiece.Place(arm.Claw, clawCFrame, parts, cframes)
	local entry = (clawCFrame * SpiderArmPiece.Attachment(arm.Claw, "ArmIn")).Position

	-- The bow: out of the socket (and up over the shoulder), down onto the claw.
	local span = (entry - shoulder).Magnitude
	local p1 = shoulder + socketMount.LookVector * (span * SpiderArmsConfig.SHOULDER_PULL)
		+ torsoCFrame.UpVector * SpiderArmsConfig.SHOULDER_LIFT
	local p2 = entry + up * (span * SpiderArmsConfig.ARRIVE_PULL)
	local bendAxis = (entry - shoulder):Cross(torsoCFrame.UpVector)
	if bendAxis.Magnitude < 1e-3 then
		bendAxis = torsoCFrame.RightVector
	end
	local count = SpiderArmCurve.Spread(shoulder, p1, p2, entry, SpiderArmsConfig.SEGMENT_SPACING, #arm.Segments, bendAxis.Unit, segmentCFrames)
	ShowSegments(arm, count)
	-- Only drawn segments move; hidden ones wait where they were.
	for k = 1, count do
		SpiderArmPiece.Place(arm.Segments[k], segmentCFrames[k], parts, cframes)
	end

	local hinge = CFrame.Angles(0, 0, math.rad(arm.ProngAngle))
	for k, prong in arm.Prongs do
		local mount = clawCFrame * SpiderArmPiece.Attachment(arm.Claw, PRONG_MOUNTS[k])
		SpiderArmPiece.Place(prong, mount * hinge * SpiderArmPiece.Inverse(prong, "Hinge"), parts, cframes)
	end
end

-- Places every drawn part of `rig` for this frame.
function SpiderArmRig.Render(rig: Types.Rig)
	table.clear(rig.Parts)
	table.clear(rig.CFrames)
	local torsoCFrame = rig.Torso.CFrame
	local torsoSize = rig.Torso.Size
	local hubMount = torsoCFrame * CFrame.new(0, torsoSize.Y * SpiderArmsConfig.HUB_HEIGHT, torsoSize.Z / 2) * FACE_BACK
	SpiderArmPiece.Place(rig.Hub, SpiderArmPiece.Mounted(rig.Hub, hubMount), rig.Parts, rig.CFrames)
	for _, arm in rig.Arms do
		RenderArm(rig, arm, torsoCFrame, torsoSize)
	end
	Workspace:BulkMoveTo(rig.Parts, rig.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Turns the swing trail of `arm`'s claw on or off.
function SpiderArmRig.SetTrail(arm: Types.Arm, enabled: boolean)
	local trail = arm.Claw.Trail
	if trail and trail.Enabled ~= enabled then
		trail.Enabled = enabled
	end
end

function SpiderArmRig.Destroy(rig: Types.Rig)
	rig.Folder:Destroy()
	table.clear(rig.Arms)
	table.clear(rig.Parts)
	table.clear(rig.CFrames)
end

return SpiderArmRig
