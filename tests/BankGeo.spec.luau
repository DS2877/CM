--!strict
local BankGeo = require("../src/shared/BankGeo")
local Bank = require("../src/shared/Config/Bank")
local A = require("./Assert")

return function()
	local S = Bank.Scale -- the layout is drawn on a grid and scaled (Config/Bank)
	local geo = BankGeo.new(Bank)
	A.truthy(#geo.walls > 10, "walls built")

	-- Rooms
	A.eq(BankGeo.roomAt(geo, S * 10, S * 10), "Shop")
	A.eq(BankGeo.roomAt(geo, S * 60, S * 10), "Office")
	A.eq(BankGeo.roomAt(geo, S * 30, S * 28), "Hallway")
	A.eq(BankGeo.roomAt(geo, S * 10, S * 40), "Storage")
	A.eq(BankGeo.roomAt(geo, S * 60, S * 45), "Vault")
	A.eq(BankGeo.roomAt(geo, S * 22, -S * 10), nil, "the van is outside")

	-- Line of sight: open inside a room and through doors, blocked by walls
	A.truthy(BankGeo.lineOfSight(geo, S * 5, S * 5, S * 40, S * 20), "inside the shop")
	A.falsy(BankGeo.lineOfSight(geo, S * 10, S * 10, S * 10, S * 40), "shop -> storage through two walls")
	A.truthy(BankGeo.lineOfSight(geo, S * 22, S * 10, S * 22, S * 40), "straight through the doors at x = 22")
	A.falsy(BankGeo.lineOfSight(geo, S * 40, S * 10, S * 50, S * 10), "shop -> office wall")
	A.truthy(BankGeo.lineOfSight(geo, S * 22, -S * 10, S * 22, S * 10), "van -> shop through the front door")
	A.falsy(
		BankGeo.lineOfSight(geo, S * 10, -S * 10, S * 10, S * 10),
		"street -> shop through the front wall"
	)
	A.truthy(BankGeo.lineOfSight(geo, S * 80, S * 8, S * 66, S * 8), "through the office window")
	A.truthy(BankGeo.lineOfSight(geo, -S * 6, S * 44, S * 10, S * 44), "through the back door")

	-- clearFraction stops at the wall
	local f = BankGeo.clearFraction(geo, S * 10, S * 10, S * 10, S * 40)
	A.truthy(f > 0.4 and f < 0.5, "stops before z = 24, got " .. f)

	-- Paths go door to door and never cross a wall
	local path = BankGeo.path(geo, S * 10, S * 10, S * 60, S * 50)
	assert(path, "shop -> vault path")
	A.eq(#path, 3, "two doors + goal")
	A.eq(path[1].x, S * 22)
	A.eq(path[2].x, S * 58)
	local px, pz = S * 10, S * 10
	for _, p in path do
		A.truthy(BankGeo.lineOfSight(geo, px, pz, p.x, p.z), "path leg crosses a wall")
		px, pz = p.x, p.z
	end
	A.eq(BankGeo.path(geo, S * 10, S * 10, S * 22, -S * 10), nil, "guards don't path outside")
	local ex, ez = BankGeo.nearestExit(geo, S * 22, -S * 10)
	A.eq(BankGeo.roomAt(geo, ex, ez), "Shop", "nearest exit is inside the shop")

	-- Every loot spot is inside its room and not inside a prop wall
	for room, spots in Bank.Spots do
		for _, s in spots do
			A.eq(BankGeo.roomAt(geo, s.x, s.z), room, string.format("spot %d,%d", s.x, s.z))
		end
	end
	-- Each room has enough spots for its loot
	for room, quota in Bank.Loot do
		local n = 0
		for _, c in quota do
			n += c
		end
		A.truthy(#Bank.Spots[room] >= n, "spots in " .. room)
	end

	-- Closed doors block sight like walls; open ones don't
	A.truthy(BankGeo.lineOfSight(geo, S * 58, S * 28, S * 58, S * 40), "vault door open")
	local shut = BankGeo.withClosedDoors(geo, { "HallVault" })
	A.falsy(BankGeo.lineOfSight(shut, S * 58, S * 28, S * 58, S * 40), "vault door shut")
	A.truthy(BankGeo.lineOfSight(shut, S * 22, S * 28, S * 22, S * 40), "storage door still open")

	-- Walking between rooms only through unlocked doors
	local locked = { Front = true, Back = true, HallVault = true }
	A.falsy(BankGeo.canPass(geo, "Street", "Shop", locked), "front door locked")
	A.truthy(BankGeo.canPass(geo, "Street", "Office", locked), "the window is never locked")
	A.falsy(BankGeo.canPass(geo, "Hallway", "Vault", locked))
	A.truthy(BankGeo.canPass(geo, "Hallway", "Vault", { Front = true }))
	A.falsy(BankGeo.canPass(geo, "Shop", "Vault", {}), "not neighbours")

	-- Hiding spots and the keycard are inside the bank, away from walls
	for _, h in Bank.HideSpots do
		A.truthy(BankGeo.roomAt(geo, h.x, h.z), string.format("hide spot %d,%d", h.x, h.z))
	end
	A.eq(BankGeo.roomAt(geo, Bank.Keycard.x, Bank.Keycard.z), "Office")
	for id in Bank.Locks do
		A.truthy(BankGeo.doorRect(geo, id), "lock on a real door: " .. id)
	end
end
