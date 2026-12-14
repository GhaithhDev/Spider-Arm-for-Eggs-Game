--[[
	StrengthMilestonesService

	Turns a player's Strength into what it has unlocked
	(StrengthMilestonesConfig): how many spider arms they have
	(SpiderArmsService.SetArmCount, the SpiderArmCount attribute every client
	draws from) and how many eggs they can carry at once (the CarryCapacity
	player attribute CarryEggsService reads). Applied once the profile loads
	and again whenever PlayerData.Strength changes, whatever changed it:
	training, rewards, packs, the admin panel or a rebirth's reset.

	Passing a milestone (not loading in with it) is a moment: a toast saying
	what unlocked, and confetti.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--//Configs
local RemoteConfig = require(ReplicatedStorage.Shared.Configs.RemoteConfig)
local StrengthMilestonesConfig = require(ReplicatedStorage.Shared.Configs.StrengthMilestonesConfig)

--//Modules
local Notify = require(ReplicatedStorage.Shared.Modules.Notify)

--//Packages
local Net = require(ReplicatedStorage.Shared.Packages.Net)

--//Services
local DataManager = require(ServerScriptService.Server.Data.Manager)
local SpiderArmsService = require(ServerScriptService.Server.SpiderArms.SpiderArmsService)

local StrengthMilestonesService = {}

-- What each player had unlocked last time, to spot a milestone being passed.
local unlocked: { [Player]: { Arms: number, Carry: number } } = {}

local function Celebrate(player: Player, message: string)
	Notify.Send(player, "success", message)
	Net:RemoteEvent(RemoteConfig.Notifications.Confetti.Name):FireClient(player)
end

-- Sets `player`'s arm count and carry capacity for `strength`; celebrates a
-- milestone passed since last time (never on the first apply after loading).
local function Apply(player: Player, strength: number)
	local arms = StrengthMilestonesConfig.CountFor(StrengthMilestonesConfig.Arms, StrengthMilestonesConfig.BASE_ARMS, strength)
	local carry = StrengthMilestonesConfig.CountFor(StrengthMilestonesConfig.Carry, StrengthMilestonesConfig.BASE_CARRY, strength)
	SpiderArmsService.SetArmCount(player, arms)
	player:SetAttribute(StrengthMilestonesConfig.CARRY_ATTRIBUTE, carry)

	local previous = unlocked[player]
	unlocked[player] = { Arms = arms, Carry = carry }
	if not previous then
		return
	end
	if arms > previous.Arms then
		Celebrate(player, (StrengthMilestonesConfig.ARM_UNLOCKED_TEXT:gsub("{ordinal}", StrengthMilestonesConfig.Ordinal(arms))))
	end
	if carry > previous.Carry then
		Celebrate(player, (StrengthMilestonesConfig.CARRY_UNLOCKED_TEXT:gsub("{count}", tostring(carry))))
	end
end

local function SetupPlayer(player: Player)
	DataManager.YieldUntilLoadedOrReleased(player)
	if not player:IsDescendantOf(Players) then
		return
	end
	local strength = player:WaitForChild("PlayerData"):WaitForChild("Strength") :: NumberValue
	strength.Changed:Connect(function(value)
		Apply(player, value)
	end)
	Apply(player, strength.Value)
end

function StrengthMilestonesService.Start()
	for _, player in Players:GetPlayers() do
		task.spawn(SetupPlayer, player)
	end
	Players.PlayerAdded:Connect(SetupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		unlocked[player] = nil
	end)
end

return StrengthMilestonesService
