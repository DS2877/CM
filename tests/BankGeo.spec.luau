--!strict
local BankGeo = require("../src/shared/BankGeo")
local Bank = require("../src/shared/Config/Bank")
local A = require("./Assert")

return function()
	local geo = BankGeo.new(Bank)
	A.truthy(#geo.walls > 10, "walls built")

	-- Rooms
	A.eq(BankGeo.roomAt(geo, 10, 10), "Shop")
	A.eq(BankGeo.roomAt(geo, 60, 10), "Office")
	A.eq(BankGeo.roomAt(geo, 30, 28), "Hallway")
	A.eq(BankGeo.roomAt(geo, 10, 40), "Storage")
	A.eq(BankGeo.roomAt(geo, 60, 45), "Vault")
	A.eq(BankGeo.roomAt(geo, 22, -10), nil, "the van is outside")

	-- Line of sight: open inside a room and through doors, blocked by walls
	A.truthy(BankGeo.lineOfSight(geo, 5, 5, 40, 20), "inside the shop")
	A.falsy(BankGeo.lineOfSight(geo, 10, 10, 10, 40), "shop -> storage through two walls")
	A.truthy(BankGeo.lineOfSight(geo, 22, 10, 22, 40), "straight through the doors at x = 22")
	A.falsy(BankGeo.lineOfSight(geo, 40, 10, 50, 10), "shop -> office wall")
	A.truthy(BankGeo.lineOfSight(geo, 22, -10, 22, 10), "van -> shop through the front door")
	A.falsy(BankGeo.lineOfSight(geo, 10, -10, 10, 10), "street -> shop through the front wall")
	A.truthy(BankGeo.lineOfSight(geo, 80, 8, 66, 8), "through the office window")
	A.truthy(BankGeo.lineOfSight(geo, -6, 44, 10, 44), "through the back door")

	-- clearFraction stops at the wall
	local f = BankGeo.clearFraction(geo, 10, 10, 10, 40)
	A.truthy(f > 0.4 and f < 0.5, "stops before z = 24, got " .. f)

	-- Paths go door to door and never cross a wall
	local path = BankGeo.path(geo, 10, 10, 60, 50)
	assert(path, "shop -> vault path")
	A.eq(#path, 3, "two doors + goal")
	A.eq(path[1].x, 22)
	A.eq(path[2].x, 58)
	local px, pz = 10, 10
	for _, p in path do
		A.truthy(BankGeo.lineOfSight(geo, px, pz, p.x, p.z), "path leg crosses a wall")
		px, pz = p.x, p.z
	end
	A.eq(BankGeo.path(geo, 10, 10, 22, -10), nil, "guards don't path outside")
	local ex, ez = BankGeo.nearestExit(geo, 22, -10)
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
	A.truthy(BankGeo.lineOfSight(geo, 58, 28, 58, 40), "vault door open")
	local shut = BankGeo.withClosedDoors(geo, { "HallVault" })
	A.falsy(BankGeo.lineOfSight(shut, 58, 28, 58, 40), "vault door shut")
	A.truthy(BankGeo.lineOfSight(shut, 22, 28, 22, 40), "storage door still open")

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
