local WalkSpeedConfig = {}

-- Strength-stat -> Humanoid.WalkSpeed breakpoints: WALKSPEED_FROM_STRENGTH[walkSpeed]
-- is the Strength stat required to reach that WalkSpeed. ComputeWalkSpeed
-- linearly interpolates between consecutive breakpoints (clamped outside the
-- table's range) - each later breakpoint demands a far larger Strength jump than
-- the last, so progress naturally decelerates without a separate asymptotic
-- curve.
WalkSpeedConfig.WALKSPEED_FROM_STRENGTH = {
	[50] = 0,
	[100] = 50_000,
	[150] = 5_000_000,
	[225] = 1_000_000_000,
	[300] = 5_000_000_000,
	[400] = 20_000_000_000,
	[500] = 50_000_000_000,
}

local sortedBreakpoints = {}
for walkSpeed, strengthRequired in WalkSpeedConfig.WALKSPEED_FROM_STRENGTH do
	table.insert(sortedBreakpoints, { WalkSpeed = walkSpeed, Strength = strengthRequired })
end
table.sort(sortedBreakpoints, function(a, b)
	return a.Strength < b.Strength
end)

function WalkSpeedConfig.ComputeWalkSpeed(strength: number): number
	local first = sortedBreakpoints[1]
	if strength <= first.Strength then
		return first.WalkSpeed
	end

	local last = sortedBreakpoints[#sortedBreakpoints]
	if strength >= last.Strength then
		return last.WalkSpeed
	end

	for i = 1, #sortedBreakpoints - 1 do
		local lower, upper = sortedBreakpoints[i], sortedBreakpoints[i + 1]
		if strength <= upper.Strength then
			local progress = (strength - lower.Strength) / (upper.Strength - lower.Strength)
			return lower.WalkSpeed + (upper.WalkSpeed - lower.WalkSpeed) * progress
		end
	end

	return last.WalkSpeed
end

-- The inverse of ComputeWalkSpeed: the Strength stat needed to reach walkSpeed.
-- Clamped the same way - anything past the last breakpoint returns that
-- breakpoint's Strength, since no stat goes faster.
function WalkSpeedConfig.ComputeStrengthForWalkSpeed(walkSpeed: number): number
	local first = sortedBreakpoints[1]
	if walkSpeed <= first.WalkSpeed then
		return first.Strength
	end

	local last = sortedBreakpoints[#sortedBreakpoints]
	if walkSpeed >= last.WalkSpeed then
		return last.Strength
	end

	for i = 1, #sortedBreakpoints - 1 do
		local lower, upper = sortedBreakpoints[i], sortedBreakpoints[i + 1]
		if walkSpeed <= upper.WalkSpeed then
			local progress = (walkSpeed - lower.WalkSpeed) / (upper.WalkSpeed - lower.WalkSpeed)
			return lower.Strength + (upper.Strength - lower.Strength) * progress
		end
	end

	return last.Strength
end

return WalkSpeedConfig
