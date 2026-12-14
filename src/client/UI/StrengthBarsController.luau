--[[
	StrengthBarsController

	The two progress bars under the STOP button while the player trains: the
	next "steal N at once" stage ("Next Stage 1.2K / 2.5K", with "UNLOCKS:
	STEAL 2 AT ONCE!" over it) and the next spider arm ("3rd Arm: 320 / 500").
	Both fill from the last milestone passed to the next one
	(StrengthMilestonesConfig, the same lists the server unlocks from) and
	read MAX once every milestone is reached. Shown only while
	PlayerData.OnStation is true.

	Reads from StarterGui.HUD.StrengthBars (built in Studio):
	  Unlock                          TextLabel  what the next stage unlocks
	  StageBar.Clip.Fill              Frame, X scale = progress (clone of Rebirth's ProgressBar)
	  StageBar.Amount                 TextLabel  "1.2K / 2.5K"
	  ArmBar.Clip.Fill, ArmBar.Label  the same for the next arm
]]

--//Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--//Configs
local StrengthMilestonesConfig = require(ReplicatedStorage.Shared.Configs.StrengthMilestonesConfig)
local TrainingStationConfig = require(ReplicatedStorage.Shared.Configs.TrainingStationConfig)

--//Packages
local NumberFormat = require(ReplicatedStorage.Shared.Packages.NumberFormat)
local TweenUtils = require(ReplicatedStorage.Shared.Packages.TweenUtils)

--//Controllers
local PlayerDataClient = require(script.Parent.Parent.Data.PlayerDataClient)
local UIRef = require(script.Parent.UIRef)

local Bars = StrengthMilestonesConfig.Bars

local StrengthBarsController = {}

type Bar = { Fill: GuiObject, Text: TextLabel }

-- How far `strength` is from the last milestone passed to the next (0..1),
-- and the next milestone (nil when all are reached).
local function Progress(list: { StrengthMilestonesConfig.Milestone }, strength: number): (number, StrengthMilestonesConfig.Milestone?)
	local nextMilestone, previous = StrengthMilestonesConfig.Next(list, strength)
	if not nextMilestone then
		return 1, nil
	end
	return math.clamp((strength - previous) / (nextMilestone.Strength - previous), 0, 1), nextMilestone
end

local function SetFill(bar: Bar, progress: number)
	TweenUtils.Play(bar.Fill, Bars.FILL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, {
		Size = UDim2.fromScale(progress, bar.Fill.Size.Y.Scale),
	})
end

-- Fills `template`'s {name} slots from `values`.
local function Fill(template: string, values: { [string]: string }): string
	return (template:gsub("{(%w+)}", function(name)
		return values[name]
	end))
end

local function Refresh(unlock: TextLabel, stage: Bar, arm: Bar, strength: number)
	local stageProgress, nextStage = Progress(StrengthMilestonesConfig.Carry, strength)
	SetFill(stage, stageProgress)
	local current = NumberFormat.Format(math.floor(strength))
	if nextStage then
		unlock.Text = Fill(Bars.STAGE_UNLOCK_TEXT, { count = tostring(nextStage.Count) })
		stage.Text.Text = Fill(Bars.STAGE_AMOUNT_TEXT, { current = current, needed = NumberFormat.Format(nextStage.Strength) })
	else
		unlock.Text = Bars.ALL_STAGES_TEXT
		stage.Text.Text = Bars.MAX_TEXT
	end

	local armProgress, nextArm = Progress(StrengthMilestonesConfig.Arms, strength)
	SetFill(arm, armProgress)
	arm.Text.Text = if nextArm
		then Fill(Bars.ARM_TEXT, {
			ordinal = StrengthMilestonesConfig.Ordinal(nextArm.Count),
			current = current,
			needed = NumberFormat.Format(nextArm.Strength),
		})
		else Bars.ALL_ARMS_TEXT
end

function StrengthBarsController.Start()
	local frame = UIRef.Await({ "HUD", "StrengthBars" }) :: GuiObject
	local unlock = frame:WaitForChild("Unlock") :: TextLabel
	local stageBar = frame:WaitForChild("StageBar")
	local armBar = frame:WaitForChild("ArmBar")
	local stage: Bar = { Fill = stageBar:WaitForChild("Clip"):WaitForChild("Fill") :: GuiObject, Text = stageBar:WaitForChild("Amount") :: TextLabel }
	local arm: Bar = { Fill = armBar:WaitForChild("Clip"):WaitForChild("Fill") :: GuiObject, Text = armBar:WaitForChild("Label") :: TextLabel }

	local strength = PlayerDataClient.Await("Strength") :: NumberValue
	local onStation = PlayerDataClient.Await(TrainingStationConfig.ON_STATION_VALUE) :: BoolValue

	local function Update()
		frame.Visible = onStation.Value
		if onStation.Value then
			Refresh(unlock, stage, arm, strength.Value)
		end
	end
	strength.Changed:Connect(Update)
	onStation.Changed:Connect(Update)
	Update()
end

return StrengthBarsController
