--!strict
--[[
	SpiderClimbBody

	Takes the local player's body off its legs and onto the wall for a
	climb, and gives it back. While held: an AlignPosition pins the root to
	the climb's target (cancelling gravity) and an AlignOrientation keeps it
	upright facing the wall; the Humanoid's own states are switched off and it
	sits in Physics, so it neither walks, falls nor turns the body; and the
	body's collisions are off so bumps on the wall can't snag it (the climb
	sweeps a box along each step instead, SpiderClimbMovement). Release puts
	every state, collision and AutoRotate back exactly as it found them and
	drops the body into Freefall.

	Ported from Climb-For-Animals-Eggs' ClimbMovement (constraints and states).
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

-- Jumping stays enabled: switching it off hides the mobile jump button, the
-- very button held to climb. The jump itself is swallowed (SpiderClimbInput).
local HELD_STATES = {
	Enum.HumanoidStateType.Running,
	Enum.HumanoidStateType.RunningNoPhysics,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Freefall,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.Swimming,
}

export type Hold = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Attachment: Attachment,
	Position: AlignPosition,
	Orientation: AlignOrientation,
	-- Every body part's CanCollide, the Humanoid's AutoRotate and each held
	-- state's enabled flag before the hold, to put back.
	Collisions: { [BasePart]: boolean },
	AutoRotate: boolean,
	States: { [Enum.HumanoidStateType]: boolean },
}

local SpiderClimbBody = {}


-- Grabs the body at `target` (its root's CFrame on the wall).
function SpiderClimbBody.Hold(character: Model, humanoid: Humanoid, root: BasePart, target: CFrame): Hold
	local collisions = {}
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			collisions[part] = part.CanCollide
			part.CanCollide = false
		end
	end

	local states = {}
	for _, state in HELD_STATES do
		states[state] = humanoid:GetStateEnabled(state)
		humanoid:SetStateEnabled(state, false)
	end
	local autoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero

	local attachment = Instance.new("Attachment")
	attachment.Name = "SpiderClimbAttachment"
	attachment.Parent = root

	local position = Instance.new("AlignPosition")
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = attachment
	position.MaxForce = SpiderClimbConfig.MAX_FORCE
	position.Responsiveness = SpiderClimbConfig.POSITION_RESPONSIVENESS
	position.Position = target.Position
	position.Parent = root

	local orientation = Instance.new("AlignOrientation")
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.MaxTorque = SpiderClimbConfig.MAX_FORCE
	orientation.Responsiveness = SpiderClimbConfig.TURN_RESPONSIVENESS
	orientation.CFrame = target.Rotation
	orientation.Parent = root

	return {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Attachment = attachment,
		Position = position,
		Orientation = orientation,
		Collisions = collisions,
		AutoRotate = autoRotate,
		States = states,
	}
end

-- Moves the hold's target: where the root goes and which way the body faces.
function SpiderClimbBody.Move(hold: Hold, target: CFrame)
	hold.Position.Position = target.Position
	hold.Orientation.CFrame = target.Rotation
end

-- Lets go: constraints gone, the Humanoid and collisions back as they were,
-- falling from here (`stop` also kills the body's velocity).
function SpiderClimbBody.Release(hold: Hold, stop: boolean)
	hold.Attachment:Destroy()
	hold.Position:Destroy()
	hold.Orientation:Destroy()
	for part, canCollide in hold.Collisions do
		if part.Parent then
			part.CanCollide = canCollide
		end
	end
	table.clear(hold.Collisions)
	local humanoid = hold.Humanoid
	for state, enabled in hold.States do
		humanoid:SetStateEnabled(state, enabled)
	end
	humanoid.AutoRotate = hold.AutoRotate
	if humanoid.Health > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	if stop and hold.Root.Parent then
		hold.Root.AssemblyLinearVelocity = Vector3.zero
		hold.Root.AssemblyAngularVelocity = Vector3.zero
	end
end

return SpiderClimbBody
