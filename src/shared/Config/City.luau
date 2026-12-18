--!strict
-- The city (DESIGN.md §3, §4): the district, your three businesses and their prices, Rep over time.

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
	PercentBeforeBoss = 90, -- "N % yours": all places at level 10 = 90 %, beating Frank = 100 %
	BossIncomeBonus = 0.25, -- beat Frank: all income +25 % forever
	-- The next area, teased at the end of the boss scene (DESIGN.md §9): a harbor behind the
	-- skyline on the far side of the district (world x, z of the pier's middle)
	Harbor = { x = 0, z = 196 },
	BossSceneFallback = 25, -- seconds: the server tips Frank's signs over even if the client never says

	-- The district (DESIGN.md §3): a square in the middle, a ring road around it and one block per
	-- player on the outside, two on each side, all facing the square. Built by the server.
	District = {
		Plots = 8, -- one per player (a server has 8 players)
		PlazaHalf = 70, -- the square in the middle is 140 x 140
		RoadWidth = 20,
		SidewalkWidth = 8,
		PlotWidth = 96, -- along the street
		PlotDepth = 44, -- away from the street
		-- Inside a block: x across (from the plaza looking at it: negative = left), z inwards
		-- from the sidewalk. Lots are centred at x with width w.
		Lots = {
			HotDog = { x = -37, w = 20 },
			Hideout = { x = -14, w = 22 },
			Laundry = { x = 10, w = 22 },
			Arcade = { x = 35, w = 24 },
		} :: { [string]: { x: number, w: number } },
		VanSpot = { x = -14, z = -12 }, -- in the lane by the curb, cab to the right
		Spawn = { x = -4, z = -4 }, -- on the sidewalk next to the van
		VanZone = { 5, 4, 6 }, -- walk into this box behind the van's back doors to start a heist
		ShopRange = 16, -- the buy card shows up this close to a lot's front
	},
	-- The look of a business changes at these levels (bigger building, more signs, more customers)
	LookLevels = { 1, 4, 7, 10 },
	IncomeTickSeconds = 1, -- the server adds income this often
	BillSeconds = 5, -- bills fly from each business to your cash this often (only a visual)
	-- First ten minutes (DESIGN.md §5): a brand-new player is in the bank this many seconds after
	-- joining. Tutorial steps in the city: 1 = saw the "whole city" fly-over.
	FirstHeistDelay = 2,
	TutorialSteps = 1,
	GoalArrowSeconds = 8, -- tapping the goal line shows an arrow over the goal this long
	WalkSpeed = 16,
	JumpHeight = 7.2, -- Roblox default, restored after a heist (no jumping during heists)
}

return City
