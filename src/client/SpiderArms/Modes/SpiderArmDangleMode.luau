--!strict
--[[
	SpiderArmDangleMode

	Nothing to grip (jumping, falling, a ledge out of reach): every claw lets
	go and hangs at its slot's dangle point beside the body, swaying gently,
	prongs open. The gait carries each claw along with the body and eases it
	toward that point rather than snapping, so the arms trail a little. It is
	the last mode tried, so it always applies, and it never raycasts.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local Types = require(script.Parent.Parent.SpiderArmTypes)

local SpiderArmDangleMode: Types.Mode = {
	Name = "Dangle",
	Applies = function(): boolean
		return true
	end,
	Desire = function(_rig: Types.Rig, arm: Types.Arm, context: Types.Context, _resolve: boolean)
		local slot = arm.Slot
		-- Each slot sways on its own phase (seeded by its rest point), so the arms don't move in step.
		local seed = slot.Rest.X * 1.7 + slot.Rest.Z * 0.9
		local t = context.Time * SpiderArmsConfig.DANGLE_SWAY_SPEED
		local sway = Vector3.new(math.noise(t, seed, 0), math.noise(t, seed, 10), math.noise(t, seed, 20))
			* (SpiderArmsConfig.DANGLE_SWAY * 2)
		local desire = arm.Desire
		desire.Position = context.Frame * (slot.Dangle + sway)
		desire.Rest = desire.Position
		desire.RestOffset = Vector3.zero
		desire.Normal = context.Frame.UpVector
		desire.Free = true
		desire.Instance = nil
		desire.Material = nil
	end,
}

return SpiderArmDangleMode
