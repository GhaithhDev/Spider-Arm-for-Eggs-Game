--[[
	KnockbackService

	The one "ragdoll this rig and throw it away from something" effect, shared
	by every source of it: an EggGuard catching its target
	(EggGuardsService.catchTarget) and a player connecting with a bat
	(BatsService). Each caller passes its own force/stun numbers, so guards and
	bats stay independently tunable.
]]

local KnockbackService = {}

-- Snapshot of the movement values a rig had *before* anything stunned it, plus
-- when the current stun ends. Keeping this keyed by rig is what makes
-- overlapping stuns safe: capturing WalkSpeed/JumpPower/JumpHeight on every
-- call means a second hit landing inside the first hit's window snapshots the
-- already-zeroed values, and the delayed restore then freezes the player at
-- WalkSpeed 0 forever. Now the originals are captured only on the first hit
-- and a re-hit just pushes expiresAt out.
local stunnedRigs: {
	[Model]: {
		walkSpeed: number,
		jumpPower: number,
		jumpHeight: number,
		expiresAt: number,
	},
} = {}

local function restore(rig: Model, humanoid: Humanoid)
	local stun = stunnedRigs[rig]
	-- A later hit extended the stun past this task's deadline - that hit's own
	-- task owns the restore now.
	if not stun or os.clock() < stun.expiresAt then
		return
	end

	stunnedRigs[rig] = nil
	if not humanoid.Parent then
		return
	end

	humanoid.PlatformStand = false
	humanoid.WalkSpeed = stun.walkSpeed
	humanoid.JumpPower = stun.jumpPower
	humanoid.JumpHeight = stun.jumpHeight
end

-- Ragdolls the rig (PlatformStand - physics take over instead of the humanoid
-- holding them upright) and knocks it away from sourcePosition for
-- stunDuration, then restores its original movement.
function KnockbackService.RagdollAndKnockback(
	rig: Model,
	sourcePosition: Vector3,
	force: number,
	upwardForce: number,
	stunDuration: number
)
	local humanoid = rig:FindFirstChildOfClass("Humanoid") :: Humanoid?
	local rootPart = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart or humanoid.Health <= 0 then
		return
	end

	local away = rootPart.Position - sourcePosition
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0 then away.Unit else rootPart.CFrame.LookVector

	local stun = stunnedRigs[rig]
	if not stun then
		stun = {
			walkSpeed = humanoid.WalkSpeed,
			jumpPower = humanoid.JumpPower,
			jumpHeight = humanoid.JumpHeight,
			expiresAt = 0,
		}
		stunnedRigs[rig] = stun
	end
	stun.expiresAt = os.clock() + stunDuration

	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.PlatformStand = true

	-- Lands them flat on their back: feet-to-head points along "away" (head
	-- ends up further from the source than their feet), chest facing straight
	-- up. Built directly from basis vectors rather than composing rotations,
	-- so it doesn't depend on whichever way they happened to be facing.
	local chestUp = Vector3.new(0, 1, 0)
	local rightVector = chestUp:Cross(away)
	rootPart.CFrame = CFrame.fromMatrix(rootPart.Position, rightVector, away)

	rootPart.AssemblyLinearVelocity = away * force + Vector3.new(0, upwardForce, 0)

	task.delay(stunDuration, function()
		restore(rig, humanoid)
	end)
end

-- Rewrites the WalkSpeed a running stun will restore. For whoever owns a rig's
-- WalkSpeed (WalkSpeedService, for players): while a stun is up, the Humanoid's
-- own WalkSpeed is 0 and about to be overwritten by the snapshot, so a new
-- value has to land here instead of on the Humanoid or the restore throws it
-- away. No-op on a rig that isn't stunned.
function KnockbackService.UpdateStunnedWalkSpeed(rig: Model, walkSpeed: number)
	local stun = stunnedRigs[rig]
	if stun then
		stun.walkSpeed = walkSpeed
	end
end

-- True while the rig is mid-stun - lets callers skip re-hitting someone who's
-- already down.
function KnockbackService.IsStunned(rig: Model): boolean
	local stun = stunnedRigs[rig]
	return stun ~= nil and os.clock() < stun.expiresAt
end

return KnockbackService
