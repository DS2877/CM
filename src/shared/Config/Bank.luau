--!strict
-- The pawn shop (DESIGN.md §2 "Pantbanken"). Bank-local coordinates: x to the right, z inwards
-- from the street, origin in the street-side left corner. The client builds the bank from this
-- data; the server only uses it as data (walls, doors, loot spots).
-- The inside is drawn on a 72 x 56 grid below and scaled up by `Scale` at the bottom of this file
-- (more room to move). Door widths, heights and the street outside are not scaled.

export type Rect = { x1: number, x2: number, z1: number, z2: number }
export type Room = Rect & { id: string, color: { number }, label: string }
-- A wall line along x (fixed z) or along z (fixed x), with door gaps centred at `gaps`.
export type WallLine = { axis: "x" | "z", at: number, from: number, to: number, gaps: { number }? }
export type Door = {
	id: string,
	x: number,
	z: number,
	axis: "x" | "z", -- the wall the door sits in runs along this axis
	width: number,
	rooms: { string }, -- the two rooms it connects ("Street" = outside)
	kind: string?, -- "Window" for the office window
}
export type Spot = { x: number, z: number }

local Bank = {
	Scale = 1.5, -- the layout below is multiplied by this (x and z only)
	Width = 72,
	Depth = 56,
	WallHeight = 8, -- low walls and no roof: the camera looks in from above (jumping is off in heists)
	WallThickness = 1,
	DoorWidth = 6,
	WindowWidth = 4,

	Rooms = {
		{ id = "Shop", label = "SHOP", x1 = 0, x2 = 44, z1 = 0, z2 = 24, color = { 205, 180, 140 } },
		{ id = "Office", label = "OFFICE", x1 = 44, x2 = 72, z1 = 0, z2 = 24, color = { 150, 175, 200 } },
		{ id = "Hallway", label = "HALLWAY", x1 = 0, x2 = 72, z1 = 24, z2 = 32, color = { 170, 160, 150 } },
		{ id = "Storage", label = "STORAGE", x1 = 0, x2 = 44, z1 = 32, z2 = 56, color = { 160, 140, 115 } },
		{ id = "Vault", label = "VAULT", x1 = 44, x2 = 72, z1 = 32, z2 = 56, color = { 120, 125, 140 } },
	} :: { Room },

	Walls = {
		-- outside
		{ axis = "x", at = 0, from = 0, to = 72, gaps = { 22 } }, -- street side, front door
		{ axis = "x", at = 56, from = 0, to = 72 },
		{ axis = "z", at = 0, from = 0, to = 56, gaps = { 44 } }, -- back door
		{ axis = "z", at = 72, from = 0, to = 56, gaps = { 8 } }, -- office window
		-- inside
		{ axis = "x", at = 24, from = 0, to = 72, gaps = { 22, 58 } },
		{ axis = "x", at = 32, from = 0, to = 72, gaps = { 22, 58 } },
		{ axis = "z", at = 44, from = 0, to = 24 },
		{ axis = "z", at = 44, from = 32, to = 56 },
	} :: { WallLine },

	Doors = {
		{ id = "Front", x = 22, z = 0, axis = "x", width = 6, rooms = { "Street", "Shop" } },
		{ id = "ShopHall", x = 22, z = 24, axis = "x", width = 6, rooms = { "Shop", "Hallway" } },
		{ id = "HallStorage", x = 22, z = 32, axis = "x", width = 6, rooms = { "Hallway", "Storage" } },
		{ id = "OfficeHall", x = 58, z = 24, axis = "x", width = 6, rooms = { "Office", "Hallway" } },
		{ id = "HallVault", x = 58, z = 32, axis = "x", width = 6, rooms = { "Hallway", "Vault" } },
		{ id = "Back", x = 0, z = 44, axis = "z", width = 6, rooms = { "Street", "Storage" } },
		{
			id = "Window",
			x = 72,
			z = 8,
			axis = "z",
			width = 4,
			rooms = { "Street", "Office" },
			kind = "Window",
		},
	} :: { Door },

	-- The street in front (visual): sidewalk from z = 0 out to SidewalkZ, then the road
	SidewalkZ = -5,
	RoadWidth = 18,
	-- Where the van parks (along the curb, cab towards +x, it drives in from -x) and where you're
	-- thrown out to when caught
	-- (final coordinates: these are not scaled)
	Van = { x = 58, z = -9 },
	VanBack = { x = 49, z = -9 }, -- the open back doors (LOAD VAN / DRIVE! range is measured from here)
	Start = { x = 47, z = -9 }, -- you get out of the van here, behind it
	ThrownOut = { x = 12, z = -6.5 }, -- caught: you land here, in front of the dumpster
	Dumpster = { x = 12, z = -2.4 }, -- (visual) the bin you land in, against the shop wall

	-- Locked doors (DESIGN.md §2 "Lås"): hits needed to pick them. Doors not listed are open.
	-- The first heist ever has no locks. The window is never locked.
	Locks = { Front = 2, Back = 4, HallVault = 5 } :: { [string]: number },
	VaultDoor = "HallVault", -- the keycard opens this one at once
	Keycard = { x = 60, z = 14 }, -- on Sleepy Steve's desk

	-- Hiding spots: 2 in the hallway, 1 in shop, office and storage. kind is only for looks.
	HideSpots = {
		{ x = 2.5, z = 28, kind = "Locker", yaw = math.pi / 2 },
		{ x = 40, z = 30.5, kind = "Plant", yaw = math.pi },
		{ x = 39.5, z = 21.5, kind = "Box", yaw = math.pi },
		{ x = 69.5, z = 21.5, kind = "Locker", yaw = -math.pi / 2 },
		{ x = 40, z = 53, kind = "Box", yaw = math.pi },
	} :: { { x: number, z: number, kind: string, yaw: number } },

	-- Loot spots per room. More spots than items: each heist uses a random subset.
	Spots = {
		Shop = {
			{ x = 4, z = 4 },
			{ x = 10, z = 4 },
			{ x = 34, z = 4 },
			{ x = 40, z = 4 },
			{ x = 4, z = 11 },
			{ x = 10, z = 11 },
			{ x = 34, z = 11 },
			{ x = 40, z = 11 },
			{ x = 4, z = 19 },
			{ x = 10, z = 19 },
			{ x = 16, z = 20 },
			{ x = 28, z = 20 },
			{ x = 34, z = 19 },
			{ x = 40, z = 19 },
			{ x = 14, z = 8 },
			{ x = 30, z = 8 },
			{ x = 14, z = 15 },
			{ x = 30, z = 15 },
			{ x = 40, z = 15 },
			{ x = 4, z = 15 },
		},
		Office = {
			{ x = 48, z = 4 },
			{ x = 48, z = 20 },
			{ x = 54, z = 4 },
			{ x = 66, z = 4 },
			{ x = 68, z = 20 },
			{ x = 66, z = 13 },
			{ x = 50, z = 12 },
		},
		Storage = {
			{ x = 6, z = 36 },
			{ x = 14, z = 37 },
			{ x = 30, z = 37 },
			{ x = 38, z = 36 },
			{ x = 6, z = 52 },
			{ x = 14, z = 52 },
			{ x = 22, z = 52 },
			{ x = 30, z = 52 },
			{ x = 14, z = 44 },
			{ x = 30, z = 44 },
			{ x = 38, z = 44 },
			{ x = 8, z = 48 },
			{ x = 38, z = 52 },
		},
		Vault = {
			{ x = 48, z = 52 },
			{ x = 58, z = 52 },
			{ x = 66, z = 52 },
			{ x = 68, z = 44 },
			{ x = 48, z = 44 },
			{ x = 68, z = 37 },
			{ x = 48, z = 37 },
		},
	} :: { [string]: { Spot } },

	-- What each room holds. "Large" is a 3- or 4-slot item (50/50).
	Loot = {
		Shop = { Small = 10, Medium = 4 },
		Office = { Small = 3, Large = 1 },
		Storage = { Medium = 5, Large = 4 },
		Vault = { Pig = 1, Large = 3, Dream = 1 },
	} :: { [string]: { [string]: number } },
	DreamElsewhereChance = 0.2, -- the dream item is in Shop or Storage instead of the vault
	DreamElsewhereRooms = { "Shop", "Storage" },
	FirstHeistDreamKind = "GoldenToilet", -- the first heist: always a Golden Toilet ...
	FirstHeistDreamRoom = "Storage", -- ... in storage

	-- Decor (purely visual, client only). `kind` picks the look.
	Props = {
		{ kind = "Counter", x1 = 16, x2 = 28, z1 = 10, z2 = 13, height = 3.2, color = { 120, 80, 50 } },
		{ kind = "Shelf", x1 = 1, x2 = 2, z1 = 2, z2 = 22, height = 5, color = { 140, 100, 60 } },
		{ kind = "Shelf", x1 = 42, x2 = 43, z1 = 2, z2 = 22, height = 5, color = { 140, 100, 60 } },
		{ kind = "Desk", x1 = 56, x2 = 64, z1 = 12, z2 = 16, height = 2.8, color = { 100, 70, 45 } },
		{ kind = "Rack", x1 = 1, x2 = 3, z1 = 34, z2 = 54, height = 6, color = { 110, 115, 125 } },
		{ kind = "Boxes", x1 = 70, x2 = 71, z1 = 34, z2 = 54, height = 6, color = { 185, 160, 90 } },
	} :: {
		{
			kind: string,
			x1: number,
			x2: number,
			z1: number,
			z2: number,
			height: number,
			color: { number },
		}
	},
}

-- Scale the layout (x and z) once, here, so the server, the client and the tests agree.
do
	local S = Bank.Scale
	Bank.Width *= S
	Bank.Depth *= S
	for _, r in Bank.Rooms do
		r.x1, r.x2, r.z1, r.z2 = r.x1 * S, r.x2 * S, r.z1 * S, r.z2 * S
	end
	for _, w in Bank.Walls do
		w.at, w.from, w.to = w.at * S, w.from * S, w.to * S
		local gaps = w.gaps
		if gaps then
			for i, g in gaps do
				gaps[i] = g * S
			end
		end
	end
	for _, d in Bank.Doors do
		d.x, d.z = d.x * S, d.z * S
	end
	Bank.Keycard.x, Bank.Keycard.z = Bank.Keycard.x * S, Bank.Keycard.z * S
	for _, h in Bank.HideSpots do
		h.x, h.z = h.x * S, h.z * S
	end
	for _, spots in Bank.Spots do
		for _, p in spots do
			p.x, p.z = p.x * S, p.z * S
		end
	end
	for _, p in Bank.Props do
		p.x1, p.x2, p.z1, p.z2 = p.x1 * S, p.x2 * S, p.z1 * S, p.z2 * S
	end
end

return Bank
