--!strict
-- The city (DESIGN.md §3, §4). M0/M1: an empty street with your van. Businesses and their
-- numbers are here already because the heist value K and tools/simulate use them.

export type Business = {
	id: string,
	name: string,
	price: number, -- level 1
	incomePerLevel: number, -- $ per minute per level
	rep: number, -- Rep needed to buy
}

local City = {
	MaxLevel = 10,
	PriceGrowth = 1.55, -- each level costs 55 % more than the one before
	Businesses = {
		{ id = "HotDog", name = "Hot Dog Stand", price = 100, incomePerLevel = 6, rep = 0 },
		{ id = "Laundry", name = "Laundry", price = 900, incomePerLevel = 22, rep = 30 },
		{ id = "Arcade", name = "Arcade", price = 6000, incomePerLevel = 80, rep = 90 },
	} :: { Business },

	OfflineCapHours = 10, -- businesses earn full income for up to this long while you're away
	RepEveryMinutes = 15, -- +1 Rep this often, online and offline (same cap)
	CrewIncomeBonus = 0.25, -- simulation assumption: the crew adds ~25 % income

	BossRep = 150,
	BossLevel = 5, -- all three businesses at this level

	-- The street (M0): built by the server, shared by everyone
	Street = {
		Length = 220,
		RoadWidth = 24,
		SidewalkWidth = 10,
		BuildingDepth = 26,
	},
	VanSpot = { x = 0, z = 7.6 }, -- your van, parked at the north curb with the cab towards +x
	Spawn = { x = 6, z = 17 }, -- on the sidewalk in front of the hideout, looking at the van
	VanZone = { 5, 4, 6 }, -- walk into this box behind the van's back doors to start a heist
	WalkSpeed = 16,
	JumpHeight = 7.2, -- Roblox default, restored after a heist (no jumping during heists)
}

return City
