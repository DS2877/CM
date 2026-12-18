--!strict
-- Loot sizes and kinds (DESIGN.md §4 "Byten"). Value is a share of the heist value K.
-- `parts` describe how the item looks, built from blocks (studs, relative to the item's base).

export type Size = { slots: number, share: number }

export type PartSpec = {
	size: { number }, -- x, y, z
	offset: { number }?, -- x, y, z from the base center (y = bottom of the part when omitted)
	color: { number },
	material: string?, -- Enum.Material name
	shape: string?, -- "Ball" | "Cylinder" | "Wedge"
}

export type Kind = {
	name: string,
	size: string, -- key in Sizes
	parts: { PartSpec },
	glow: boolean?,
	icon: string?, -- dream loot: emoji in the trophy room
}

local Sizes: { [string]: Size } = {
	Small = { slots = 1, share = 0.04 },
	Medium = { slots = 2, share = 0.09 },
	Large3 = { slots = 3, share = 0.15 },
	Large4 = { slots = 4, share = 0.22 },
	Dream = { slots = 3, share = 0.35 },
	Pig = { slots = 5, share = 0.40 },
	HotDog = { slots = 1, share = 0.01 }, -- Frank's night: lies around the shop, Frank stops to eat it
	Boss = { slots = 6, share = 0.5 }, -- Frank's Golden Hot Dog (replaces the vault's dream loot)
}

local GOLD = { 255, 200, 50 }

local Kinds: { [string]: Kind } = {
	-- Small (1 slot)
	Watch = {
		name = "Fancy Watch",
		size = "Small",
		parts = { { size = { 1.4, 0.4, 1.4 }, color = GOLD, material = "Metal", shape = "Cylinder" } },
	},
	Toaster = {
		name = "Toaster",
		size = "Small",
		parts = {
			{ size = { 1.6, 1.1, 1 }, color = { 200, 205, 215 }, material = "Metal" },
			{ size = { 0.9, 0.3, 0.15 }, offset = { 0, 1.1, 0 }, color = { 160, 110, 60 } },
		},
	},
	Ring = {
		name = "Diamond Ring",
		size = "Small",
		parts = {
			{ size = { 1, 0.3, 1 }, color = GOLD, material = "Metal", shape = "Cylinder" },
			{
				size = { 0.6, 0.6, 0.6 },
				offset = { 0, 0.3, 0 },
				color = { 180, 240, 255 },
				material = "Glass",
			},
		},
	},
	Teapot = {
		name = "Silver Teapot",
		size = "Small",
		parts = {
			{ size = { 1.3, 1.1, 1.3 }, color = { 215, 215, 225 }, material = "Metal", shape = "Ball" },
			{
				size = { 0.8, 0.25, 0.25 },
				offset = { 0.8, 0.5, 0 },
				color = { 215, 215, 225 },
				material = "Metal",
			},
		},
	},
	Camera = {
		name = "Old Camera",
		size = "Small",
		parts = {
			{ size = { 1.5, 1, 0.9 }, color = { 50, 50, 55 } },
			{
				size = { 0.7, 0.7, 0.5 },
				offset = { 0, 0.15, -0.6 },
				color = { 90, 90, 100 },
				shape = "Cylinder",
			},
		},
	},
	-- Medium (2 slots)
	Guitar = {
		name = "Guitar",
		size = "Medium",
		parts = {
			{ size = { 1.8, 1.4, 0.6 }, color = { 200, 110, 40 } },
			{ size = { 0.4, 1.8, 0.3 }, offset = { 0, 1.4, 0 }, color = { 90, 55, 30 } },
		},
	},
	TV = {
		name = "Retro TV",
		size = "Medium",
		parts = {
			{ size = { 2.4, 1.8, 1.6 }, color = { 120, 80, 50 } },
			{
				size = { 1.8, 1.3, 0.1 },
				offset = { 0, 0.25, -0.82 },
				color = { 60, 90, 110 },
				material = "Glass",
			},
		},
	},
	Lamp = {
		name = "Lava Lamp",
		size = "Medium",
		parts = {
			{ size = { 1, 0.5, 1 }, color = { 60, 60, 70 }, shape = "Cylinder" },
			{
				size = { 0.9, 1.9, 0.9 },
				offset = { 0, 0.5, 0 },
				color = { 255, 90, 160 },
				material = "Glass",
			},
		},
	},
	Trumpet = {
		name = "Golden Trumpet",
		size = "Medium",
		parts = {
			{ size = { 2.2, 0.5, 0.5 }, color = GOLD, material = "Metal" },
			{
				size = { 0.9, 0.9, 0.9 },
				offset = { 1.1, 0, 0 },
				color = GOLD,
				material = "Metal",
				shape = "Ball",
			},
		},
	},
	-- Large (3 slots)
	Statue = {
		name = "Marble Statue",
		size = "Large3",
		parts = {
			{ size = { 1.8, 0.6, 1.8 }, color = { 230, 228, 220 }, material = "Marble" },
			{ size = { 1, 2.2, 1 }, offset = { 0, 0.6, 0 }, color = { 240, 238, 230 }, material = "Marble" },
			{
				size = { 1, 1, 1 },
				offset = { 0, 2.8, 0 },
				color = { 240, 238, 230 },
				material = "Marble",
				shape = "Ball",
			},
		},
	},
	GolfSet = {
		name = "Golf Set",
		size = "Large3",
		parts = {
			{ size = { 1.3, 3, 1.3 }, color = { 30, 110, 70 }, shape = "Cylinder" },
			{ size = { 0.3, 1, 0.3 }, offset = { 0.3, 3, 0 }, color = { 200, 200, 210 }, material = "Metal" },
			{
				size = { 0.3, 1.2, 0.3 },
				offset = { -0.3, 3, 0.2 },
				color = { 200, 200, 210 },
				material = "Metal",
			},
		},
	},
	-- Large (4 slots)
	Jukebox = {
		name = "Jukebox",
		size = "Large4",
		parts = {
			{ size = { 2.6, 3.4, 1.8 }, color = { 190, 40, 60 } },
			{
				size = { 2, 1.4, 0.1 },
				offset = { 0, 1.6, -0.92 },
				color = { 255, 210, 90 },
				material = "Neon",
			},
		},
	},
	Safe = {
		name = "Mini Safe",
		size = "Large4",
		parts = {
			{ size = { 2.6, 2.6, 2.4 }, color = { 70, 75, 85 }, material = "Metal" },
			{
				size = { 0.8, 0.8, 0.2 },
				offset = { 0.4, 0.9, -1.25 },
				color = GOLD,
				material = "Metal",
				shape = "Cylinder",
			},
		},
	},
	-- The golden pig (5 slots), only in the vault
	GoldenPig = {
		name = "Golden Pig",
		size = "Pig",
		glow = true,
		parts = {
			{ size = { 3, 2.4, 2.2 }, color = GOLD, material = "Metal", shape = "Ball" },
			{
				size = { 0.9, 0.9, 0.6 },
				offset = { 0, 0.8, -1.2 },
				color = { 255, 180, 60 },
				material = "Metal",
			},
		},
	},
	-- Frank's night (DESIGN.md §5 "Bossen")
	HotDog = {
		name = "Hot Dog",
		size = "HotDog",
		parts = {
			{ size = { 1.8, 0.5, 0.8 }, color = { 245, 190, 110 } },
			{
				size = { 2.2, 0.45, 0.45 },
				offset = { 0, 0.35, 0 },
				color = { 225, 80, 60 },
				shape = "Cylinder",
			},
			{ size = { 1.6, 0.12, 0.2 }, offset = { 0, 0.6, 0 }, color = { 255, 215, 40 } },
		},
	},
	GoldenHotDog = {
		name = "Golden Hot Dog",
		size = "Boss",
		glow = true,
		parts = {
			{ size = { 4.2, 1.1, 1.8 }, color = GOLD, material = "Metal" },
			{
				size = { 5, 1, 1 },
				offset = { 0, 0.8, 0 },
				color = { 255, 150, 60 },
				material = "Metal",
				shape = "Cylinder",
			},
			{
				size = { 3.6, 0.25, 0.35 },
				offset = { 0, 1.35, 0 },
				color = { 255, 240, 120 },
				material = "Metal",
			},
		},
	},
}

-- Dream loot: one unique glowing item per heist (3 slots). First of each kind goes to the trophy room (M5).
local DreamNames = {
	GoldenToilet = "Golden Toilet",
	HauntedGnome = "Haunted Gnome",
	BiggestDonut = "World's Biggest Donut",
	SuspiciousDuck = "Suspicious Duck",
	RubberChicken = "Royal Rubber Chicken",
	MoonCheese = "Moon Cheese",
	DiscoSkull = "Disco Skull",
	InvisiblePainting = "Invisible Painting",
	SecretRecipe = "Grandma's Secret Recipe",
	AngryCactus = "Angry Cactus",
	DiamondPlunger = "Diamond Plunger",
	LastSock = "The Last Sock",
}
local DreamColors: { [string]: { number } } = {
	GoldenToilet = GOLD,
	HauntedGnome = { 150, 255, 200 },
	BiggestDonut = { 255, 150, 200 },
	SuspiciousDuck = { 255, 230, 60 },
	RubberChicken = { 255, 200, 80 },
	MoonCheese = { 240, 240, 170 },
	DiscoSkull = { 210, 170, 255 },
	InvisiblePainting = { 220, 240, 255 },
	SecretRecipe = { 255, 240, 210 },
	AngryCactus = { 90, 220, 90 },
	DiamondPlunger = { 170, 240, 255 },
	LastSock = { 255, 120, 120 },
}
local DreamIcons = {
	GoldenToilet = "🚽",
	HauntedGnome = "👻",
	BiggestDonut = "🍩",
	SuspiciousDuck = "🦆",
	RubberChicken = "🐔",
	MoonCheese = "🧀",
	DiscoSkull = "💀",
	InvisiblePainting = "🖼️",
	SecretRecipe = "📜",
	AngryCactus = "🌵",
	DiamondPlunger = "💎",
	LastSock = "🧦",
}
local DreamOrder = {
	"GoldenToilet",
	"HauntedGnome",
	"BiggestDonut",
	"SuspiciousDuck",
	"RubberChicken",
	"MoonCheese",
	"DiscoSkull",
	"InvisiblePainting",
	"SecretRecipe",
	"AngryCactus",
	"DiamondPlunger",
	"LastSock",
}
for _, id in DreamOrder do
	Kinds[id] = {
		name = DreamNames[id],
		icon = DreamIcons[id],
		size = "Dream",
		glow = true,
		parts = {
			{ size = { 2.2, 2.4, 2.2 }, color = DreamColors[id], material = "Glass" },
			{
				size = { 1.2, 1.2, 1.2 },
				offset = { 0, 2.4, 0 },
				color = DreamColors[id],
				material = "Neon",
				shape = "Ball",
			},
		},
	}
end

-- Which kinds can be rolled for each size
local BySize: { [string]: { string } } = {
	Small = { "Watch", "Toaster", "Ring", "Teapot", "Camera" },
	Medium = { "Guitar", "TV", "Lamp", "Trumpet" },
	Large3 = { "Statue", "GolfSet" },
	Large4 = { "Jukebox", "Safe" },
	Dream = DreamOrder,
	Pig = { "GoldenPig" },
	HotDog = { "HotDog" },
	Boss = { "GoldenHotDog" },
}

return {
	Sizes = Sizes,
	Kinds = Kinds,
	BySize = BySize,
	DreamOrder = DreamOrder,
	StackHeightPerSlot = 0.9, -- how tall one carried slot is on your back (studs)
	ShowTagDistance = 11, -- floor items show their name/value tag this close (keeps the screen calm)
}
