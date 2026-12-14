--!strict
--[[
	SpiderClimbMantle

	Climbing over the top of a wall onto the floor past its edge: the arms
	haul the body straight up until it clears the lip, then in over the floor
	to stand on it, in MANTLE_TIME seconds, eased so it surges up and settles
	down. The climb's hold carries the body along this path, then lets go
	onto the floor.
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

export type Path = {
	From: Vector3,
	Over: Vector3,
	To: Vector3,
	-- Share of the time spent going up (by distance), and progress 0..1.
	UpShare: number,
	T: number,
}

local SpiderClimbMantle = {}

local function EaseOut(t: number): number
	return 1 - (1 - t) * (1 - t)
end

-- A path from the body's `from` to standing on `floor` (where its root goes,
-- `standHeight` above the floor).
function SpiderClimbMantle.new(from: Vector3, floor: Vector3, standHeight: number): Path
	local to = floor + Vector3.yAxis * standHeight
	local over = Vector3.new(from.X, math.max(to.Y, from.Y) + SpiderClimbConfig.MANTLE_CLEARANCE, from.Z)
	local rise = (over - from).Magnitude
	local across = (to - over).Magnitude
	return {
		From = from,
		Over = over,
		To = to,
		UpShare = if rise + across > 1e-3 then rise / (rise + across) else 0.5,
		T = 0,
	}
end

-- Advances the path; returns where the root goes now and whether it's done.
function SpiderClimbMantle.Step(path: Path, dt: number): (Vector3, boolean)
	path.T = math.min(path.T + dt / SpiderClimbConfig.MANTLE_TIME, 1)
	local t = path.T
	local position
	if t < path.UpShare then
		position = path.From:Lerp(path.Over, EaseOut(t / path.UpShare))
	else
		position = path.Over:Lerp(path.To, EaseOut((t - path.UpShare) / math.max(1 - path.UpShare, 1e-3)))
	end
	return position, t >= 1
end

return SpiderClimbMantle
