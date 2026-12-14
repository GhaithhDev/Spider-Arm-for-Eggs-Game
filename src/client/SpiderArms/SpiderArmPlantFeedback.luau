--!strict
--[[
	SpiderArmPlantFeedback

	What a claw landing looks and sounds like: a small puff of dust where it
	grips, tinted to the colour of what it landed on, and, for the local
	player's own claws only, a soft clack at a random pitch, so walking has a
	tactile rhythm without every other player's arms clattering in your ears.
	Throttled per rig (PLANT_FX_COOLDOWN) and by distance from the camera.
	The prongs' spring shut (SpiderArmGait) is the visual half of the grab.

	Reads Shared.Assets.VFX.<SpiderArmsConfig.PLANT_DUST> (a VFXUtils burst)
	and SoundService.SFX.<SpiderArmsConfig.PLANT_SOUND>.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Packages
local VFXUtils = require(ReplicatedStorage.Shared.Packages.VFXUtils)

--//Controllers
local SoundController = require(script.Parent.Parent.Sound.SoundController)

--//Modules
local SpiderArmSurface = require(script.Parent.SpiderArmSurface)
local Types = require(script.Parent.SpiderArmTypes)

local SpiderArmPlantFeedback = {}

local warnedMissingDust = false

local function DustTemplate(): Attachment?
	local assets = ReplicatedStorage.Shared:FindFirstChild("Assets")
	local vfx = assets and assets:FindFirstChild("VFX")
	local template = vfx and vfx:FindFirstChild(SpiderArmsConfig.PLANT_DUST)
	if template and template:IsA("Attachment") then
		return template
	end
	if not warnedMissingDust then
		warnedMissingDust = true
		warn(`SpiderArmPlantFeedback: no Attachment Shared.Assets.VFX.{SpiderArmsConfig.PLANT_DUST}`)
	end
	return nil
end

-- A CFrame at `position` whose UpVector is `up` (VFXUtils bursts fire along UpVector).
local function FacingUp(position: Vector3, up: Vector3): CFrame
	local right = up:Cross(Vector3.zAxis)
	if right.Magnitude < 1e-3 then
		right = up:Cross(Vector3.xAxis)
	end
	return CFrame.fromMatrix(position, right.Unit, up)
end

function SpiderArmPlantFeedback.Play(rig: Types.Rig, arm: Types.Arm)
	local camera = Workspace.CurrentCamera
	local range = if rig.IsLocal then SpiderArmsConfig.PLANT_FX_DISTANCE else SpiderArmsConfig.PLANT_FX_DISTANCE_OTHERS
	if not camera or (camera.CFrame.Position - arm.Tip).Magnitude > range then
		return
	end
	-- Many arms at speed land many times a second; one puff and clack per
	-- cooldown per rig keeps the rhythm without flooding parts and sounds.
	local now = os.clock()
	if now - rig.LastPlantFeedback < SpiderArmsConfig.PLANT_FX_COOLDOWN then
		return
	end
	rig.LastPlantFeedback = now

	local dust = DustTemplate()
	if dust then
		local up = if arm.Normal.Magnitude > 1e-3 then arm.Normal.Unit else Vector3.yAxis
		local tint = SpiderArmSurface.ColourOf(arm.Desire.Instance, arm.Desire.Material)
		VFXUtils.Burst(dust, FacingUp(arm.Tip, up), {
			Scale = SpiderArmsConfig.PLANT_DUST_SCALE,
			Tint = tint,
		})
	end

	if rig.IsLocal and SpiderArmsConfig.PLANT_SOUND then
		local sound = SoundController.PlayLocalSound(SpiderArmsConfig.PLANT_SOUND)
		if sound then
			local pitch = SpiderArmsConfig.PLANT_SOUND_PITCH
			sound.PlaybackSpeed *= pitch.Min + math.random() * (pitch.Max - pitch.Min)
			sound.Volume *= SpiderArmsConfig.PLANT_SOUND_VOLUME
		end
	end
end

return SpiderArmPlantFeedback
