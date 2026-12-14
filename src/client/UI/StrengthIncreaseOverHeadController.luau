--//Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

--//Pacakges
local InstanceUtils = require(ReplicatedStorage.Shared.Packages.InstanceUtils)
local Trove = require(ReplicatedStorage.Shared.Packages.Trove)
local ModelUtils = require(ReplicatedStorage.Shared.Packages.ModelUtils)
local PartUtils = require(ReplicatedStorage.Shared.Packages.PartUtils)
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)

--//Configs
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Controllers
local TrainingStationModels = require(script.Parent.Parent.Training.TrainingStationModels)
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)

--//CONSTS
local MOVE_AMOUNT = 6
local ANIMATION_DURATION = 3
local STATION_HEIGHT_OFFSET = .5 -- studs above the training station model's top the popup starts at
local STATION_SIDE_SPREAD = 1 -- max sideways drift (along the station's right axis) per unit of rise

--//Cache
-- Resolved on first use, not at module scope: init.client.luau requires every
-- controller synchronously, so a wait out here stalls every controller queued
-- behind this one until the asset replicates.
local strengthIncreaseGuiTemplate: Instance? = nil
local function StrengthIncreaseGuiTemplate(): Instance
	if not strengthIncreaseGuiTemplate then
		strengthIncreaseGuiTemplate = InstanceUtils.AwaitPath(ReplicatedStorage, { "Shared", "Assets", "BillBoards", "StrengthIncreaseGui" }, "SpeedIncreaseOverHead")
	end
	return strengthIncreaseGuiTemplate :: Instance
end
local localPlayer = Players.LocalPlayer
local random = Random.new()

local onStation: BoolValue
local hidden = false -- SetHidden: no new popups while true

local StrengthIncreaseOverHeadController = {}

-- Stops new "+X Strength" popups while a full-screen panel (the Flappy Bird mini
-- game) is up; ones already floating just finish. Gains made meanwhile aren't
-- replayed afterwards.
function StrengthIncreaseOverHeadController.SetHidden(value: boolean)
    hidden = value
end

-- While on the training station the popup rises off the station model rather
-- than the character: the punching arms keep changing the character's
-- bounding box, and drifting in the station's own axes keeps it from flying
-- toward or away from the camera. Anything else (UFO, rewards...) still pops
-- over the head.
local function GetSpawnOriginAndDirection(): (Vector3?, Vector3)
    local station = onStation.Value and TrainingStationModels.GetLocal()
    if station then
        local origin = ModelUtils.GetModelTop(station) + Vector3.yAxis * STATION_HEIGHT_OFFSET
        local sideways = station:GetPivot().RightVector * random:NextNumber(-STATION_SIDE_SPREAD, STATION_SIDE_SPREAD)
        return origin, (sideways + Vector3.yAxis).Unit
    end

    local character = localPlayer.Character
    if not character or not character.PrimaryPart then
        return nil, Vector3.yAxis
    end
    return ModelUtils.GetModelTop(character), Vector3.new(math.random(-1,1),1,math.random(-1,1)).Unit
end

local function RunStrengthIncreaseAnimation(amount: number)
    local topPosition, movingDirection = GetSpawnOriginAndDirection()
    if not topPosition then
        return
    end

    local trove = Trove.new()

    local newPart = PartUtils.createInvisiblePart()
    trove:Add(newPart)
    newPart.Position = topPosition

    local newGui = StrengthIncreaseGuiTemplate():Clone()
    trove:Add(newGui)
    newGui.StrengthIncreaseAmount.Text = `+{NumberFormat.Format(amount)} Strength`
    newGui.Adornee = newPart
    newGui.Parent = newPart

    local tweenInfo = TweenInfo.new(ANIMATION_DURATION, Enum.EasingStyle.Linear, Enum.EasingDirection.In)

    --movingAnimation
    TweenService:Create(
        newPart,
        tweenInfo,
        {Position = topPosition + movingDirection * MOVE_AMOUNT * ANIMATION_DURATION}
    ):Play()

    --fadingAnimation
    TweenService:Create(newGui.StrengthIncreaseAmount, tweenInfo, {TextTransparency = 1}):Play()
    TweenService:Create(newGui.StrengthIncreaseAmount.UIStroke, tweenInfo, {Transparency = 1}):Play()
    TweenService:Create(newGui.ImageLabel, tweenInfo, {ImageTransparency = 1}):Play()

    task.delay(ANIMATION_DURATION, function()
        trove:Destroy()
    end)
end

function StrengthIncreaseOverHeadController.Start()
    local strengthValue = PlayerDataClient.Await("Strength") :: NumberValue
    onStation = PlayerDataClient.Await(TrainingStationConfig.ON_STATION_VALUE) :: BoolValue

    -- Seeded before connecting so the initial data sync's value doesn't read as a gain.
    local lastStrength = strengthValue.Value

    strengthValue:GetPropertyChangedSignal("Value"):Connect(function()
        local delta = strengthValue.Value - lastStrength
        lastStrength = strengthValue.Value
        if delta <= 0 or hidden then
            return
        end
        RunStrengthIncreaseAnimation(delta)
    end)
end

return StrengthIncreaseOverHeadController
