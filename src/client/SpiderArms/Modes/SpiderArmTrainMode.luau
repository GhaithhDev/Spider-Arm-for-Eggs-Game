--!strict
--[[
	SpiderArmTrainMode

	A player on a training station: their claws wait at a guard spot in
	front of the chest, bobbing, and every time the server pays a hit (the
	character's HITS_ATTRIBUTE goes up) the next arm in turn punches one of
	the station's targets - pulls back, strikes with its prongs open, grips
	the target as the hit lands (StationHitFeedback), then comes back to
	guard. Each arm keeps to targets on its own side of the body (or the
	middle), cycling through them punch after punch.

	It places the claws itself (Desire.Direct) instead of stepping them, and
	asks the gait to forget every plant once training ends (ResetOnExit), so
	the claws find the ground again.

	Applies while the character's STATION_ATTRIBUTE names a plot whose station
	model this client has placed (TrainingStationModels). Timings and
	distances: TrainingStationConfig.Punch.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Modules
local TrainingStationLayout = require(ReplicatedStorage.Shared.Modules.TrainingStationLayout)
local StationHitFeedback = require(script.Parent.Parent.Parent.Training.StationHitFeedback)
local TrainingStationModels = require(script.Parent.Parent.Parent.Training.TrainingStationModels)
local Types = require(script.Parent.Parent.SpiderArmTypes)

local Punch = TrainingStationConfig.Punch

type Swing = {
	Start: number, -- os.clock() the punch began
	Face: Attachment,
	Landed: boolean, -- the hit feedback has played
}

type State = {
	Station: Model,
	LastHits: number,
	NextArm: number, -- index into the rig's arms of whose turn it is
	Swings: { [Types.Arm]: Swing },
	-- Each arm's next target, cycling through the faces on its side.
	TargetTurn: { [Types.Arm]: number },
}

local states: { [Types.Rig]: State } = setmetatable({}, { __mode = "k" }) :: any

local function EaseIn(t: number): number
	return t * t
end

local function EaseOut(t: number): number
	return 1 - (1 - t) * (1 - t)
end

-- The station this rig's character is training on, if this client has it placed.
local function StationOf(rig: Types.Rig): Model?
	local plotNumber = rig.Character:GetAttribute(TrainingStationConfig.STATION_ATTRIBUTE)
	return if typeof(plotNumber) == "string" then TrainingStationModels.Get(plotNumber) else nil
end

-- The faces `arm` may punch: those on its side of the body, or near the middle.
local function FacesFor(arm: Types.Arm, faces: { Attachment }, frame: CFrame): { Attachment }
	local side = math.sign(arm.Slot.Rest.X)
	local own = {}
	for _, face in faces do
		local across = frame:PointToObjectSpace(face.WorldPosition).X
		if math.abs(across) <= Punch.CENTRE_WIDTH or math.sign(across) == side then
			table.insert(own, face)
		end
	end
	return if #own > 0 then own else faces
end

-- Starts the next arm's punch at the next target on its side.
local function StartSwing(rig: Types.Rig, state: State, frame: CFrame, now: number)
	local faces = TrainingStationLayout.TargetFaces(state.Station)
	if #faces == 0 or #rig.Arms == 0 then
		return
	end
	local index = (state.NextArm - 1) % #rig.Arms + 1
	state.NextArm = index + 1
	local arm = rig.Arms[index]
	local own = FacesFor(arm, faces, frame)
	local turn = (state.TargetTurn[arm] or 0) % #own + 1
	state.TargetTurn[arm] = turn
	state.Swings[arm] = { Start = now, Face = own[turn], Landed = false }
end

-- Where `arm` waits between punches: its slot's own guard spot (each slot has
-- a different one, so the claws fan out instead of bunching), bobbing a
-- little on its own phase.
local function GuardPoint(arm: Types.Arm, context: Types.Context): Vector3
	local guard = arm.Slot.Guard
	-- Weighted so every slot's guard spot gives a different seed (no two claws bob in step).
	local seed = guard.X * 1.7 + guard.Y * 3.1 + guard.Z * 0.7
	local t = context.Time * Punch.GUARD_SWAY_SPEED
	local sway = Vector3.new(math.noise(t, seed, 0), math.noise(t, seed, 10), math.noise(t, seed, 20)) * (Punch.GUARD_SWAY * 2)
	return context.Frame * (guard + sway)
end

-- Fills the arm's Desire for its punch `swing` at `now`; returns false once the punch is over.
local function Swinging(rig: Types.Rig, arm: Types.Arm, swing: Swing, guard: Vector3, forward: Vector3, now: number): boolean
	local desire = arm.Desire
	local face = swing.Face
	local out = face.WorldCFrame.LookVector
	local hitPoint = face.WorldPosition + out * Punch.FACE_STANDOFF
	local windup = guard - forward * Punch.WINDUP_PULL
	local elapsed = now - swing.Start

	desire.Normal = -forward
	desire.Grip = true
	desire.Trail = false
	if elapsed < Punch.WINDUP_TIME then
		desire.Position = guard:Lerp(windup, EaseOut(elapsed / Punch.WINDUP_TIME))
		return true
	end
	elapsed -= Punch.WINDUP_TIME
	if elapsed < Punch.STRIKE_TIME then
		desire.Position = windup:Lerp(hitPoint, EaseIn(elapsed / Punch.STRIKE_TIME))
		desire.Grip = false
		desire.Trail = true
		return true
	end
	elapsed -= Punch.STRIKE_TIME
	if not swing.Landed then
		swing.Landed = true
		StationHitFeedback.Play(face, rig.IsLocal)
	end
	desire.Normal = out
	if elapsed < Punch.HOLD_TIME then
		desire.Position = hitPoint
		return true
	end
	elapsed -= Punch.HOLD_TIME
	if elapsed < Punch.RETRACT_TIME then
		desire.Position = hitPoint:Lerp(guard, EaseOut(elapsed / Punch.RETRACT_TIME))
		desire.Normal = out:Lerp(-forward, elapsed / Punch.RETRACT_TIME)
		return true
	end
	return false
end

local SpiderArmTrainMode: Types.Mode = {
	Name = "Train",
	ResetOnExit = true,
	Applies = function(rig: Types.Rig, context: Types.Context): boolean
		local station = StationOf(rig)
		local state = states[rig]
		if not station then
			states[rig] = nil
			return false
		end
		local hits = rig.Character:GetAttribute(TrainingStationConfig.HITS_ATTRIBUTE)
		hits = if typeof(hits) == "number" then hits else 0
		if not state or state.Station ~= station then
			state = { Station = station, LastHits = hits, NextArm = 1, Swings = {}, TargetTurn = {} }
			states[rig] = state
		end
		-- A hit paid since last frame starts the next arm's punch. At most one a
		-- frame: a trainee coming back into view (rigs out of draw range don't
		-- run) doesn't fire a backlog of punches at once.
		local now = os.clock()
		local newHits = math.min(hits - state.LastHits, 1)
		for _ = 1, newHits do
			StartSwing(rig, state, context.Frame, now)
		end
		state.LastHits = hits
		return true
	end,
	Desire = function(rig: Types.Rig, arm: Types.Arm, context: Types.Context, _resolve: boolean)
		local state = states[rig]
		local desire = arm.Desire
		desire.Direct = true
		desire.Free = false
		desire.Instance = nil
		desire.Material = nil
		local guard = GuardPoint(arm, context)
		local forward = context.Frame.LookVector
		desire.Rest = guard
		desire.RestOffset = Vector3.zero

		local swing = state and state.Swings[arm]
		if swing and Swinging(rig, arm, swing, guard, forward, os.clock()) then
			return
		end
		if state then
			state.Swings[arm] = nil
		end
		desire.Position = guard
		desire.Normal = -forward
		desire.Grip = true
		desire.Trail = false
	end,
}

return SpiderArmTrainMode
