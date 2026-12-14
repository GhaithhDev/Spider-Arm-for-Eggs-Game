--!strict
--[[
	SpiderArmGait

	Turns where each claw wants to be (its Desire, from the mode) into where
	it is. A planted claw holds still in world space while the body moves
	past it. It only lets go and swings to its new spot when it has fallen
	StepDistance behind its resting spot, or is stretched past MAX_REACH from
	its socket, and only while every claw of the other gait group is planted,
	so the arms take turns like the reference. A step flies along an arc
	lifted off the surface, prongs open and the trail on, and lands with the
	prongs springing shut. A free claw (no surface) rides along with the body
	and eases toward its dangle point instead, and a claw the mode places
	itself (Desire.Direct, a training punch) goes exactly where it's told.

	The controller calls onPlant for each landing, for the dust and sound.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)

--//Modules
local SpiderArmRig = require(script.Parent.SpiderArmRig)
local Types = require(script.Parent.SpiderArmTypes)

-- The prong spring is stepped in slices no longer than this (seconds); an
-- explicit spring at 5 Hz goes unstable above ~0.045 s.
local SPRING_SLICE = 1 / 120

local SpiderArmGait = {}

type Candidate = { Arm: Types.Arm?, Urgency: number, Forced: boolean }

-- Scratch, reused every frame: candidate records are pooled, not allocated.
local candidatePool: { Candidate } = {}
local candidates: { Candidate } = {}
local steppingByGroup: { [number]: number } = {}

local function ByUrgency(a: Candidate, b: Candidate): boolean
	return a.Urgency > b.Urgency
end

local function EaseInOut(t: number): number
	return 0.5 - math.cos(t * math.pi) / 2
end

local function StartStep(arm: Types.Arm, context: Types.Context)
	local desire = arm.Desire
	local distance = (desire.Position - arm.Tip).Magnitude
	arm.Stepping = true
	arm.Planted = false
	arm.StepT = 0
	arm.StepTime = context.StepTime
	arm.From = arm.Tip
	arm.FromNormal = arm.Normal
	arm.To = desire.Position
	arm.ToNormal = desire.Normal
	arm.Lift = math.clamp(distance * SpiderArmsConfig.LIFT_PER_STUD, SpiderArmsConfig.LIFT_RANGE.Min, SpiderArmsConfig.LIFT_RANGE.Max)
	local liftDirection = arm.FromNormal + arm.ToNormal
	arm.LiftDirection = if liftDirection.Magnitude > 1e-3 then liftDirection.Unit else Vector3.yAxis
	SpiderArmRig.SetTrail(arm, true)
end

-- Moves a stepping claw along its arc. The landing spot keeps tracking the
-- desire, so a claw still lands ahead of a body that sped up mid-step.
-- Returns true on the frame it lands.
local function AdvanceStep(arm: Types.Arm, dt: number): boolean
	local desire = arm.Desire
	arm.To = desire.Position
	arm.ToNormal = desire.Normal
	arm.StepT = math.min(arm.StepT + dt / arm.StepTime, 1)
	local t = arm.StepT
	arm.Tip = arm.From:Lerp(arm.To, EaseInOut(t)) + arm.LiftDirection * (math.sin(t * math.pi) * arm.Lift)
	arm.Normal = arm.FromNormal:Lerp(arm.ToNormal, t)
	if t < 1 then
		return false
	end
	arm.Stepping = false
	arm.Planted = true
	arm.Tip = arm.To
	arm.Normal = arm.ToNormal
	SpiderArmRig.SetTrail(arm, false)
	return true
end

-- A claw with nothing to grip rides along with most of the body's movement
-- (DANGLE_CARRY), then eases the rest of the way to its dangle point, so it
-- trails a little without being left behind by a fall or a dash.
local function Float(arm: Types.Arm, context: Types.Context)
	if arm.Stepping then
		arm.Stepping = false
		SpiderArmRig.SetTrail(arm, false)
	end
	arm.Planted = false
	arm.Tip += context.Moved * SpiderArmsConfig.DANGLE_CARRY
	local alpha = 1 - math.exp(-SpiderArmsConfig.DANGLE_FOLLOW * context.DeltaTime)
	arm.Tip = arm.Tip:Lerp(arm.Desire.Position, alpha)
	arm.Normal = arm.Normal:Lerp(arm.Desire.Normal, alpha)
end

-- A mode that places the claw itself (Desire.Direct, a training punch): the
-- tip goes exactly where it says, gripping or open, trail on when asked.
local function Place(arm: Types.Arm)
	local desire = arm.Desire
	arm.Stepping = false
	arm.Planted = desire.Grip
	arm.Tip = desire.Position
	arm.Normal = desire.Normal
	SpiderArmRig.SetTrail(arm, desire.Trail)
end

-- Open prongs swing out at a steady rate; closing prongs spring shut with an
-- overshoot, which is what makes a landing read as a grab. The spring is
-- stepped in short slices so a slow frame can't make it diverge.
local function UpdateProngs(arm: Types.Arm, dt: number)
	local limits = SpiderArmsConfig.PRONG_ANGLE_RANGE
	if arm.Planted then
		local snap = SpiderArmsConfig.PLANT_SNAP
		local omega = 2 * math.pi * snap.Frequency
		local slices = math.max(1, math.ceil(dt / SPRING_SLICE))
		local h = dt / slices
		for _ = 1, slices do
			local accel = omega * omega * (SpiderArmsConfig.PRONG_CLOSED_ANGLE - arm.ProngAngle)
				- 2 * snap.Damping * omega * arm.ProngVelocity
			arm.ProngVelocity += accel * h
			arm.ProngAngle += arm.ProngVelocity * h
		end
	else
		local range = SpiderArmsConfig.PRONG_OPEN_ANGLE - SpiderArmsConfig.PRONG_CLOSED_ANGLE
		arm.ProngVelocity = 0
		arm.ProngAngle = math.min(arm.ProngAngle + range * SpiderArmsConfig.PRONG_OPEN_RATE * dt, SpiderArmsConfig.PRONG_OPEN_ANGLE)
	end
	-- `x ~= x` is NaN: never let a bad value stick.
	if arm.ProngAngle ~= arm.ProngAngle then
		arm.ProngAngle, arm.ProngVelocity = SpiderArmsConfig.PRONG_CLOSED_ANGLE, 0
	end
	arm.ProngAngle = math.clamp(arm.ProngAngle, limits.Min, limits.Max)
end

-- How badly a planted claw needs to step (studs past its limit; > 0 means
-- step), and whether it must step regardless of whose turn it is.
local function StepNeed(arm: Types.Arm, context: Types.Context): (number, boolean)
	local behind = (arm.Desire.Rest - arm.Tip).Magnitude - context.StepDistance
	local overReach = (arm.Tip - arm.ShoulderPosition).Magnitude - SpiderArmsConfig.MAX_REACH
	return math.max(behind, overReach), overReach > 0
end

local function AddCandidate(arm: Types.Arm, urgency: number, forced: boolean)
	local index = #candidates + 1
	local record = candidatePool[index]
	if not record then
		record = { Arm = nil, Urgency = 0, Forced = false }
		candidatePool[index] = record
	end
	record.Arm, record.Urgency, record.Forced = arm, urgency, forced
	candidates[index] = record
end

-- Updates every claw of `rig` for this frame. Each arm's Desire must already
-- be filled in by the mode.
function SpiderArmGait.Update(rig: Types.Rig, context: Types.Context, onPlant: (Types.Rig, Types.Arm) -> ())
	local dt = context.DeltaTime
	table.clear(candidates)
	table.clear(steppingByGroup)
	local stepping = 0

	for _, arm in rig.Arms do
		if arm.Desire.Direct then
			Place(arm)
		elseif arm.Desire.Free then
			Float(arm, context)
		elseif arm.Stepping then
			if AdvanceStep(arm, dt) then
				onPlant(rig, arm)
			end
		elseif not arm.Planted then
			-- Coming out of a dangle: land as soon as there's ground, whoever's turn it is.
			StartStep(arm, context)
		else
			local urgency, forced = StepNeed(arm, context)
			-- Only worth a step if it would land somewhere else.
			local moves = (arm.Desire.Position - arm.Tip).Magnitude >= SpiderArmsConfig.STEP_MIN_MOVE
			if urgency > 0 and moves then
				AddCandidate(arm, urgency, forced)
			elseif urgency > 0 then
				-- Due a step but the landing spot hasn't been re-checked: do that next frame.
				arm.NeedsResolve = true
			end
		end
		if arm.Stepping then
			stepping += 1
			steppingByGroup[arm.Slot.Group] = (steppingByGroup[arm.Slot.Group] or 0) + 1
		end
	end

	-- The claws furthest behind go first, within the gait's limits.
	table.sort(candidates, ByUrgency)
	local maxStepping = math.max(1, math.ceil(#rig.Arms * SpiderArmsConfig.MAX_STEPPING_FRACTION))
	for _, candidate in candidates do
		local arm = candidate.Arm :: Types.Arm
		local group = arm.Slot.Group
		local otherGroupStepping = stepping - (steppingByGroup[group] or 0) > 0
		if candidate.Forced or (not otherGroupStepping and stepping < maxStepping) then
			StartStep(arm, context)
			stepping += 1
			steppingByGroup[group] = (steppingByGroup[group] or 0) + 1
		end
		candidate.Arm = nil
	end

	for _, arm in rig.Arms do
		UpdateProngs(arm, dt)
	end
end

-- Forgets every plant, so the claws re-find the ground (a new character, a
-- teleport, or a rig that was out of sight): they dangle and then step down.
function SpiderArmGait.Reset(rig: Types.Rig)
	rig.LastRootPosition = rig.Root.Position
	for _, arm in rig.Arms do
		arm.Planted = false
		arm.Stepping = false
		arm.Tip = rig.Root.CFrame * arm.Slot.Dangle
		arm.Desire.Free = true
		SpiderArmRig.SetTrail(arm, false)
	end
end

return SpiderArmGait
