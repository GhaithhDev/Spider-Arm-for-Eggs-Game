--!strict
--[[
	SpiderArmCurve

	The shape of one arm: a cubic Bezier from the socket to the claw. It can't
	flip or collapse the way IK chains can, and it is always smooth, which is
	what a bendy tentacle arm wants. Spread lays segments evenly along it by
	arc length, each facing down the curve: a short arm shows its collars one
	spacing apart, and once the arm uses every segment it has, it stretches
	(segments spread apart) as the claw gets further away.
]]

-- Points sampled along the curve to measure its length.
local SAMPLES = 20

local SpiderArmCurve = {}

local sampleT = table.create(SAMPLES + 1, 0)
local sampleLength = table.create(SAMPLES + 1, 0)

local function Point(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

local function Tangent(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1 - t
	return (p1 - p0) * (3 * u * u) + (p2 - p1) * (6 * u * t) + (p3 - p2) * (3 * t * t)
end

-- The curve parameter at `distance` studs along it, from the sampled table.
local function ParamAt(distance: number): number
	for k = 2, SAMPLES + 1 do
		if sampleLength[k] >= distance then
			local span = sampleLength[k] - sampleLength[k - 1]
			local alpha = if span > 1e-6 then (distance - sampleLength[k - 1]) / span else 0
			return sampleT[k - 1] + (sampleT[k] - sampleT[k - 1]) * alpha
		end
	end
	return 1
end

-- Lays segments along the curve p0..p3, one every `spacing` studs (so a
-- short arm shows distinct collars rather than a packed tube), up to
-- `maxCount`; past that they spread further apart. Writes their CFrames into
-- out[1..count], evenly spaced (segment k at the middle of its share), each
-- looking down the curve. `bendAxis` is the axis the arm bends around; it
-- keeps the segments from spinning as the curve turns. Returns how many
-- segments it placed.
function SpiderArmCurve.Spread(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, spacing: number, maxCount: number, bendAxis: Vector3, out: { CFrame }): number
	local previous = p0
	sampleT[1], sampleLength[1] = 0, 0
	for k = 1, SAMPLES do
		local t = k / SAMPLES
		local point = Point(p0, p1, p2, p3, t)
		sampleT[k + 1] = t
		sampleLength[k + 1] = sampleLength[k] + (point - previous).Magnitude
		previous = point
	end
	local length = sampleLength[SAMPLES + 1]
	local count = math.clamp(math.ceil(length / spacing), 1, maxCount)

	for k = 1, count do
		local t = ParamAt(length * (k - 0.5) / count)
		local position = Point(p0, p1, p2, p3, t)
		local tangent = Tangent(p0, p1, p2, p3, t)
		if tangent.Magnitude < 1e-4 then
			tangent = p3 - p0
		end
		local up = tangent:Cross(bendAxis)
		if up.Magnitude < 1e-4 then
			up = Vector3.yAxis
		end
		out[k] = CFrame.lookAlong(position, tangent, up)
	end
	return count
end

return SpiderArmCurve
