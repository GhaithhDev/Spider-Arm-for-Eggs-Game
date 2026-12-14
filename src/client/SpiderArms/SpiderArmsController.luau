--!strict
--[[
	SpiderArmsController

	Every player's spider arms, drawn on this client. Each player has as many
	arms as their SpiderArmCount attribute (set by the server), in the skin
	their SpiderArmSkin attribute names. The arms are pure presentation: each
	client simulates everyone's arms itself from their character's movement,
	so nothing about them crosses the network.

	Each frame, for each character within DRAW_DISTANCE:
	  1. the first mode in MODES that applies (training, else climbing, else
	     walking, else dangling) says where each claw wants to be (raycasting only for
	     claws that are stepping, dangling or due a re-check, see
	     RESOLVE_INTERVAL), and how fast the body crosses its surface,
	  2. SpiderArmGait decides which claws step and moves them,
	  3. SpiderArmRig draws the result.
	A new movement (training, carrying) is one more mode at the front of MODES.

	The arms carry the body while they hold it up (SpiderArmSupport): after
	the Animator each frame (PreSimulation) SpiderArmBodyPose hangs every
	such character's limbs and SpiderArmLift raises the local player onto
	their arms (or sets them down onto their legs), and after the camera
	SpiderArmFacing turns the local player toward where the camera looks.

	Rigs are built a couple per frame (BUILDS_PER_FRAME) and kept across
	respawns: a new character with the same arm count and skin gets the old
	rig rebound to it.

	Reads Shared.Assets.SpiderArms.<Skin> (see SpiderArmsConfig) and its
	Outline Highlight. Draws into a client-only Workspace.SpiderArms model,
	outlined by that one Highlight.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmBodyPose = require(script.Parent.SpiderArmBodyPose)
local SpiderArmClimbMode = require(script.Parent.Modes.SpiderArmClimbMode)
local SpiderArmDangleMode = require(script.Parent.Modes.SpiderArmDangleMode)
local SpiderArmFacing = require(script.Parent.SpiderArmFacing)
local SpiderArmGait = require(script.Parent.SpiderArmGait)
local SpiderArmLift = require(script.Parent.SpiderArmLift)
local SpiderArmPlantFeedback = require(script.Parent.SpiderArmPlantFeedback)
local SpiderArmRig = require(script.Parent.SpiderArmRig)
local SpiderArmSupport = require(script.Parent.SpiderArmSupport)
local SpiderArmSurface = require(script.Parent.SpiderArmSurface)
local SpiderArmTrainMode = require(script.Parent.Modes.SpiderArmTrainMode)
local SpiderArmWalkMode = require(script.Parent.Modes.SpiderArmWalkMode)
local Types = require(script.Parent.SpiderArmTypes)

-- Tried in order each frame; the first that applies drives the rig.
local MODES: { Types.Mode } = { SpiderArmTrainMode, SpiderArmClimbMode, SpiderArmWalkMode, SpiderArmDangleMode }
local MODE_BY_NAME: { [string]: Types.Mode } = {}
for _, mode in MODES do
	MODE_BY_NAME[mode.Name] = mode
end

local SpiderArmsController = {}

local container: Model
local rigs: { [Player]: Types.Rig } = {}
-- Players whose rig needs (re)binding: a new character, arm count or skin.
-- Handled from the frame loop once their character's parts have streamed
-- in, so nothing here ever yields.
local pending: { [Player]: true } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local warnedTemplates = false
local frameNumber = 0

-- One context, refilled for each rig every frame.
local context: Types.Context = {
	Time = 0,
	DeltaTime = 0,
	Moved = Vector3.zero,
	Frame = CFrame.identity,
	Velocity = Vector3.zero,
	FlatVelocity = Vector3.zero,
	Speed = 0,
	StepTime = SpiderArmsConfig.STEP_TIME,
	StepDistance = SpiderArmsConfig.STEP_DISTANCE,
}

local function RefreshIgnored()
	local ignored: { Instance } = { container }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	SpiderArmSurface.SetIgnored(ignored)
end

local function DestroyRig(player: Player)
	local rig = rigs[player]
	if rig then
		rigs[player] = nil
		SpiderArmRig.Destroy(rig)
	end
end

local function ArmCount(player: Player): number
	local count = player:GetAttribute(SpiderArmsConfig.COUNT_ATTRIBUTE)
	return if typeof(count) == "number" then count else 0
end

-- Hides `player`'s rig (if any) and queues it to be rebound or rebuilt.
local function MarkPending(player: Player)
	local rig = rigs[player]
	if rig then
		SpiderArmRig.SetVisible(rig, false, container)
	end
	pending[player] = true
end

-- Brings `player`'s rig up to date with their character, arm count and skin.
-- Returns "done", "retry" (parts not streamed in, or no templates yet) or
-- "built" (a full build, which counts against BUILDS_PER_FRAME).
local function Bind(player: Player): "done" | "retry" | "built"
	local count = ArmCount(player)
	if count <= 0 then
		DestroyRig(player)
		return "done" -- nothing to draw until the server gives them arms
	end
	local character = player.Character
	if not character then
		return "retry" -- between lives: the hidden rig waits for the next character
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and torso and torso:IsA("BasePart") and humanoid) then
		return "retry"
	end
	local skin = player:GetAttribute(SpiderArmsConfig.SKIN_ATTRIBUTE)
	local templates, reason = SpiderArmRig.Templates(if typeof(skin) == "string" then skin else nil)
	if not templates then
		if not warnedTemplates then
			warnedTemplates = true
			warn(`SpiderArmsController: can't build arms: {reason}`)
		end
		return "retry"
	end

	RefreshIgnored()
	local rig = rigs[player]
	if rig and rig.Count == count and rig.Skin == templates.Name then
		SpiderArmRig.Rebind(rig, character, root, torso, humanoid)
		SpiderArmGait.Reset(rig)
		return "done"
	end
	DestroyRig(player)
	rigs[player] = SpiderArmRig.new(player, character, root, torso, humanoid, count, templates)
	return "built"
end

local function OnPlayerAdded(player: Player)
	local connections = {
		player.CharacterAdded:Connect(function()
			MarkPending(player)
		end),
		player.CharacterRemoving:Connect(function()
			-- Keep the rig for the next character; just stop drawing it.
			MarkPending(player)
			task.defer(RefreshIgnored)
		end),
		player:GetAttributeChangedSignal(SpiderArmsConfig.COUNT_ATTRIBUTE):Connect(function()
			MarkPending(player)
		end),
		player:GetAttributeChangedSignal(SpiderArmsConfig.SKIN_ATTRIBUTE):Connect(function()
			MarkPending(player)
		end),
	}
	playerConnections[player] = connections
	MarkPending(player)
end

local function OnPlayerRemoving(player: Player)
	DestroyRig(player)
	pending[player] = nil
	for _, connection in playerConnections[player] or {} do
		connection:Disconnect()
	end
	playerConnections[player] = nil
	task.defer(RefreshIgnored)
end

-- Upright (yaw-only) frame at the root, so slot offsets stay level on slopes.
local function UprightFrame(root: BasePart): CFrame
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 1e-3 then
		look = root.CFrame.UpVector * Vector3.new(-1, 0, -1)
	end
	if look.Magnitude < 1e-3 then
		look = -Vector3.zAxis
	end
	return CFrame.lookAlong(root.Position, look)
end

local function FillContext(rig: Types.Rig, now: number, dt: number, moved: Vector3)
	local root = rig.Root
	local velocity = root.AssemblyLinearVelocity
	local flat = velocity * Vector3.new(1, 0, 1)
	local speed = flat.Magnitude
	context.Time = now
	context.DeltaTime = dt
	context.Moved = moved
	context.Frame = UprightFrame(root)
	context.Velocity = velocity
	context.FlatVelocity = flat
	context.Speed = speed
end

-- Stride timing for a body moving `speed` studs/s across its surface: faster
-- means shorter, longer steps.
local function SetStepTiming(speed: number)
	local range = SpiderArmsConfig.STEP_TIME_RANGE
	context.StepTime = math.clamp(SpiderArmsConfig.STEP_TIME * SpiderArmsConfig.REFERENCE_SPEED / math.max(speed, SpiderArmsConfig.REFERENCE_SPEED), range.Min, range.Max)
	context.StepDistance = math.min(SpiderArmsConfig.STEP_DISTANCE + speed * SpiderArmsConfig.STEP_DISTANCE_PER_SPEED, SpiderArmsConfig.STEP_DISTANCE_MAX)
end

local function PickMode(rig: Types.Rig): Types.Mode
	for _, mode in MODES do
		if mode.Applies(rig, context) then
			return mode
		end
	end
	return SpiderArmDangleMode
end

-- Shows or hides `rig` by its distance from the camera, with a margin so a
-- camera at the edge doesn't flicker it. Returns whether it's drawn.
local function UpdateVisibility(rig: Types.Rig, distance: number): boolean
	local limit = SpiderArmsConfig.DRAW_DISTANCE
	if rig.Visible then
		limit += SpiderArmsConfig.DRAW_DISTANCE_MARGIN
	end
	-- The local player's own arms always run: they carry its body (support,
	-- lift, bridging) however far the camera is zoomed out.
	local visible = rig.IsLocal or distance <= limit
	if visible ~= rig.Visible then
		SpiderArmRig.SetVisible(rig, visible, container)
		if visible then
			SpiderArmGait.Reset(rig)
		end
	end
	return visible
end

local function UpdateRig(rig: Types.Rig, cameraPosition: Vector3, now: number, dt: number)
	local root = rig.Root
	local distance = (root.Position - cameraPosition).Magnitude
	if not UpdateVisibility(rig, distance) then
		return
	end

	-- Moving further than its own velocity explains means a teleport.
	local moved = root.Position - rig.LastRootPosition
	if moved.Magnitude > root.AssemblyLinearVelocity.Magnitude * dt + SpiderArmsConfig.TELEPORT_DISTANCE then
		SpiderArmGait.Reset(rig)
		moved = Vector3.zero
	end
	rig.LastRootPosition = root.Position

	FillContext(rig, now, dt, moved)
	local mode = PickMode(rig)
	if mode.Name ~= rig.ModeName then
		local previous = MODE_BY_NAME[rig.ModeName]
		if previous and previous.ResetOnExit then
			SpiderArmGait.Reset(rig)
		end
		rig.ModeName = mode.Name
	end
	SetStepTiming(if mode.SurfaceSpeed then mode.SurfaceSpeed(rig, context) else context.Speed)
	local interval = if distance <= SpiderArmsConfig.LOD_DISTANCE
		then SpiderArmsConfig.RESOLVE_INTERVAL
		else SpiderArmsConfig.FAR_RESOLVE_INTERVAL
	local near = distance <= SpiderArmsConfig.LOD_DISTANCE
	for index, arm in rig.Arms do
		-- Planted claws re-check their ground on staggered frames; moving ones
		-- every frame, except on far-off characters, where every claw waits its turn.
		local due = (frameNumber + index) % interval == 0 or arm.NeedsResolve
		local resolve = due or (near and (arm.Stepping or not arm.Planted))
		arm.NeedsResolve = false
		arm.Desire.Direct = false
		mode.Desire(rig, arm, context, resolve)
	end
	SpiderArmGait.Update(rig, context, SpiderArmPlantFeedback.Play)
	SpiderArmSupport.Update(rig, now)
	SpiderArmRig.Render(rig)
end

local function BindPending()
	local builds = 0
	for player in pending do
		if player.Parent ~= Players then
			pending[player] = nil
			continue
		end
		if builds >= SpiderArmsConfig.BUILDS_PER_FRAME then
			break
		end
		local result = Bind(player)
		if result ~= "retry" then
			pending[player] = nil
		end
		if result == "built" then
			builds += 1
		end
	end
end

local function OnFrame(frameTime: number)
	frameNumber += 1
	-- A hitch is simulated as one short frame, so springs and steps never jump.
	local dt = math.min(frameTime, SpiderArmsConfig.MAX_FRAME_TIME)
	BindPending()

	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cameraPosition = camera.CFrame.Position
	local now = os.clock()
	for player, rig in rigs do
		if pending[player] then
			continue
		end
		-- Streamed out (the whole model can leave Workspace) or swapped without a CharacterAdded yet.
		if player.Character ~= rig.Character or not rig.Root:IsDescendantOf(Workspace) or not rig.Torso:IsDescendantOf(Workspace) then
			MarkPending(player)
			continue
		end
		UpdateRig(rig, cameraPosition, now, dt)
	end
end

-- Hangs every drawn character's body from its arms, after the Animator.
local function OnPreSimulation(frameTime: number)
	local dt = math.min(frameTime, SpiderArmsConfig.MAX_FRAME_TIME)
	for player, rig in rigs do
		if rig.Visible and not pending[player] then
			SpiderArmBodyPose.Update(rig, dt)
		end
	end
	local localPlayer = Players.LocalPlayer
	local localRig = rigs[localPlayer]
	SpiderArmLift.Update(if localRig and not pending[localPlayer] then localRig else nil, dt)
end

-- Whether `player`'s arms are holding their body up (as this client
-- simulates them). With `now`, only if they grip enough this very frame,
-- not just within SUPPORT_GRACE of losing it.
function SpiderArmsController.IsSupported(player: Player, now: boolean?): boolean
	local rig = rigs[player]
	return rig ~= nil and not pending[player] and rig.Visible and rig.Supported
		and (not now or rig.UnsupportedSince == nil)
end

-- Turns the local player toward the camera, after the camera has moved.
local function OnAfterCamera(frameTime: number)
	local localPlayer = Players.LocalPlayer
	local rig = rigs[localPlayer]
	SpiderArmFacing.Update(if rig and not pending[localPlayer] then rig else nil, math.min(frameTime, SpiderArmsConfig.MAX_FRAME_TIME))
end

-- One Highlight outlines every arm and hub (a Highlight per rig would run
-- into the engine's cap on visible Highlights).
local function AddOutline()
	local assets = ReplicatedStorage.Shared:FindFirstChild("Assets")
	local root = assets and assets:FindFirstChild("SpiderArms")
	local outline = root and root:FindFirstChild(SpiderArmsConfig.OUTLINE)
	if outline and outline:IsA("Highlight") then
		outline:Clone().Parent = container
	else
		warn(`SpiderArmsController: no Highlight Shared.Assets.SpiderArms.{SpiderArmsConfig.OUTLINE}`)
	end
end

function SpiderArmsController.Start()
	-- A Model, not a Folder, so the Highlight inside it applies to every rig.
	container = Instance.new("Model")
	container.Name = "SpiderArms"
	AddOutline()
	container.Parent = Workspace

	Players.PlayerAdded:Connect(OnPlayerAdded)
	Players.PlayerRemoving:Connect(OnPlayerRemoving)
	for _, player in Players:GetPlayers() do
		OnPlayerAdded(player)
	end
	RunService.PreSimulation:Connect(OnPreSimulation)
	-- After the camera: turn the body first, then draw the arms on the turned torso.
	RunService:BindToRenderStep("SpiderArmFacing", Enum.RenderPriority.Camera.Value + 1, OnAfterCamera)
	RunService:BindToRenderStep("SpiderArms", Enum.RenderPriority.Camera.Value + 2, OnFrame)
end

return SpiderArmsController
