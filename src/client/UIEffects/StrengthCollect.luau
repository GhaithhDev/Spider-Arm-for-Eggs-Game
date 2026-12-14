--!strict
--[[
	StrengthCollect

	The "+X [strength]" collect effect: a Shared.Packages.CollectEffect aimed at
	HUD.Stats.Strength. When PlayerData.Strength goes up while the player is being
	abducted by a UFO (UFOEventController.IsAbducting) or running on the training station
	(PlayerData.OnStation), the gain bursts out of its source - the character for
	the UFO, the top of the station model for the station - and flies into the
	counter. The gain is split evenly across the source's frames and each frame
	shows its share. Any other Strength gain plays nothing.

	The counter ticks up per landing: StrengthDisplayController shows Strength minus
	InFlightValue(), and listens to Changed, which fires only after the in-flight
	value is updated - so the display never sees the raw jump.
]]

--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

--//Configs
local StrengthCollectConfig = require(ReplicatedStorage.Shared.Configs.UIEffects.StrengthCollect)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Packages
local CollectEffect = require(ReplicatedStorage.Shared.Packages.CollectEffect)
local ModelUtils = require(ReplicatedStorage.Shared.Packages.ModelUtils)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Controllers
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local SoundController = require(script.Parent.Parent.Sound.SoundController)
local TrainingStationModels = require(script.Parent.Parent.Training.TrainingStationModels)
local UFOEventController = require(script.Parent.Parent.Events.UFOEventController)
local UIRef = require(script.Parent.Parent.UI.UIRef)

local GUI_NAME = "StrengthCollect"
local GUI_DISPLAY_ORDER = 150 -- above Main (0), below confetti (199)

local StrengthCollect = {}

-- Created at load, not in Start, so StrengthDisplayController can connect to it whatever
-- order the bootstrap's task.spawn'd Starts happen to run in.
local changed = Instance.new("BindableEvent")
changed.Name = "StrengthCollectChanged"
StrengthCollect.Changed = changed.Event

--//Cache
local effect: any = nil
local hidden = false -- SetHidden: gains made meanwhile land in the counter without a burst
local localPlayer = Players.LocalPlayer

local function SfxSound(name: string?): Sound?
	if typeof(name) ~= "string" or name == "" then
		return nil
	end
	local sfx = SoundService:FindFirstChild("SFX")
	local sound = sfx and sfx:FindFirstChild(name)
	return if sound and sound:IsA("Sound") then sound else nil
end

-- Where a Strength gain came from and where its frames should burst out of, or nil
-- for a gain this effect doesn't cover. The UFO wins: the training station can't be
-- running while the character is lifted into a ship.
local function SourceOf(onStation: BoolValue): ({ Frames: number, BurstSound: boolean? }?, Vector3?)
	if UFOEventController.IsAbducting() then
		local character = localPlayer.Character
		return StrengthCollectConfig.UFO, if character then ModelUtils.GetModelTop(character) else nil
	end
	if onStation.Value then
		local station = TrainingStationModels.GetLocal()
		return StrengthCollectConfig.Station, if station then ModelUtils.GetModelTop(station) else nil
	end
	return nil, nil
end

-- The Strength still flying toward the counter.
function StrengthCollect.InFlightValue(): number
	return if effect then effect:InFlightValue() else 0
end

-- Stops new bursts while a full-screen panel (the Flappy Bird mini game) is up;
-- frames already flying just finish.
function StrengthCollect.SetHidden(value: boolean)
	hidden = value
end

function StrengthCollect.Start()
	local strengthFrame = UIRef.Await({ "HUD", "Stats", "Strength" }) :: ImageLabel
	local strengthAmount = strengthFrame:WaitForChild("Amount") :: TextLabel

	local config = table.clone(StrengthCollectConfig.Effect) :: any
	config.Name = GUI_NAME
	config.DisplayOrder = GUI_DISPLAY_ORDER
	config.LandSoundMinInterval = StrengthCollectConfig.Sounds.LandMinInterval

	-- Stats.Strength is the strength icon itself, so it's both where the frames fly and
	-- the image they copy. Only the amount shakes, so nothing fights the Stats
	-- column's layout or HUDSlideController's slide.
	effect = CollectEffect.new({
		Target = strengthFrame,
		Icon = strengthFrame,
		AmountLabel = strengthAmount,
		ShakeTargets = { strengthAmount },
		Config = config,
		BurstSound = SfxSound(StrengthCollectConfig.Sounds.Burst),
		LandSound = SfxSound(StrengthCollectConfig.Sounds.Land),
		-- through SoundController so the Settings SFX slider still scales them
		PlaySound = function(sound: Sound)
			SoundController.PlayLocalSound(sound)
		end,
	})
	effect.Changed:Connect(function()
		changed:Fire()
	end)

	local strengthValue = PlayerDataClient.Await("Strength") :: NumberValue
	local onStation = PlayerDataClient.Await(TrainingStationConfig.ON_STATION_VALUE) :: BoolValue

	-- Seeded before connecting so the initial data sync's value doesn't read as a gain.
	local lastStrength = strengthValue.Value
	strengthValue:GetPropertyChangedSignal("Value"):Connect(function()
		local delta = strengthValue.Value - lastStrength
		lastStrength = strengthValue.Value
		if delta > 0 and not hidden then
			local source, origin = SourceOf(onStation)
			if source then
				local frames = math.max(source.Frames, 1)
				effect:Play(frames, origin, {
					Value = delta,
					Text = `+{NumberFormat.Format(delta / frames)}`,
					BurstSound = source.BurstSound,
				})
			end
		end
		-- always, so a spend (or a gain from another source) still refreshes the display
		changed:Fire()
	end)
end

return StrengthCollect
