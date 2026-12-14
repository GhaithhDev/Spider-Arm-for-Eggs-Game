--!strict
--[[
	SpiderArmFacing

	The local player's carried body faces where the camera looks, not where
	it walks, like the reference: strafing or backing up, the arms walk it
	sideways or backward while it keeps looking ahead, turning smoothly
	(FACE_CAMERA_RATE) when the camera swings round. Other players' facing
	replicates from their own clients.

	Turns Humanoid.AutoRotate off and sets the root's yaw after the camera
	updates each frame, while SpiderArmBodyPose owns the body and the camera
	is the player's own game camera (not a freecam, spectate or cutscene).
	Otherwise (a mount, the training station, sitting, a ragdoll, no arms) it hands
	AutoRotate back and the Humanoid turns the body as usual. While a local
	system steers the rotation itself (ROTATION_OWNER_ATTRIBUTE on the
	character, set by admin fly) it neither steers nor touches AutoRotate.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmBodyPose = require(script.Parent.SpiderArmBodyPose)
local Types = require(script.Parent.SpiderArmTypes)

local SpiderArmFacing = {}

-- The Humanoid this module turned AutoRotate off on, to hand it back.
local steered: Humanoid? = nil

-- Stops steering; gives AutoRotate back unless another system owns rotation.
local function Release(giveBack: boolean)
	if steered and giveBack then
		steered.AutoRotate = true
	end
	steered = nil
end

-- The flat direction to face this frame, turning from `current` toward where
-- the camera looks (also used by the climb's bridge, which holds the body
-- itself). Nil when there's no camera or no clear direction.
function SpiderArmFacing.TowardCamera(current: Vector3, dt: number): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local target = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local flat = current * Vector3.new(1, 0, 1)
	if target.Magnitude < 1e-3 or flat.Magnitude < 1e-3 then
		return nil
	end
	local alpha = 1 - math.exp(-SpiderArmsConfig.FACE_CAMERA_RATE * dt)
	local facing = flat.Unit:Lerp(target.Unit, alpha)
	if facing.Magnitude < 1e-3 then
		return target.Unit -- a half turn: snap rather than pass through zero
	end
	return facing.Unit
end

-- Whether `camera` is the player's own game camera following `humanoid`.
local function FollowsBody(camera: Camera, humanoid: Humanoid): boolean
	return camera.CameraType == Enum.CameraType.Custom and camera.CameraSubject == humanoid
end

-- Turns the local player's body toward the camera for this frame. `rig` is
-- the local player's rig, or nil when they have no arms.
function SpiderArmFacing.Update(rig: Types.Rig?, dt: number)
	if rig and rig.Character:GetAttribute(SpiderArmsConfig.ROTATION_OWNER_ATTRIBUTE) == true then
		Release(false)
		return
	end
	local camera = Workspace.CurrentCamera
	if not rig or not camera or not rig.Visible or not SpiderArmBodyPose.IsActive(rig) then
		Release(true)
		return
	end
	local humanoid = rig.Humanoid
	if steered ~= humanoid then
		Release(true)
		steered = humanoid
	end
	if not FollowsBody(camera, humanoid) then
		return -- a freecam or cutscene: hold the current facing
	end
	-- Re-asserted every frame: anything else that flips it back on would make
	-- the Humanoid fight this turn.
	if humanoid.AutoRotate then
		humanoid.AutoRotate = false
	end

	local root = rig.Root
	local facing = SpiderArmFacing.TowardCamera(root.CFrame.LookVector, dt)
	if facing then
		root.CFrame = CFrame.lookAlong(root.Position, facing)
	end
end

return SpiderArmFacing
