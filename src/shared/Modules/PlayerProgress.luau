--[[
	PlayerProgress

	The three numbers every progress-scaled amount is sized from - the scaled
	daily/playtime rewards (DailyRewardsConfig.Resolve) and the Shop's Cash and
	Strength packs (PacksConfig.GetAmount):
	  IncomePerSecond - Cash/s the player's base animals pay (CurrencyService)
	  StrengthPerSecond  - Strength/s their training station gives with its permanent
	                    multipliers only: level, Strength Pass, trail, aura - no
	                    timed boosts, no x2 tap (TrainingStationService)
	  BestArea        - the furthest EggsConfig.AreaOrder area they've discovered
	                    an animal from, DEFAULT_AREA before any (IndexService)

	RewardsService computes them fresh for every grant and also publishes each
	one as a never-saved PlayerData value, so a label the client draws with Read
	shows the same number the server is about to pay.
]]

local PlayerProgress = {}

export type Progress = {
	IncomePerSecond: number,
	StrengthPerSecond: number,
	BestArea: string,
}

PlayerProgress.DEFAULT_AREA = "GreenFields"

-- The PlayerData value names RewardsService publishes (also the Progress keys).
PlayerProgress.KEYS = { "IncomePerSecond", "StrengthPerSecond", "BestArea" }

-- The published values under a player's PlayerData folder - zeros and
-- DEFAULT_AREA until the server's first push lands.
function PlayerProgress.Read(playerData: Instance): Progress
	local function value(name: string, default: any): any
		local valueObject = playerData:FindFirstChild(name)
		return if valueObject and valueObject:IsA("ValueBase") then (valueObject :: any).Value else default
	end
	return {
		IncomePerSecond = value("IncomePerSecond", 0),
		StrengthPerSecond = value("StrengthPerSecond", 0),
		BestArea = value("BestArea", PlayerProgress.DEFAULT_AREA),
	}
end

-- Calls onChanged whenever any published value changes (or first appears),
-- so a label drawn from Read can redraw itself.
function PlayerProgress.OnChanged(playerData: Instance, onChanged: () -> ())
	local watched: { [string]: boolean } = {}
	local function watch(child: Instance)
		if watched[child.Name] or not table.find(PlayerProgress.KEYS, child.Name) or not child:IsA("ValueBase") then
			return
		end
		watched[child.Name] = true
		child.Changed:Connect(onChanged)
		onChanged()
	end
	for _, child in playerData:GetChildren() do
		watch(child)
	end
	playerData.ChildAdded:Connect(watch)
end

return PlayerProgress
