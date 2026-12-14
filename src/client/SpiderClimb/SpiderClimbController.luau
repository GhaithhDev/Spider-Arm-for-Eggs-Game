--!strict
--[[
	SpiderClimbController

	Everything the local player's arms do that takes the body off its legs,
	start to finish:
	  Climbing  hold jump next to any visible, collidable wall (within
	            GRAB_REACH of the way the body faces or is moving) and the arms
	            grab it; move to climb it; let go of jump to drop. Climbing up
	            past a top edge onto a floor hauls the body over (Mantling);
	            climbing down onto the ground puts it back down. No stamina.
	  Bridging  walking off an edge while the arms still hold the body up (a
	            claw gripping each cliff across a gap) carries it across at the
	            height it left the ground (SpiderClimbBridge), until there's
	            ground under it again or the arms lose their hold and it drops.

	Each frame, in order:
	  1. right after the movement controls (RenderPriority.Input + 1),
	     SpiderClimbInput reads jump and swallows it while the arms carry the
	     body, so jumping is gone and the held button only climbs;
	  2. before physics (PreSimulation), the hold (if any) moves along
	     (SpiderClimbMovement / SpiderClimbMantle / SpiderClimbBridge) and
	     SpiderClimbBody's constraints follow it; or a held jump next to a wall
	     starts a climb, or stepping off an edge while supported starts a bridge.
	While held the character carries ROTATION_OWNER_ATTRIBUTE (the arms'
	camera facing stands down). Climbs are also told to the server, so every
	client's arms grip the wall (SpiderClimbConfig.CLIMBING_ATTRIBUTE).

	The arms only take a body they carry: alive, with arms, not sitting,
	ragdolled or paused by another system (a mount, the training station). Losing
	any of that, or being moved by something else (a teleport), lets go.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

--//Controllers
local SpiderArmsController = require(script.Parent.Parent.SpiderArms.SpiderArmsController)

--//Modules
local SpiderArmSurface = require(script.Parent.Parent.SpiderArms.SpiderArmSurface)
local SpiderClimbBody = require(script.Parent.SpiderClimbBody)
local SpiderClimbBridge = require(script.Parent.SpiderClimbBridge)
local SpiderClimbInput = require(script.Parent.SpiderClimbInput)
local SpiderClimbMantle = require(script.Parent.SpiderClimbMantle)
local SpiderClimbMovement = require(script.Parent.SpiderClimbMovement)

type Phase = "Climbing" | "Mantling" | "Bridging"

type Held = {
	Hold: SpiderClimbBody.Hold,
	Phase: Phase,
	-- Climbing / Mantling: the wall held and the path over its top.
	Wall: SpiderClimbMovement.Wall?,
	Path: SpiderClimbMantle.Path?,
	-- Bridging: where the body is being carried.
	Bridge: SpiderClimbBridge.Bridge?,
}

local SpiderClimbController = {}

local localPlayer: Player
local held: Held? = nil
-- os.clock() before which a held jump can't grab a wall (just let go of one).
local regrabAt = 0

-- The local character's body if the arms carry it, else nil.
local function CarriedBody(): (Model?, Humanoid?, BasePart?)
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local count = localPlayer:GetAttribute(SpiderArmsConfig.COUNT_ATTRIBUTE)
	if not (character and humanoid and root and root:IsA("BasePart")) then
		return nil, nil, nil
	end
	-- Another local system steering the body (admin fly) owns it unless the
	-- arms already hold it.
	local ownedElsewhere = held == nil and character:GetAttribute(SpiderArmsConfig.ROTATION_OWNER_ATTRIBUTE) == true
	local carried = typeof(count) == "number" and count > 0
		and not ownedElsewhere
		and humanoid.Health > 0
		and not humanoid.Sit
		and not humanoid.PlatformStand
		and character:GetAttribute(SpiderArmsConfig.PAUSE_ATTRIBUTE) ~= true
		and root:IsDescendantOf(workspace)
	if not carried then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- How high the root sits above the ground when the body stands.
local function StandHeight(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

-- Whether there's ground near the body's feet: no more than SUPPORT_DROP
-- below them (a small step down is walking, not a gap to be carried over).
local function OverGround(humanoid: Humanoid, root: BasePart): boolean
	local reach = StandHeight(humanoid, root) + SpiderArmsConfig.SUPPORT_DROP
	return SpiderArmSurface.FloorAlong(root.Position, -Vector3.yAxis * reach) ~= nil
end

-- Tells the server (for everyone else's arms) and sets it here at once too,
-- so this client's own arms switch between the wall and the ground without
-- waiting a round trip for the server's copy.
local function SetClimbing(character: Model, climbing: boolean)
	Net:RemoteEvent(RemoteConfig.SpiderArms.SetClimbing.Name):FireServer(climbing)
	character:SetAttribute(SpiderClimbConfig.LOCAL_CLIMBING_ATTRIBUTE, if climbing then true else nil)
end

-- Takes hold of the body in `phase` at `target`.
local function Take(character: Model, humanoid: Humanoid, root: BasePart, phase: Phase, target: CFrame): Held
	local current: Held = {
		Hold = SpiderClimbBody.Hold(character, humanoid, root, target),
		Phase = phase,
		Wall = nil,
		Path = nil,
		Bridge = nil,
	}
	held = current
	character:SetAttribute(SpiderArmsConfig.ROTATION_OWNER_ATTRIBUTE, true)
	return current
end

-- Lets go of the body (`stop` also kills its velocity).
local function Stop(stop: boolean)
	local current = held
	if not current then
		return
	end
	held = nil
	SpiderClimbBody.Release(current.Hold, stop)
	local character = current.Hold.Character
	character:SetAttribute(SpiderArmsConfig.ROTATION_OWNER_ATTRIBUTE, nil)
	if current.Phase ~= "Bridging" then
		SetClimbing(character, false)
		regrabAt = os.clock() + SpiderClimbConfig.REGRAB_COOLDOWN
	end
end

-- A wall in reach to grab: ahead of the body, or where it's heading.
local function WallInReach(humanoid: Humanoid, root: BasePart): RaycastResult?
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local heading = humanoid.MoveDirection * Vector3.new(1, 0, 1)
	for _, direction in { facing, heading } do
		if direction.Magnitude > 1e-3 then
			local hit = SpiderArmSurface.WallAlong(root.Position, direction.Unit * SpiderClimbConfig.GRAB_REACH)
			if hit then
				return hit
			end
		end
	end
	return nil
end

-- Grabs a wall in reach, if any (letting go of a bridge to do it).
local function TryClimb(character: Model, humanoid: Humanoid, root: BasePart): boolean
	if os.clock() < regrabAt then
		return false
	end
	local hit = WallInReach(humanoid, root)
	if not hit then
		return false
	end
	Stop(false)
	local wall = SpiderClimbMovement.FromHit(hit)
	local current = Take(character, humanoid, root, "Climbing", SpiderClimbMovement.Facing(wall))
	current.Wall = wall
	SetClimbing(character, true)
	return true
end

-- Stepped off an edge with the arms gripping floor this very frame: carry it.
-- (Not within a moment of letting go of a wall: that's a drop.)
local function TryBridge(character: Model, humanoid: Humanoid, root: BasePart)
	if os.clock() < regrabAt or humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
		return
	end
	if not SpiderArmsController.IsSupported(localPlayer, true) then
		return
	end
	if OverGround(humanoid, root) then
		return
	end
	local bridge = SpiderClimbBridge.new(root)
	local current = Take(character, humanoid, root, "Bridging", SpiderClimbBridge.Facing(bridge))
	current.Bridge = bridge
end

local function StepMantle(current: Held, wall: SpiderClimbMovement.Wall, path: SpiderClimbMantle.Path, dt: number)
	local position, done = SpiderClimbMantle.Step(path, dt)
	SpiderClimbBody.Move(current.Hold, SpiderClimbMovement.Facing(wall).Rotation + position)
	if done then
		Stop(true)
	end
end

local function StepClimb(current: Held, wall: SpiderClimbMovement.Wall, humanoid: Humanoid, root: BasePart, dt: number)
	if not SpiderClimbInput.JumpHeld() then
		Stop(false)
		return
	end
	if (root.Position - wall.Target).Magnitude > SpiderClimbConfig.DRIFT_LIMIT then
		Stop(false) -- something else moved the body
		return
	end
	local climbSpeed, sidewaysSpeed = SpiderClimbMovement.Speeds(humanoid.WalkSpeed)
	local outcome, floor = SpiderClimbMovement.Step(wall, SpiderClimbInput.Move(humanoid), climbSpeed, sidewaysSpeed, StandHeight(humanoid, root), dt)
	if outcome == "Grounded" or outcome == "Lost" then
		Stop(false)
	elseif outcome == "Ledge" and floor then
		current.Phase = "Mantling"
		current.Path = SpiderClimbMantle.new(root.Position, floor.Position, StandHeight(humanoid, root))
	else
		SpiderClimbBody.Move(current.Hold, SpiderClimbMovement.Facing(wall))
	end
end

local function StepBridge(current: Held, bridge: SpiderClimbBridge.Bridge, character: Model, humanoid: Humanoid, root: BasePart, dt: number)
	if SpiderClimbInput.JumpHeld() and TryClimb(character, humanoid, root) then
		return
	end
	if not SpiderArmsController.IsSupported(localPlayer) then
		Stop(false) -- the arms lost their hold: drop onto the legs
		return
	end
	if (root.Position - bridge.Target).Magnitude > SpiderClimbConfig.DRIFT_LIMIT or OverGround(humanoid, root) then
		Stop(false) -- moved by something else, or across: walking again
		return
	end
	SpiderClimbBridge.Step(bridge, humanoid.MoveDirection, humanoid.WalkSpeed, dt)
	SpiderClimbBody.Move(current.Hold, SpiderClimbBridge.Facing(bridge))
end

local function OnPreSimulation(frameTime: number)
	local character, humanoid, root = CarriedBody()
	local current = held
	if current then
		if not (character and humanoid and root) or current.Hold.Character ~= character then
			Stop(false)
			return
		end
		-- StreamingIntegrityMode froze the body while the area around it streams in: hold still.
		if localPlayer.GameplayPaused then
			return
		end
		local dt = math.min(frameTime, SpiderArmsConfig.MAX_FRAME_TIME)
		if current.Phase == "Bridging" and current.Bridge then
			StepBridge(current, current.Bridge, character, humanoid, root, dt)
		elseif current.Phase == "Mantling" and current.Wall and current.Path then
			StepMantle(current, current.Wall, current.Path, dt)
		elseif current.Wall then
			StepClimb(current, current.Wall, humanoid, root, dt)
		end
	elseif character and humanoid and root then
		if not (SpiderClimbInput.JumpHeld() and TryClimb(character, humanoid, root)) then
			TryBridge(character, humanoid, root)
		end
	end
end

local function OnInput()
	local _, humanoid = CarriedBody()
	local own = localPlayer.Character and localPlayer.Character:FindFirstChildOfClass("Humanoid")
	-- Jump is read for the climb and swallowed only while the arms carry the body.
	SpiderClimbInput.Update(humanoid or own, humanoid ~= nil)
end

function SpiderClimbController.Start()
	localPlayer = Players.LocalPlayer
	localPlayer.CharacterAdded:Connect(function()
		Stop(false)
	end)
	RunService:BindToRenderStep("SpiderClimbInput", Enum.RenderPriority.Input.Value + 1, OnInput)
	RunService.PreSimulation:Connect(OnPreSimulation)
end

return SpiderClimbController
