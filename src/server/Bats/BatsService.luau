--[[
	BatsService

	Owns two things:
	  1. Swinging: Tool.Activated (server-side, so there's no swing remote to
	     spoof) plays the swing animation and, SWING_HIT_DELAY later, tests one
	     box in front of the swinger. Anyone caught force-drops the egg they
	     were carrying and gets ragdolled away, exactly like being caught by an
	     EggGuard - both go through KnockbackService.
	  2. Granting: every player holds exactly one bat Tool, cloned from
	     ReplicatedStorage.Shared.Assets.Bats and re-derived from their profile
	     on join and on every respawn. Which one is PlayerData.EquippedBat -
	     "" (the default) means the Normal Bat. A biome bat can only be equipped
	     while its biome is complete in the Animal Index, so availability is
	     derived from DiscoveredAnimals rather than stored anywhere.

	The Bases area is a full safe zone: you can't swing while standing in it,
	and someone standing in it can't be hit from outside.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

--//Configs
local BatsConfig = require(ReplicatedStorage.Shared.Configs.BatsConfig)
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local ZoneConfig = require(ReplicatedStorage.Shared.Configs.ZoneConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

--//Modules
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)

--//Services
local AnimationService = require(ServerScriptService.Server.Animation.AnimationService)
local CarryEggsService = require(ServerScriptService.Server.Eggs.CarryEggsService)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local KnockbackService = require(ServerScriptService.Server.Combat.KnockbackService)
-- Injected in Start() from Services rather than require()d here - both are only
-- read from handlers that can't run before Start has assigned them, and
-- IndexService already require()s TrainingStationService, so going through the
-- Services table keeps this out of that chain.
local IndexService
local ZoneTrackerService

local BatModels = ReplicatedStorage.Shared.Assets.Bats

local BAT_ID_ATTRIBUTE = "BatId"

local BatsService = {}

local lastSwingAt: { [Player]: number } = {}

------------------------------------------------------------------------
-- Swinging
------------------------------------------------------------------------

-- Reused across swings with FilterDescendantsInstances reassigned per call,
-- matching the training station's proximity check. Include (not Exclude) over the
-- other players' characters means world geometry never has to be filtered out.
local swingOverlapParams = OverlapParams.new()
swingOverlapParams.FilterType = Enum.RaycastFilterType.Include

local function isInBases(player: Player): boolean
	return ZoneTrackerService.GetPlayerZone(player) == ZoneConfig.Zones.Bases
end

local function applyHits(swinger: Player, swingerRoot: BasePart)
	local candidates = {}
	for _, other in Players:GetPlayers() do
		if other == swinger or not other.Character then
			continue
		end
		if isInBases(other) then
			continue -- Bases is a safe zone: no reaching into it from outside
		end
		table.insert(candidates, other.Character)
	end
	if #candidates == 0 then
		return
	end

	swingOverlapParams.FilterDescendantsInstances = candidates
	local hitboxCFrame = swingerRoot.CFrame * CFrame.new(0, 0, -BatsConfig.HITBOX_FORWARD_OFFSET)
	local parts = Workspace:GetPartBoundsInBox(hitboxCFrame, BatsConfig.HITBOX_SIZE, swingOverlapParams)

	-- A character contributes many parts to one swing - only hit each once.
	local hitRigs: { [Model]: true } = {}
	for _, part in parts do
		local rig = part:FindFirstAncestorOfClass("Model")
		local victim = rig and Players:GetPlayerFromCharacter(rig)
		if not rig or hitRigs[rig] or not victim then
			continue
		end
		hitRigs[rig] = true

		-- Drop before the fling, the order catchTarget uses, so the eggs land
		-- where they were standing rather than where they end up. A no-op if
		-- they weren't carrying anything - the fling lands either way, and the
		-- empty return is what keeps the toast to people who actually lost some.
		local dropped = CarryEggsService.ForceDropEggs(rig)
		if #dropped == 1 then
			Notify.Send(victim, "error", "You got hit and dropped your egg!")
		elseif #dropped > 1 then
			Notify.Send(victim, "error", `You got hit and dropped {#dropped} eggs!`)
		end

		KnockbackService.RagdollAndKnockback(
			rig,
			swingerRoot.Position,
			BatsConfig.KNOCKBACK_FORCE,
			BatsConfig.KNOCKBACK_UPWARD_FORCE,
			BatsConfig.STUN_DURATION
		)
	end
end

local function onSwing(player: Player)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not rootPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	if os.clock() - (lastSwingAt[player] or 0) < BatsConfig.SWING_COOLDOWN then
		return
	end

	if isInBases(player) then
		Notify.Send(player, "error", "You can't swing in the Bases area!")
		return
	end

	lastSwingAt[player] = os.clock()
	AnimationService.Play(character, BatsConfig.SWING_ANIMATION_NAME, false, Enum.AnimationPriority.Action)

	task.delay(BatsConfig.SWING_HIT_DELAY, function()
		-- Re-read the root: they may have died or respawned during the windup.
		local currentRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if currentRoot and currentRoot == rootPart then
			applyHits(player, currentRoot)
		end
	end)
end

------------------------------------------------------------------------
-- Granting / equipping
------------------------------------------------------------------------

local function isUnlocked(player: Player, batId: string): boolean
	local item = BatsConfig.Items[batId]
	if not item then
		return false
	end
	if not item.Area then
		return true -- the default bat needs no unlock
	end
	return IndexService.IsBiomeComplete(player, item.Area)
end

-- What the player should actually be holding: their saved choice, downgraded to
-- the default if it's blank, unknown, or names a biome they no longer qualify
-- for (which can't happen today - discovery is permanent - but keeps the Tool
-- and the unlock rule from ever disagreeing).
local function resolveEquipped(player: Player): string
	local batId = BatsConfig.Resolve(DataManager.Get(player, "EquippedBat") or "")
	if not isUnlocked(player, batId) then
		return BatsConfig.DEFAULT_BAT
	end
	return batId
end

-- Backpack contents aren't guaranteed to survive a respawn, so this re-derives
-- the bat from the profile the same way InventoryService.GiveInventoryTools
-- re-derives egg/animal Tools. Destroying first (in the Character too - the bat
-- is typically equipped, i.e. parented to the character rather than sitting in
-- the Backpack) is what keeps it to exactly one at a time.
local function giveBat(player: Player)
	DataManager.YieldUntilLoadedOrReleased(player)
	if not player:IsDescendantOf(Players) then
		return
	end

	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end

	for _, container in { backpack, player.Character } do
		if not container then
			continue
		end
		for _, tool in container:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute(BAT_ID_ATTRIBUTE) then
				tool:Destroy()
			end
		end
	end

	local batId = resolveEquipped(player)
	local item = BatsConfig.Items[batId]
	local template = item and BatModels:FindFirstChild(item.Name)
	if not template or not template:IsA("Tool") then
		warn(`BatsService: no Tool named {item and item.Name} under Assets.Bats`)
		return
	end

	local tool = template:Clone()
	-- Tool.Activated fires on the server for an equipped Tool, so the swing
	-- needs no remote of its own. Connected here, the one place a bat is ever
	-- handed out, so there's exactly one handler per Tool - watching the player
	-- for incoming Tools instead re-connects every time the bat is unequipped
	-- back into the Backpack, and every swing then counts several times over.
	tool.Activated:Connect(function()
		onSwing(player)
	end)
	tool.TextureId = item.Image
	tool:SetAttribute(BAT_ID_ATTRIBUTE, batId)
	tool.Parent = backpack
end

local function onEquipBat(player: Player, batId: string): boolean
	if typeof(batId) ~= "string" then
		return false
	end

	-- "" is the client asking for the default bat back, which is always allowed.
	if batId ~= "" then
		if not BatsConfig.Items[batId] then
			return false
		end
		if not isUnlocked(player, batId) then
			Notify.Send(player, "error", "Complete that biome in the index first!")
			return false
		end
	end

	if not DataManager.Set(player, "EquippedBat", batId) then
		return false
	end
	giveBat(player)

	-- Same "Equipped X!" toast TrailsAndAurasService gives its equips; "" maps
	-- to the default bat via the same Resolve giveBat uses.
	local item = BatsConfig.Items[BatsConfig.Resolve(batId)]
	if item then
		Notify.Send(player, "success", `Equipped {item.Name}!`)
	end
	return true
end

local function setupPlayer(player: Player)
	giveBat(player)
	player.CharacterAdded:Connect(function()
		giveBat(player)
	end)
end

function BatsService.Start(Services)
	IndexService = Services.IndexService
	ZoneTrackerService = Services.ZoneTrackerService

	Net:Handle(RemoteConfig.Bats.EquipBat.Name, onEquipBat)

	for _, player in Players:GetPlayers() do
		task.spawn(setupPlayer, player)
	end
	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastSwingAt[player] = nil
	end)
end

return BatsService
