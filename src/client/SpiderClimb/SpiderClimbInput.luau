--!strict
--[[
	SpiderClimbInput

	The local player's climb input, the same on every device. Jump (Space,
	the mobile jump button, a gamepad's A) is read straight off the Humanoid
	right after the movement controls write it each frame; while the arms
	carry the body it is then cleared, so the Humanoid never jumps and the
	held button only means "grab the wall". The mobile jump button stays on
	screen because jumping itself is never disabled on the Humanoid (that
	would hide the button); touch auto-jump is switched off meanwhile. When
	something else owns the body (the training station, a mount) jump is left alone
	and works as normal.

	Movement comes from Humanoid.MoveDirection, turned back into the stick or
	WASD input in camera space, so it works for every control scheme.
]]

--//Services
local Workspace = game:GetService("Workspace")

local SpiderClimbInput = {}

local jumpHeld = false

-- Reads (and, when `swallow`, clears) this frame's jump. Call right after the
-- movement controls have run (RenderPriority.Input + 1).
function SpiderClimbInput.Update(humanoid: Humanoid?, swallow: boolean)
	jumpHeld = humanoid ~= nil and humanoid.Jump
	if humanoid and swallow and humanoid.Jump then
		humanoid.Jump = false
	end
	-- Touch auto-jump fires inside the physics step, after the clear above:
	-- off while the arms carry the body (the jump button stays on screen).
	if humanoid and humanoid.AutoJumpEnabled == swallow then
		humanoid.AutoJumpEnabled = not swallow
	end
end

-- Whether jump is held this frame.
function SpiderClimbInput.JumpHeld(): boolean
	return jumpHeld
end

-- The movement input in camera space: X = right, Y = forward (each -1..1).
-- Undoes the camera yaw Humanoid:Move applies to MoveDirection.
function SpiderClimbInput.Move(humanoid: Humanoid): Vector2
	local move = humanoid.MoveDirection
	local camera = Workspace.CurrentCamera
	if not camera or move.Magnitude < 1e-3 then
		return Vector2.zero
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		-- Looking straight up or down: the camera's up vector carries the yaw.
		local up = camera.CFrame.UpVector
		flat = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	local input = CFrame.lookAlong(Vector3.zero, flat.Unit):VectorToObjectSpace(move)
	return Vector2.new(input.X, -input.Z)
end

return SpiderClimbInput
