--!strict
--[[
	SpiderArmBodyPose

	The body the arms carry: instead of walking on its legs, a character
	with spider arms hangs from them. Its legs dangle, slightly apart with the
	knees bent, and trail behind whichever way it's moving; its arms hang a
	little out from its sides and trail the same way; the whole body tilts
	into the movement and drifts in a slow idle sway. The movement is smoothed
	(BodyPose.Follow), so the legs keep swinging for a moment after a stop.
	Footsteps go quiet while it hangs.

	Runs after the Animator each frame (PreSimulation) and overwrites the
	R15 joints' Transform (Motor6D, or AnimationConstraint on avatars with
	the newer joints; both carry the same Transform), for every character
	with arms on this client, so the walk/run/idle animations never show. The
	upper body gives way to anything stronger: while an animation above
	Movement priority plays (carrying eggs, a bat swing) the waist, arms and
	hands are left to it, and a held Tool keeps the right arm. The legs and
	the body's tilt always hang. The head is never touched.

	Only while the arms actually hold the body up (SpiderArmSupport): with
	nothing to stand on it drops onto its legs and its own walk animation
	shows. Also paused while another system owns the body
	(SpiderArmsConfig.PAUSE_ATTRIBUTE: a mount, the training station), while sitting,
	ragdolled (PlatformStand) or dead; the Animator takes the joints back on
	its own the next frame. R6 characters keep their animations.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local Types = require(script.Parent.SpiderArmTypes)

local POSED_JOINTS = {
	"Root", "Waist",
	"LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle",
	"LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist",
}
-- Default character sound (RbxCharacterSounds) muted while the body hangs.
local FOOTSTEP_SOUND = "Running"

-- A posable joint: a Motor6D or an AnimationConstraint.
type Joint = Motor6D | AnimationConstraint

type State = {
	Character: Model,
	Joints: { [string]: Joint },
	-- The body's movement in its own frame, smoothed.
	Velocity: Vector3,
	-- Per-character offset into the sway noise, so bodies don't sway in step.
	Seed: number,
	-- Animations that have started playing (the strong ones own the upper body).
	Tracks: { [AnimationTrack]: true },
	Played: RBXScriptConnection?,
	-- The footstep sound and its volume before it was muted.
	Footsteps: Sound?,
	FootstepVolume: number,
}

local SpiderArmBodyPose = {}

local states: { [Types.Rig]: State } = setmetatable({}, { __mode = "k" }) :: any

local function FindJoints(character: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, descendant in character:GetDescendants() do
		if (descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint")) and table.find(POSED_JOINTS, descendant.Name) then
			joints[descendant.Name] = descendant :: Joint
		end
	end
	return joints
end

-- Above Movement priority (Core is the lowest, despite its number).
local function IsStrong(track: AnimationTrack): boolean
	local priority = track.Priority
	return priority ~= Enum.AnimationPriority.Core and priority.Value > Enum.AnimationPriority.Movement.Value
end

-- Whether the arms carry this body right now: they hold it up, and nothing
-- else owns it.
function SpiderArmBodyPose.IsActive(rig: Types.Rig): boolean
	local humanoid = rig.Humanoid
	return rig.Supported
		and humanoid.RigType == Enum.HumanoidRigType.R15
		and humanoid.Health > 0
		and not humanoid.Sit
		and not humanoid.PlatformStand
		and rig.Character:GetAttribute(SpiderArmsConfig.PAUSE_ATTRIBUTE) ~= true
end

local function Unmute(state: State)
	if state.Footsteps then
		state.Footsteps.Volume = state.FootstepVolume
		state.Footsteps = nil
	end
end

local function Forget(state: State)
	if state.Played then
		state.Played:Disconnect()
	end
	Unmute(state)
end

-- Follows the character's Animator, so the upper body can yield to strong
-- animations without listing every playing track each frame.
local function WatchAnimator(state: State, humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local function Track(track: AnimationTrack)
		state.Tracks[track] = true
		track.Stopped:Once(function()
			state.Tracks[track] = nil
		end)
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		Track(track)
	end
	state.Played = animator.AnimationPlayed:Connect(Track)
end

local function StateOf(rig: Types.Rig): State
	local state = states[rig]
	if state and state.Character == rig.Character then
		-- The character's joints can be rebuilt (appearance loading); find them again.
		local root = state.Joints.Root
		if root and not root.Parent then
			state.Joints = FindJoints(rig.Character)
		end
		return state
	end
	if state then
		Forget(state)
	end
	local fresh: State = {
		Character = rig.Character,
		Joints = FindJoints(rig.Character),
		Velocity = Vector3.zero,
		Seed = math.random() * 100,
		Tracks = {},
		Played = nil,
		Footsteps = nil,
		FootstepVolume = 0,
	}
	WatchAnimator(fresh, rig.Humanoid)
	states[rig] = fresh
	return fresh
end

-- Whether a strong animation is playing (it owns the upper body). Checked
-- per frame because a track's priority can change after it starts.
local function UpperBodyTaken(state: State): boolean
	for track in state.Tracks do
		if track.IsPlaying and IsStrong(track) then
			return true
		end
	end
	return false
end

local function MuteFootsteps(state: State, rig: Types.Rig)
	if state.Footsteps then
		return
	end
	local sound = rig.Root:FindFirstChild(FOOTSTEP_SOUND)
	if sound and sound:IsA("Sound") then
		state.Footsteps = sound
		state.FootstepVolume = sound.Volume
		sound.Volume = 0
	end
end

-- This frame's sway clock and the posed body's seed, read by Sway.
local swayTime, swaySeed = 0, 0

-- One limb's idle drift (degrees) on its own noise channel.
local function Sway(channel: number): number
	return math.noise(swayTime, swaySeed, channel) * SpiderArmsConfig.BodyPose.Sway
end

local function Pose(joints: { [string]: Joint }, name: string, pitch: number, roll: number)
	local joint = joints[name]
	if joint then
		joint.Transform = CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
	end
end

-- Poses `rig`'s body for this frame. Call after the Animator has run.
function SpiderArmBodyPose.Update(rig: Types.Rig, dt: number)
	local state = StateOf(rig)
	if not SpiderArmBodyPose.IsActive(rig) then
		Unmute(state)
		return
	end
	MuteFootsteps(state, rig)
	local pose = SpiderArmsConfig.BodyPose
	local root = rig.Root
	local moving = root.CFrame:VectorToObjectSpace(root.AssemblyLinearVelocity)
	state.Velocity = state.Velocity:Lerp(moving, 1 - math.exp(-pose.Follow * dt))

	-- How hard the body is moving forward / to its right, -1..1.
	local forward = math.clamp(-state.Velocity.Z / pose.FULL_SWING_SPEED, -1, 1)
	local right = math.clamp(state.Velocity.X / pose.FULL_SWING_SPEED, -1, 1)
	local effort = math.min(math.sqrt(forward * forward + right * right), 1)
	swayTime = os.clock() * pose.SwaySpeed
	swaySeed = state.Seed

	-- Angles.X > 0 swings a limb forward; Angles.Z > 0 swings it to the right
	-- (and tips the body's top to the left), so trailing is the negative.
	local joints = state.Joints
	Pose(joints, "Root", -pose.LeanForward * forward, -pose.LeanSide * right)

	local hipPitch = -pose.HipSwingForward * forward
	local hipRoll = -pose.HipSwingSide * right
	Pose(joints, "LeftHip", hipPitch + Sway(1), hipRoll - pose.HipSpread + Sway(2))
	Pose(joints, "RightHip", hipPitch + Sway(3), hipRoll + pose.HipSpread + Sway(4))
	local knee = -(pose.Knee + pose.KneeSwing * effort)
	Pose(joints, "LeftKnee", knee + Sway(5), 0)
	Pose(joints, "RightKnee", knee + Sway(6), 0)
	Pose(joints, "LeftAnkle", 0, 0)
	Pose(joints, "RightAnkle", 0, 0)

	if UpperBodyTaken(state) then
		return
	end
	Pose(joints, "Waist", 0, 0)
	local shoulderPitch = -pose.ShoulderSwingForward * forward
	local shoulderRoll = -pose.ShoulderSwingSide * right
	Pose(joints, "LeftShoulder", shoulderPitch + Sway(7), shoulderRoll - pose.ShoulderSpread + Sway(8))
	Pose(joints, "LeftElbow", pose.Elbow + Sway(11), 0)
	Pose(joints, "LeftWrist", 0, 0)
	if rig.Character:FindFirstChildOfClass("Tool") then
		return -- the tool's hold pose keeps the right arm
	end
	Pose(joints, "RightShoulder", shoulderPitch + Sway(9), shoulderRoll + pose.ShoulderSpread + Sway(10))
	Pose(joints, "RightElbow", pose.Elbow + Sway(12), 0)
	Pose(joints, "RightWrist", 0, 0)
end

return SpiderArmBodyPose
