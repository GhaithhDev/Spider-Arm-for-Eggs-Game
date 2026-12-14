--[[
	WalkSpeedService

	The only writer of a player's Humanoid.WalkSpeed. A character walks at
	what its Strength buys (WalkSpeedConfig.ComputeWalkSpeed), slowed while
	escaping with an egg by the harshest egg's area (CarrySpeedConfig). It's
	reapplied on spawn and whenever PlayerData.Strength changes, so a Strength
	grant never needs to ask; anything else that changes the figure (picking
	up or losing an egg, the admin's Me-tab speed) calls Apply.

	A system that has to keep the player still (the training station) holds
	them with SetHeld: WalkSpeed stays 0 until it lets go.

	Moved out of the old TreadmillService.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local CarrySpeedConfig = require(ReplicatedStorage.Shared.Configs.CarrySpeedConfig)
local WalkSpeedConfig = require(ReplicatedStorage.Shared.Configs.WalkSpeedConfig)

--//Services
-- The carried-egg registry, read straight off AreaEggsService rather than
-- through CarryEggsService: that one requires this service (to ask for a
-- recompute the moment a carry starts or ends), so requiring it back would
-- close a cycle. AreaEggsService owns the table either way.
local AreaEggsService = require(ServerScriptService.Server.Eggs.AreaEggsService)
local DataManager = require(ServerScriptService.Server.Data.Manager)
local KnockbackService = require(ServerScriptService.Server.Combat.KnockbackService)

local WalkSpeedService = {}

local held: { [Player]: boolean } = {}

-- How much the eggs they're escaping with slow them, by the area the harshest
-- one came from (CarrySpeedConfig). 1 for empty hands, and for an egg whose
-- area has no entry configured.
--
-- Deliberately the slowest egg rather than the product of all of them: a
-- bigger carry stage is earned to haul more per run, and stacking 0.6 five
-- times would leave a full load unable to outrun any guard. WalkSpeedConfig's
-- curve is tuned around escaping an area's guard while carrying its egg, and
-- that stays true whether you hold one or five.
local function GetCarrySpeedModifier(character: Model): number
	local egg = AreaEggsService.GetSlowestCarried(character)
	if not egg then
		return 1
	end
	return CarrySpeedConfig.GetModifier(egg:GetAttribute("Area"))
end

-- Sets `player`'s WalkSpeed from their Strength, carry and admin override.
function WalkSpeedService.Apply(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end

	-- An admin's Me-tab speed (AdminSelfCommands) replaces the whole figure.
	local walkSpeed = if held[player]
		then 0
		else player:GetAttribute("AdminWalkSpeed")
			or WalkSpeedConfig.ComputeWalkSpeed(DataManager.Get(player, "Strength") or 1) * GetCarrySpeedModifier(character)

	-- A stun owns the Humanoid's WalkSpeed until it hands back the snapshot it
	-- took on the first hit, so writing it here would be undone on restore -
	-- and undone to the speed from *before* the egg changed hands, leaving
	-- someone who picked up or lost an egg mid-ragdoll on the wrong speed.
	-- Correcting the snapshot is what actually sticks.
	if KnockbackService.IsStunned(character) then
		KnockbackService.UpdateStunnedWalkSpeed(character, walkSpeed)
		return
	end

	humanoid.WalkSpeed = walkSpeed
end

-- Keeps `player` at WalkSpeed 0 while `isHeld`; letting go restores it.
function WalkSpeedService.SetHeld(player: Player, isHeld: boolean)
	held[player] = if isHeld then true else nil
	WalkSpeedService.Apply(player)
end

local function SetupPlayer(player: Player)
	DataManager.YieldUntilLoadedOrReleased(player)
	if not player:IsDescendantOf(Players) then
		return
	end

	local playerData = player:WaitForChild("PlayerData")
	local strength = playerData:WaitForChild("Strength") :: NumberValue
	strength.Changed:Connect(function()
		WalkSpeedService.Apply(player)
	end)

	local function OnCharacterAdded(character: Model)
		-- A hold belongs to the character that was held.
		held[player] = nil
		character:WaitForChild("Humanoid")
		WalkSpeedService.Apply(player)
	end
	if player.Character then
		task.spawn(OnCharacterAdded, player.Character)
	end
	player.CharacterAdded:Connect(OnCharacterAdded)
end

function WalkSpeedService.Start()
	for _, player in Players:GetPlayers() do
		task.spawn(SetupPlayer, player)
	end
	Players.PlayerAdded:Connect(SetupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		held[player] = nil
	end)
end

return WalkSpeedService
