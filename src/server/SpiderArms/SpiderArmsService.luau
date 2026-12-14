--[[
	SpiderArmsService

	The server's say over the spider arms: how many each player has, and the
	body they carry. The count goes onto the Player as the
	SpiderArmsConfig.COUNT_ATTRIBUTE attribute, which replicates to every
	client; each client then builds and animates everyone's arms itself
	(SpiderArmsController). Nothing about where the arms are is ever sent or
	trusted.

	Whether the arms hold the body up, and the lift onto them, is worked out
	on the owner's client (SpiderArmSupport, SpiderArmLift); the server's
	HipHeight stays the body's own. Systems that take the body over
	(MountService, TrainingStationService) call SetBodyPaused(true) before they
	touch HipHeight or place the character: the clients then set the body
	down, stop posing and turning it, and stop it climbing.
	SetBodyPaused(false) hands it back.

	Climbing happens on the climber's own client (it owns its character's
	physics); the server only passes on that they're climbing, as
	SpiderClimbConfig.CLIMBING_ATTRIBUTE on the character, so other clients'
	arms grip the wall. A climb request is ignored while the body is paused
	or dead, and rate-limited.

	A player joins with SpiderArmsConfig.START_ARMS; once their profile
	loads, StrengthMilestonesService sets the count their Strength unlocked.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local SpiderArmsConfig = require(ReplicatedStorage.Shared.Configs.SpiderArmsConfig)
local SpiderClimbConfig = require(ReplicatedStorage.Shared.Configs.SpiderClimbConfig)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

local SpiderArmsService = {}

local lastClimbRequest: { [Player]: number } = {}

-- Sets how many arms `player` has: never fewer than everyone starts with, and
-- never more than the slots support.
function SpiderArmsService.SetArmCount(player: Player, count: number)
	local clamped = math.clamp(math.floor(count), SpiderArmsConfig.START_ARMS, math.min(SpiderArmsConfig.MAX_ARMS, #SpiderArmsConfig.Slots))
	player:SetAttribute(SpiderArmsConfig.COUNT_ATTRIBUTE, clamped)
end

function SpiderArmsService.GetArmCount(player: Player): number
	local count = player:GetAttribute(SpiderArmsConfig.COUNT_ATTRIBUTE)
	return if typeof(count) == "number" then count else SpiderArmsConfig.START_ARMS
end

-- Lets another system own `player`'s body (a mount, the training station): the
-- clients set it down and leave its pose, facing and climbing alone. Call it
-- before touching HipHeight or placing the character; unpause after.
function SpiderArmsService.SetBodyPaused(player: Player, paused: boolean)
	local character = player.Character
	if character then
		character:SetAttribute(SpiderArmsConfig.PAUSE_ATTRIBUTE, paused)
		if paused then
			character:SetAttribute(SpiderClimbConfig.CLIMBING_ATTRIBUTE, nil)
		end
	end
end

-- The client says its arms grabbed or let go of a wall.
local function OnSetClimbing(player: Player, climbing: unknown)
	if typeof(climbing) ~= "boolean" then
		return
	end
	-- Only grabbing is rate-limited: letting go always lands, so no one is left
	-- shown climbing after they've dropped.
	local now = os.clock()
	if climbing then
		if now - (lastClimbRequest[player] or 0) < SpiderClimbConfig.REQUEST_COOLDOWN then
			return
		end
		lastClimbRequest[player] = now
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	local allowed = humanoid.Health > 0 and character:GetAttribute(SpiderArmsConfig.PAUSE_ATTRIBUTE) ~= true
	character:SetAttribute(SpiderClimbConfig.CLIMBING_ATTRIBUTE, if climbing and allowed then true else nil)
end

local function OnPlayerAdded(player: Player)
	SpiderArmsService.SetArmCount(player, SpiderArmsConfig.START_ARMS)
end

function SpiderArmsService.Start()
	Net:Connect(RemoteConfig.SpiderArms.SetClimbing.Name, OnSetClimbing)
	Players.PlayerRemoving:Connect(function(player)
		lastClimbRequest[player] = nil
	end)
	Players.PlayerAdded:Connect(OnPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(OnPlayerAdded, player)
	end
end

return SpiderArmsService
