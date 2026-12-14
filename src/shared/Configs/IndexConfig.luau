local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimalsConfig = require(ReplicatedStorage.Shared.Configs.AnimalsConfig)
local EggsConfig = require(ReplicatedStorage.Shared.Configs.EggsConfig)

local IndexConfig = {}

-- Cash/Strength granted once per animal, claimable after it's been discovered.
-- Derived from the animal's MoneyPerSecond so a new animal needs no entry
-- here: Chicken (10/s) pays 1,500 cash / 100 strength, Kraken (250,000/s) pays
-- 37.5M / 2.5M. Cash is 2.5 min of that animal's base income - a nice bump,
-- not a skip (at 1,000 GreenFields alone paid more than its first 40 min of
-- upgrades cost).
IndexConfig.CASH_PER_MPS = 150
IndexConfig.STRENGTH_PER_MPS = 10

function IndexConfig.GetAnimalReward(animalName: string): { Cash: number, Strength: number }?
	local moneyPerSecond = AnimalsConfig.GetMoneyPerSecond(animalName)
	if not moneyPerSecond then
		return nil
	end
	return {
		Cash = moneyPerSecond * IndexConfig.CASH_PER_MPS,
		Strength = moneyPerSecond * IndexConfig.STRENGTH_PER_MPS,
	}
end

-- AnimalIndex.Biomes.BiomesList's button names don't all match
-- EggsConfig.AreaOrder's keys casing-for-casing ("Wetlands" button vs
-- "WetLands" key) - this is the one translation point, so nothing else in
-- the codebase has to special-case it.
IndexConfig.BiomeButtonToArea = {
	GreenFields = "GreenFields",
	Wetlands = "WetLands",
	SandLands = "SandLands",
	WildWoods = "WildWoods",
	FrozenLands = "FrozenLands",
	LavaLands = "LavaLands",
	OceanDepths = "OceanDepths",
	AncientLands = "AncientLands",
	CosmicLands = "CosmicLands",
	CherryBlossom = "CherryBlossom",
	["Enchanted Mushroom Forest"] = "Enchanted Mushroom Forest",
	["Stormpeak Highlands"] = "Stormpeak Highlands",
}

-- Dedup'd animal list for a biome, derived from its egg pool - the single
-- place both server (completion/reward checks) and client (populating
-- Content) resolve "what animals live here".
function IndexConfig.GetAnimalsForArea(area: string): { string }
	local pool = EggsConfig.EggsPerArea[area]
	if not pool then
		return {}
	end

	local animals, seen = {}, {}
	for _, entry in pool do
		local animalName = AnimalsConfig.PetForEgg[entry.Name]
		if animalName and not seen[animalName] then
			seen[animalName] = true
			table.insert(animals, animalName)
		end
	end
	return animals
end

return IndexConfig
