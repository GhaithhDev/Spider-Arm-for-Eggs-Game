return {
	-- Egg Guards: each guard species has its own pair, keyed as
	-- "<GuardName>Idle"/"<GuardName>Walk", where <GuardName> matches the
	-- template's name under ReplicatedStorage.Shared.Assets.EggGuard (and the
	-- spawn point's Name in workspace.Functional.EggGuardsSpawnPositions).
	-- Add one pair per guard species the same way. TODO: replace with real ids.
	
	--Guard animals
	ChickenSleep = "rbxassetid://123805411962115",
	ChickenRun = "rbxassetid://127346686508387",
	ChickenWalk = "rbxassetid://89314794293205",
	ChickenWakeup = "rbxassetid://98794031033780",

	GooseSleep = "rbxassetid://132507461742914",
	GooseRun = "rbxassetid://97311932099911",
	GooseWalk = "rbxassetid://92562249533167",
	GooseWakeup = "rbxassetid://80611330529724",

	ScorpionSleep = "rbxassetid://76653541607925",
	ScorpionRun = "rbxassetid://127045807381593",
	ScorpionWalk = "rbxassetid://126679924517905",
	ScorpionWakeup = "rbxassetid://137100289381571",

	TigerSleep = "rbxassetid://133622648465689",
	TigerWalk = "rbxassetid://131736577635272",
	TigerRun = "rbxassetid://131736577635272",
	TigerWakeup = "rbxassetid://80803788413090",

	YetiSleep = "rbxassetid://112106601156118",
	YetiWakeup = "rbxassetid://123727758699322",
	YetiWalk = "rbxassetid://103228858799786",
	YetiRun = "rbxassetid://79776862736848",

	

	["Lava TurtleSleep"] = "rbxassetid://133444673612194",
	["Lava TurtleWakeup"] = "rbxassetid://130102214357890",
	["Lava TurtleWalk"] = "rbxassetid://125034382972428",
	["Lava TurtleRun"] = "rbxassetid://85394999503769",

	--Normal animals

	-- GreenFields
	WolfWalk = "rbxassetid://120142087823150",
	["Pipi AvocadoWalk"] = "rbxassetid://113433975814641",
	["Pipi KiwiWalk"] = "rbxassetid://93400621550163",
	CapyBaraWalk = "rbxassetid://135219569466649",
	["RaccoonWalk"] = "rbxassetid://71987746823979",

	-- WetLands
	["Bombardino CrocodiloWalk"] = "rbxassetid://140378531289973",
	["Bombombini GusiniWalk"] = "rbxassetid://93863529886366",
	["Ruota RanaWalk"] = "rbxassetid://96811320702020",
	["TurtleWalk"] = "rbxassetid://125034382972428",
	["FrogWalk"] = "rbxassetid://139061236029206",

	-- SandLands
	["CamelWalk"] = "rbxassetid://76686459484076",
	["ElephantWalk"] = "rbxassetid://114442863082551",
	["Fragilo CamiloWalk"] = "rbxassetid://99741069017933",
	["SpiderWalk"] = "rbxassetid://113695642146592",
	["Lirili LarilaWalk"] = "rbxassetid://129439324784784",

	-- WildWoods
	["Orangutini AnanasiniWalk"] = "rbxassetid://97088899982760",
	["Udin Din Din DunWalk"] = "rbxassetid://133050515648845",
	["Pandaccini BananiniWalk"] = "rbxassetid://100851853494708",
	["Chimpanzini BananiniWalk"] = "rbxassetid://71865739413780",
	["Big FootWalk"] = "rbxassetid://103228858799786",

	-- FrozenLands
	["Frozen TigerWalk"] = "rbxassetid://131736577635272",
	["Polar BearWalk"] = "rbxassetid://102810437137350",
	["PenguinWalk"] = "rbxassetid://75391820875463",
	["Frozen ScorpionWalk"] = "rbxassetid://126679924517905",
	["MammothWalk"] = "rbxassetid://132536998177118",

	-- LavaLands
	["Lava FrogWalk"] = "rbxassetid://139061236029206",
	["Lava TigerWalk"] = "rbxassetid://131736577635272",
	["Lava SpiderWalk"] = "rbxassetid://113695642146592",
	["Lava ScorpionWalk"] = "rbxassetid://126679924517905",
	["Lava MammothWalk"] = "rbxassetid://132536998177118",

	--OceanLands
	["PufferFishWalk"] = "rbxassetid://82466195133437",
	["Trippi TroppieWalk"] = "rbxassetid://112874682432955",
	["Bananita DolphinitaWalk"] = "rbxassetid://95302833548887",
	["Tralalero TralalaWalk"] = "rbxassetid://78810466822487",
	["MantaRayWalk"] = "rbxassetid://130602678723017",
	["KrakenWalk"] = "rbxassetid://87306538755114",
	["KrakenRun"] = "rbxassetid://127045765014987",
	["KrakenSleep"] = "rbxassetid://71472416338574",
	["KrakenWakeup"] = "rbxassetid://86971885621270",

	--AncientLands
	["DodoWalk"] = "rbxassetid://80399196900145",
	["Nuclearo DinossauroWalk"] = "rbxassetid://73541012423259",
	["PterodactylWalk"] = "rbxassetid://131766478761112",
	["StegosaurusWalk"] = "rbxassetid://118127086922715",
	["TriceratopsWalk"] = "rbxassetid://73323356439553",
	["T-RexWalk"] = "rbxassetid://82810469463644",
	["T-RexRun"] = "rbxassetid://124848199457737",
	["T-RexSleep"] = "rbxassetid://135628195496590",
	["T-RexWakeup"] = "rbxassetid://136460691300675",
	
	--CosmicLands
	["Meteor AxolotlWalk"] = "rbxassetid://105826353177391",
	["Nebula OwlWalk"] = "rbxassetid://92826904895954",
	["Moon RabbitWalk"] = "rbxassetid://79258459180577",
	["Comet FoxWalk"] = "rbxassetid://122223350262119",
	["Star WhaleWalk"] = "rbxassetid://133875270055988",
	["Saturn TurtleWalk"] = "rbxassetid://110604300790574",
	["Saturn TurtleRun"] = "rbxassetid://132603017307602",
	["Saturn TurtleSleep"] = "rbxassetid://90953337773463",
	["Saturn TurtleWakeup"] = "rbxassetid://119331562559857",

	--CherryBlossom
	["Spring HedgehogWalk"] = "rbxassetid://102067113524727",
	["Cherry CraneWalk"] = "rbxassetid://109819584211787",
	["Petal MothWalk"] = "rbxassetid://127245429340295",
	["Sakura Red PandaWalk"] = "rbxassetid://132064047967990",
	["Blossom DeerWalk"] = "rbxassetid://109272496873667",
	["Sakura KitsuneWalk"] = "rbxassetid://108227585147635",
	["Sakura KitsuneRun"] = "rbxassetid://106312645678566",
	["Sakura KitsuneSleep"] = "rbxassetid://106283564024998",
	["Sakura KitsuneWakeup"] = "rbxassetid://87938811306171",

	--Enchanted Mushroom Forest
	["Mushroom SnailWalk"] = "rbxassetid://135143556697366",
	["GlowCap FrogWalk"] = "rbxassetid://91873145106226",
	["Spore BeetleWalk"] = "rbxassetid://86458487356339",
	["Bluecap SalamanderWalk"] = "rbxassetid://116367416409851",
	["Mushroom BatWalk"] = "rbxassetid://135779798057066",
	["Mushroom GolemWalk"] = "rbxassetid://131375944890501",
	["Mushroom GolemRun"] = "rbxassetid://99708681625004",
	["Mushroom GolemSleep"] = "rbxassetid://91263396762194",
	["Mushroom GolemWakeup"] = "rbxassetid://105760955293046",

	--Stormpeak Highlands
	["Storm EagleWalk"] = "rbxassetid://88311499496956",
	["Thunder DeerWalk"] = "rbxassetid://83832986806757",
	["Lightining LizardWalk"] = "rbxassetid://108710425808070",
	["Thunder BearWalk"] = "rbxassetid://74590337774638",
	["Cloud LynxWalk"] = "rbxassetid://73056357642567",
	["Storm GriffinWalk"] = "rbxassetid://117915435210016",
	["Storm GriffinRun"] = "rbxassetid://72429748509615",
	["Storm GriffinSleep"] = "rbxassetid://97225805861191",
	["Storm GriffinWakeup"] = "rbxassetid://81814448936663",

	--Other animations
	Carry = "rbxassetid://140504368597624",
	BatSwing = "rbxassetid://86249763798042",

	-- Rider pose while mounted.
	RiderSitR15 = "rbxassetid://113419599338742",
	RiderSitR6 = "rbxassetid://178130996",
}
