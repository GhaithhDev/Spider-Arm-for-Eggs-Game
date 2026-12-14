local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggsConfig = require(ReplicatedStorage.Shared.Configs.EggsConfig)

local AnimalsConfig = {}

-- Image is a placeholder (rbxassetid://0) for every entry until real asset
-- ids are filled in - used by AnimalIndex's per-animal cards.
AnimalsConfig.Pets = {

	--GreenFields
	Chicken = {
		MoneyPerSecond = 10,
		HatchesFrom = "Chicken Egg",
		Image = "rbxassetid://87325198896135",
	},
	["Pipi Avocado"] = {
		MoneyPerSecond = 25,
		HatchesFrom = "Pipi Avocado Egg",
		Image = "rbxassetid://102577179201630",
	},
	["Pipi Kiwi"] = {
		MoneyPerSecond = 50,
		HatchesFrom = "Pipi Kiwi Egg",
		Image = "rbxassetid://103228762850539",
	},
	["CapyBara"] = {
		MoneyPerSecond = 75,
		HatchesFrom = "CapyBara Egg",
		Image = "rbxassetid://88006449559002",
	},
	["Raccoon"] = {
		MoneyPerSecond = 100,
		HatchesFrom = "Raccoon Egg",
		Image = "rbxassetid://119216709665047",
	},
	["Wolf"] = {
		MoneyPerSecond = 150,
		HatchesFrom = "Wolf Egg",
		Image = "rbxassetid://84573741346069",
	},

	--WetLands
	Goose = {
		MoneyPerSecond = 75,
		HatchesFrom = "Goose Egg",
		Image = "rbxassetid://81538692660376",
	},
	["Bombardino Crocodilo"] = {
		MoneyPerSecond = 100,
		HatchesFrom = "Bombardino Crocodilo Egg",
		Image = "rbxassetid://115836725179101",
	},
	["Bombombini Gusini"] = {
		MoneyPerSecond = 130,
		HatchesFrom = "Bombombini Gusini Egg",
		Image = "rbxassetid://105070264203710",
	},
	["Ruota Rana"] = {
		MoneyPerSecond = 160,
		HatchesFrom = "Ruota Rana Egg",
		Image = "rbxassetid://112804643962007",
	},
	["Turtle"] = {
		MoneyPerSecond = 200,
		HatchesFrom = "Turtle Egg",
		Image = "rbxassetid://77896801689258",
	},
	["Frog"] = {
		MoneyPerSecond = 300,
		HatchesFrom = "Frog Egg",
		Image = "rbxassetid://102958959746423",
	},

	--SandLands
	Camel = {
		MoneyPerSecond = 200,
		HatchesFrom = "Camel Egg",
		Image = "rbxassetid://127213290198795",
	},
	Elephant = {
		MoneyPerSecond = 300,
		HatchesFrom = "Elephant Egg",
		Image = "rbxassetid://91926676744621",
	},

	["Fragilo Camilo"] = {
		MoneyPerSecond = 400,
		HatchesFrom = "Fragilo Camilo Egg",
		Image = "rbxassetid://128948529659427",
	},
	["Spider"] = {
		MoneyPerSecond = 500,
		HatchesFrom = "Spider Egg",
		Image = "rbxassetid://111495451652785",
	},
	["Lirili Larila"] = {
		MoneyPerSecond = 600,
		HatchesFrom = "Lirili Larila Egg",
		Image = "rbxassetid://94784182967894",
	},
	Scorpion = {
		MoneyPerSecond = 1_000,
		HatchesFrom = "Scorpion Egg",
		Image = "rbxassetid://117538563028814",
	},

	--WildWoods
	Tiger = {
		MoneyPerSecond = 20_000,
		HatchesFrom = "Tiger Egg",
		Image = "rbxassetid://111085165570615",
	},
	["Orangutini Ananasini"] = {
		MoneyPerSecond = 1250,
		HatchesFrom = "Orangutini Ananasini Egg",
		Image = "rbxassetid://109207281389294",
	},
	["Udin Din Din Dun"] = {
		MoneyPerSecond = 1500,
		HatchesFrom = "Udin Din Din Dun Egg",
		Image = "rbxassetid://93280175698088",
	},
	["Pandaccini Bananini"] = {
		MoneyPerSecond = 2000,
		HatchesFrom = "Pandaccini Bananini Egg",
		Image = "rbxassetid://85092789495495",
	},
	["Chimpanzini Bananini"] = {
		MoneyPerSecond = 2500,
		HatchesFrom = "Chimpanzini Bananini Egg",
		Image = "rbxassetid://76826047905691",
	},
	["Big Foot"] = {
		MoneyPerSecond = 3000,
		HatchesFrom = "Big Foot Egg",
		Image = "rbxassetid://129733658519141",
	},

	--FrozenLands
	Yeti = {
		MoneyPerSecond = 35_000,
		HatchesFrom = "Yeti Egg",
		Image = "rbxassetid://75449331235760",
	},
	["Frozen Tiger"] = {
		MoneyPerSecond = 5000,
		HatchesFrom = "Frozen Tiger Egg",
		Image = "rbxassetid://70894284061600",
	},
	["Polar Bear"] = {
		MoneyPerSecond = 6000,
		HatchesFrom = "Polar Bear Egg",
		Image = "rbxassetid://124354704471847",
	},
	["Penguin"] = {
		MoneyPerSecond = 7000,
		HatchesFrom = "Penguin Egg",
		Image = "rbxassetid://86774216290309",
	},
	["Frozen Scorpion"] = {
		MoneyPerSecond = 7500,
		HatchesFrom = "Frozen Scorpion Egg",
		Image = "rbxassetid://124159064004322",
	},
	["Mammoth"] = {
		MoneyPerSecond = 8000,
		HatchesFrom = "Mammoth Egg",
		Image = "rbxassetid://100738251651463",
	},

	--LavaLands
	["Lava Frog"] = {
		MoneyPerSecond = 12_000,
		HatchesFrom = "Lava Frog Egg",
		Image = "rbxassetid://106082372447894",
	},
	["Lava Tiger"] = {
		MoneyPerSecond = 14_000,
		HatchesFrom = "Lava Tiger Egg",
		Image = "rbxassetid://121834196012808",
	},
	["Lava Spider"] = {
		MoneyPerSecond = 17_000,
		HatchesFrom = "Lava Spider Egg",
		Image = "rbxassetid://73327777476447",
	},
	["Lava Scorpion"] = {
		MoneyPerSecond = 21_000,
		HatchesFrom = "Lava Scorpion Egg",
		Image = "rbxassetid://98685978669592",
	},
	["Lava Mammoth"] = {
		MoneyPerSecond = 25_000,
		HatchesFrom = "Lava Mammoth Egg",
		Image = "rbxassetid://101969369048339",
	},
	["Lava Turtle"] = {
		MoneyPerSecond = 50_000,
		HatchesFrom = "Lava Turtle Egg",
		Image = "rbxassetid://72397733862272",
	},

	--OceanDepths 
	["PufferFish"] = {
		MoneyPerSecond = 32_000,
		HatchesFrom = "PufferFish Egg",
		Image = "rbxassetid://94909889668550",
	},
	["Trippi Troppie"] = {
		MoneyPerSecond = 37_000,
		HatchesFrom = "Trippi Troppie Egg",
		Image = "rbxassetid://124864347129779",
	},
	["Bananita Dolphinita"] = {
		MoneyPerSecond = 44_000,
		HatchesFrom = "Bananita Dolphinita Egg",
		Image = "rbxassetid://70399528718018",
	},
	["Tralalero Tralala"] = {
		MoneyPerSecond = 55_000,
		HatchesFrom = "Tralalero Tralala Egg",
		Image = "rbxassetid://87027622531974",
	},
	["MantaRay"] = {
		MoneyPerSecond = 66_000,
		HatchesFrom = "MantaRay Egg",
		Image = "rbxassetid://140390660535394",
	},
	["Kraken"] = {
		MoneyPerSecond = 250_000,
		HatchesFrom = "Kraken Egg",
		Image = "rbxassetid://136255739772405",
	},

	--AncientLands
	["Dodo"] = {
		MoneyPerSecond = 82_000,
		HatchesFrom = "Dodo Egg",
		Image = "rbxassetid://105047309248728",
	},
	["Nuclearo Dinossauro"] = {
		MoneyPerSecond = 96_000,
		HatchesFrom = "Nuclearo Dinossauro Egg",
		Image = "rbxassetid://130055527627897",
	},
	["Pterodactyl"] = {
		MoneyPerSecond = 115_000,
		HatchesFrom = "Pterodactyl Egg",
		Image = "rbxassetid://73296123570424",
	},
	["Stegosaurus"] = {
		MoneyPerSecond = 140_000,
		HatchesFrom = "Stegosaurus Egg",
		Image = "rbxassetid://87355976277581",
	},
	["Triceratops"] = {
		MoneyPerSecond = 170_000,
		HatchesFrom = "Triceratops Egg",
		Image = "rbxassetid://111380180638501",
	},
	["T-Rex"] = {
		MoneyPerSecond = 340_000,
		HatchesFrom = "T-Rex Egg",
		Image = "rbxassetid://71112767985698",
	},

	--CosmicLands
	["Meteor Axolotl"] = {
		MoneyPerSecond = 90_000,
		HatchesFrom = "Meteor Axolotl Egg",
		Image = "rbxassetid://140041638644777",
	},
	["Nebula Owl"] = {
		MoneyPerSecond = 100_000,
		HatchesFrom = "Nebula Owl Egg",
		Image = "rbxassetid://128461489432493",
	},
	["Moon Rabbit"] = {
		MoneyPerSecond = 125_000,
		HatchesFrom = "Moon Rabbit Egg",
		Image = "rbxassetid://115368308299747",
	},
	["Comet Fox"] = {
		MoneyPerSecond = 140_000,
		HatchesFrom = "Comet Fox Egg",
		Image = "rbxassetid://118400337805841",
	},
	["Star Whale"] = {
		MoneyPerSecond = 200_000,
		HatchesFrom = "Star Whale Egg",
		Image = "rbxassetid://83086868901510",
	},
	["Saturn Turtle"] = {
		MoneyPerSecond = 500_000,
		HatchesFrom = "Saturn Turtle Egg",
		Image = "rbxassetid://84930764486411",
	},

	--CherryBlossom
	["Spring Hedgehog"] = {
		MoneyPerSecond = 100_000,
		HatchesFrom = "Spring Hedgehog Egg",
		Image = "rbxassetid://123148493207758",
	},
	["Cherry Crane"] = {
		MoneyPerSecond = 120_000,
		HatchesFrom = "Cherry Crane Egg",
		Image = "rbxassetid://101916969110476",
	},
	["Petal Moth"] = {
		MoneyPerSecond = 150_000,
		HatchesFrom = "Petal Moth Egg",
		Image = "rbxassetid://73430533822014",
	},
	["Sakura Red Panda"] = {
		MoneyPerSecond = 180_000,
		HatchesFrom = "Sakura Red Panda Egg",
		Image = "rbxassetid://120648945350756",
	},
	["Blossom Deer"] = {
		MoneyPerSecond = 250_000,
		HatchesFrom = "Blossom Deer Egg",
		Image = "rbxassetid://83337106169312",
	},
	["Sakura Kitsune"] = {
		MoneyPerSecond = 500_000,
		HatchesFrom = "Sakura Kitsune Egg",
		Image = "rbxassetid://113080701977815",
	},

	--Enchanted Mushroom Forest
	["Mushroom Snail"] = {
		MoneyPerSecond = 120_000,
		HatchesFrom = "Mushroom Snail Egg",
		Image = "rbxassetid://123740458433481",
	},
	["GlowCap Frog"] = {
		MoneyPerSecond = 150_000,
		HatchesFrom = "GlowCap Frog Egg",
		Image = "rbxassetid://112866431497000",
	},
	["Spore Beetle"] = {
		MoneyPerSecond = 180_000,
		HatchesFrom = "Spore Beetle Egg",
		Image = "rbxassetid://102295379222779",
	},
	["Bluecap Salamander"] = {
		MoneyPerSecond = 220_000,
		HatchesFrom = "Bluecap Salamander Egg",
		Image = "rbxassetid://92661329626114",
	},
	["Mushroom Bat"] = {
		MoneyPerSecond = 300_000,
		HatchesFrom = "Mushroom Bat Egg",
		Image = "rbxassetid://106927704766690",
	},
	["Mushroom Golem"] = {
		MoneyPerSecond = 600_000,
		HatchesFrom = "Mushroom Golem Egg",
		Image = "rbxassetid://115834256925878",
	},

	--Stormpeak Highlands
	["Storm Eagle"] = {
		MoneyPerSecond = 150_000,
		HatchesFrom = "Storm Eagle Egg",
		Image = "rbxassetid://78946495152929",
	},
	["Thunder Deer"] = {
		MoneyPerSecond = 185_000,
		HatchesFrom = "Thunder Deer Egg",
		Image = "rbxassetid://134314426695534",
	},
	["Lightining Lizard"] = {
		MoneyPerSecond = 220_000,
		HatchesFrom = "Lightining Lizard Egg",
		Image = "rbxassetid://84594785891966",
	},
	["Thunder Bear"] = {
		MoneyPerSecond = 270_000,
		HatchesFrom = "Thunder Bear Egg",
		Image = "rbxassetid://118803615806822",
	},
	["Cloud Lynx"] = {
		MoneyPerSecond = 380_000,
		HatchesFrom = "Cloud Lynx Egg",
		Image = "rbxassetid://91138023737514",
	},
	["Storm Griffin"] = {
		MoneyPerSecond = 750_000,
		HatchesFrom = "Storm Griffin Egg",
		Image = "rbxassetid://136588677789766",
	},
}

-- Reverse lookup built once: which pet a given egg name hatches into.
AnimalsConfig.PetForEgg = {}
for animalName, data in AnimalsConfig.Pets do
	AnimalsConfig.PetForEgg[data.HatchesFrom] = animalName
end
-- Derived, not stored - the egg a pet HatchesFrom already carries a Rarity
-- (EggsConfig.Eggs), so this is the single source of truth instead of a
-- second, hand-synced Rarity field on the pet itself. Used by AnimalIndex to
-- pick which rarity-specific card/stat template to use for an animal.
function AnimalsConfig.GetRarity(animalName: string): string?
	local petConfig = AnimalsConfig.Pets[animalName]
	local eggConfig = petConfig and EggsConfig.Eggs[petConfig.HatchesFrom]
	return eggConfig and eggConfig.Rarity
end

function AnimalsConfig.GetMoneyPerSecond(animalName: string): number
	local petConfig = AnimalsConfig.Pets[animalName]
	return petConfig and petConfig.MoneyPerSecond
end

-- Spawned animal's uniform scale = (egg's footprint radius / animal
-- template's own footprint radius) * SCALE_MULTIPLIER - keeps its bounding
-- box close to the egg's at the moment it hatches. 1 = exact parity.
AnimalsConfig.SCALE_MULTIPLIER = 1

-- Wandering: how often (and how quickly) an idle base animal picks a new
-- spot inside its base and walks there. Wander bounds themselves are derived
-- from the base's own bounding box at pick time (see AnimalsService.PickWanderTarget),
-- not a fixed radius here - a bigger/upgraded base naturally gives more room
-- to roam.
AnimalsConfig.WANDER_MAX_ATTEMPTS = 10 -- ground-snap retries per wander target pick
AnimalsConfig.WANDER_INTERVAL_MIN = 2
AnimalsConfig.WANDER_INTERVAL_MAX = 5
AnimalsConfig.WALK_SPEED = 8
AnimalsConfig.THINK_INTERVAL = 0.5
AnimalsConfig.LOCOMOTION_STEP = 0.2
AnimalsConfig.REPATH_DISTANCE = 4
AnimalsConfig.ARRIVE_EPSILON = 1.5

-- Happy state: right after an animal is placed into the base (click-placed or
-- equipped from the EquipAnimals UI - not on rejoin or after a ride), it runs
-- laps around its owner, hopping the whole way, with a speech bubble over its
-- head, then goes back to wandering. Only starts if the owner is in the base;
-- if they walk out mid-lap it keeps circling the last spot they stood in the
-- base instead of following them out.
AnimalsConfig.HAPPY_DURATION = 5
AnimalsConfig.HAPPY_RUN_SPEED = 22
-- Studs between the owner and the animal's edge - the animal's own half-width
-- is added on top, so a big animal's lap doesn't clip through the player.
AnimalsConfig.HAPPY_CIRCLE_RADIUS = 5
-- How far around the circle (degrees) each steering target is aimed. Larger
-- keeps the animal from catching its target between locomotion steps; the
-- steering compensates so the lap still holds HAPPY_CIRCLE_RADIUS.
AnimalsConfig.HAPPY_LEAD_ANGLE = 60
-- Jump strength while happy - hops on every landing. The template's own
-- JumpPower comes back once the happy state ends.
AnimalsConfig.HAPPY_JUMP_POWER = 30
-- One is picked at random per happy animal.
AnimalsConfig.HAPPY_TEXTS = { "Mama!", "Pappa!" }
-- Speech bubble size relative to the StatsGui billboard it sits above (which
-- itself scales with the animal), so it reads the same on every animal size.
AnimalsConfig.HAPPY_BUBBLE_WIDTH_RATIO = 0.65
AnimalsConfig.HAPPY_BUBBLE_HEIGHT_RATIO = 0.45

-- The hatched animal spins in place for SPIN_TIME seconds before flying to its
-- owner. The spin is driven per frame on each client from the server's start
-- time (HatchShowcaseController), so it can turn any number of times.
AnimalsConfig.SHOWCASE_SPIN_TIME = 3
AnimalsConfig.SHOWCASE_SPIN_SPEED = 360 -- degrees per second
-- World-space offset applied to the egg's own center (ExplodeEgg's `center`)
-- to get where the pet actually appears/spins during the showcase - e.g. a
-- positive Y here lifts it higher above where the egg was.
AnimalsConfig.SHOWCASE_SPIN_POSITION_OFFSET = Vector3.new(0, 0, 0)
AnimalsConfig.SHOWCASE_ARC_PEAK_HEIGHT = 5
AnimalsConfig.SHOWCASE_FLIGHT_TIME = 0.6
AnimalsConfig.SHOWCASE_TARGET_OFFSET = Vector3.new(0, 2, 0) -- roughly torso height, in front of the player - same idea as EggsConfig.CARRY_OFFSET
AnimalsConfig.SHOWCASE_TRAIL_LIFETIME = 0.35
AnimalsConfig.SHOWCASE_HIGHLIGHT_FILL_TRANSPARENCY = 0.5
AnimalsConfig.SHOWCASE_HIGHLIGHT_OUTLINE_TRANSPARENCY = 0

AnimalsConfig.MONEY_POPUP_LIFETIME = 1 -- seconds the "+$X" popup stays visible before it's destroyed
AnimalsConfig.MONEY_POPUP_RISE_HEIGHT = 9 -- studs it drifts upward (added to the template's own StudsOffset) while fading

return AnimalsConfig
