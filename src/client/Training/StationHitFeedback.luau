--!strict
--[[
	StationHitFeedback

	What a claw landing a punch on a station target looks and sounds like: the
	target is knocked back off its face and springs into place, a burst flies
	off the face, and - for the local trainee only, so a crowd of trainers
	doesn't drum in everyone's ears - a thump at a random pitch. Other players'
	hits only show within Hit.FX_DISTANCE of the camera.

	Reads Shared.Assets.VFX.<TrainingStationConfig.Hit.BURST> (a VFXUtils
	burst) and SoundService.SFX.<TrainingStationConfig.Hit.SOUND>. The target
	is the Model holding the punched Face attachment (station Targets.<name>).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Packages
local ModelUtils = require(ReplicatedStorage.Shared.Packages.ModelUtils)
local VFXUtils = require(ReplicatedStorage.Shared.Packages.VFXUtils)

--//Controllers
local SoundController = require(script.Parent.Parent.Sound.SoundController)

local Hit = TrainingStationConfig.Hit

local StationHitFeedback = {}

-- Each target's resting pivot, so knocks that overlap spring back to the same place.
local restPivots: { [Model]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local knocks: { [Model]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any
local warnedMissingBurst = false

local function BurstTemplate(): Attachment?
	local assets = ReplicatedStorage.Shared:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("VFX")
	local template = vfx and vfx:FindFirstChild(Hit.BURST)
	if template and template:IsA("Attachment") then
		return template
	end
	if not warnedMissingBurst then
		warnedMissingBurst = true
		warn(`StationHitFeedback: no Attachment Shared.Assets.VFX.{Hit.BURST}`)
	end
	return nil
end

-- A CFrame at `position` whose UpVector is `up` (VFXUtils bursts fire along UpVector).
local function FacingUp(position: Vector3, up: Vector3): CFrame
	local right = up:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-3 then
		right = up:Cross(Vector3.xAxis)
	end
	return CFrame.fromMatrix(position, right.Unit, up)
end

-- Pushes the target back along -out and springs it into place.
local function Knock(target: Model, out: Vector3)
	local rest = restPivots[target]
	if not rest then
		rest = target:GetPivot()
		restPivots[target] = rest
	end
	local running = knocks[target]
	if running then
		running:Disconnect()
	end
	target:PivotTo(rest - out * Hit.KNOCK)
	knocks[target] = ModelUtils.TweenPivot(target, rest, Hit.KNOCK_TIME, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
end

-- A punch landed on `face` (a target's Face attachment, looking out of the
-- target). `isLocal` is the local trainee's own punch.
function StationHitFeedback.Play(face: Attachment, isLocal: boolean)
	local camera = Workspace.CurrentCamera
	local position = face.WorldPosition
	if not isLocal and (not camera or (camera.CFrame.Position - position).Magnitude > Hit.FX_DISTANCE) then
		return
	end
	local out = face.WorldCFrame.LookVector
	local target = face:FindFirstAncestorWhichIsA("Model")
	if target then
		Knock(target, out)
	end

	local burst = BurstTemplate()
	if burst then
		VFXUtils.Burst(burst, FacingUp(position, out), { Scale = Hit.BURST_SCALE })
	end

	if isLocal then
		local sound = SoundController.PlayLocalSound(Hit.SOUND)
		if sound then
			sound.PlaybackSpeed *= Hit.SOUND_PITCH.Min + math.random() * (Hit.SOUND_PITCH.Max - Hit.SOUND_PITCH.Min)
			sound.Volume *= Hit.SOUND_VOLUME
		end
	end
end

return StationHitFeedback
