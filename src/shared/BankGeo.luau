--!strict
-- Bank geometry in 2D (x, z): wall rectangles, line of sight, which room a point is in and a
-- simple door-to-door path between rooms. Pure module (no Roblox APIs): the bank config is
-- passed in, so Lune can test it and server and client agree exactly.

export type Rect = { x1: number, x2: number, z1: number, z2: number }
export type Point = { x: number, z: number }

export type Geo = {
	walls: { Rect },
	rooms: { any }, -- Config/Bank rooms
	doors: { any }, -- Config/Bank doors
	-- room id -> list of { door, other room }
	links: { [string]: { { door: any, to: string } } },
}

local BankGeo = {}

-- Build wall rectangles from wall lines with door gaps.
function BankGeo.new(bank: any): Geo
	local walls: { Rect } = {}
	local half = bank.WallThickness / 2
	for _, line in bank.Walls do
		-- spans along the line, cut by the gaps
		local cuts: { { number } } = {}
		local gaps = line.gaps or {}
		local sorted = table.clone(gaps)
		table.sort(sorted)
		local cursor = line.from
		for _, g in sorted do
			local width = bank.DoorWidth
			for _, door in bank.Doors do
				local along = if line.axis == "x" then door.x else door.z
				local fixed = if line.axis == "x" then door.z else door.x
				if door.axis == line.axis and along == g and fixed == line.at then
					width = door.width
				end
			end
			table.insert(cuts, { cursor, g - width / 2 })
			cursor = g + width / 2
		end
		table.insert(cuts, { cursor, line.to })
		for _, c in cuts do
			if c[2] - c[1] > 0.01 then
				if line.axis == "x" then
					table.insert(
						walls,
						{ x1 = c[1] - half, x2 = c[2] + half, z1 = line.at - half, z2 = line.at + half }
					)
				else
					table.insert(
						walls,
						{ x1 = line.at - half, x2 = line.at + half, z1 = c[1] - half, z2 = c[2] + half }
					)
				end
			end
		end
	end

	local links: { [string]: { { door: any, to: string } } } = {}
	for _, door in bank.Doors do
		local a, b = door.rooms[1], door.rooms[2]
		links[a] = links[a] or {}
		links[b] = links[b] or {}
		table.insert(links[a], { door = door, to = b })
		table.insert(links[b], { door = door, to = a })
	end

	return { walls = walls, rooms = bank.Rooms, doors = bank.Doors, links = links }
end

-- The rectangle a closed door fills in its wall.
function BankGeo.doorRect(geo: Geo, doorId: string): Rect?
	for _, door in geo.doors do
		if door.id == doorId then
			local half = door.width / 2
			if door.axis == "x" then
				return { x1 = door.x - half, x2 = door.x + half, z1 = door.z - 0.5, z2 = door.z + 0.5 }
			end
			return { x1 = door.x - 0.5, x2 = door.x + 0.5, z1 = door.z - half, z2 = door.z + half }
		end
	end
	return nil
end

-- The same bank with these doors shut: they block sight, throws and grabs like walls.
-- (Guards have keys: their door-to-door paths still go through.)
function BankGeo.withClosedDoors(geo: Geo, closed: { string }): Geo
	local walls = table.clone(geo.walls)
	for _, id in closed do
		local r = BankGeo.doorRect(geo, id)
		if r then
			table.insert(walls, r)
		end
	end
	return { walls = walls, rooms = geo.rooms, doors = geo.doors, links = geo.links }
end

-- Can you step from room `a` to room `b` ("Street" = outside) through a door that isn't locked?
function BankGeo.canPass(geo: Geo, a: string, b: string, locked: { [string]: boolean }): boolean
	if a == b then
		return true
	end
	for _, link in geo.links[a] or {} do
		if link.to == b and not locked[link.door.id] then
			return true
		end
	end
	return false
end

-- Does the segment (ax, az) -> (bx, bz) cross the rectangle? (Liang–Barsky clipping)
function BankGeo.segmentHitsRect(ax: number, az: number, bx: number, bz: number, r: Rect): boolean
	local dx, dz = bx - ax, bz - az
	local t0, t1 = 0, 1
	local p = { -dx, dx, -dz, dz }
	local q = { ax - r.x1, r.x2 - ax, az - r.z1, r.z2 - az }
	for i = 1, 4 do
		if p[i] == 0 then
			if q[i] < 0 then
				return false
			end
		else
			local t = q[i] / p[i]
			if p[i] < 0 then
				if t > t1 then
					return false
				end
				if t > t0 then
					t0 = t
				end
			else
				if t < t0 then
					return false
				end
				if t < t1 then
					t1 = t
				end
			end
		end
	end
	return t0 <= t1
end

-- True when no wall is between the two points.
function BankGeo.lineOfSight(geo: Geo, ax: number, az: number, bx: number, bz: number): boolean
	for _, w in geo.walls do
		if BankGeo.segmentHitsRect(ax, az, bx, bz, w) then
			return false
		end
	end
	return true
end

-- How far along the ray from (ax, az) towards (bx, bz) you get before a wall (0..1 of the way).
function BankGeo.clearFraction(geo: Geo, ax: number, az: number, bx: number, bz: number): number
	if BankGeo.lineOfSight(geo, ax, az, bx, bz) then
		return 1
	end
	-- binary search the first blocked point (walls are thin; 12 steps is plenty)
	local lo, hi = 0, 1
	for _ = 1, 12 do
		local mid = (lo + hi) / 2
		if BankGeo.lineOfSight(geo, ax, az, ax + (bx - ax) * mid, az + (bz - az) * mid) then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

function BankGeo.roomAt(geo: Geo, x: number, z: number): string?
	for _, room in geo.rooms do
		if x >= room.x1 and x <= room.x2 and z >= room.z1 and z <= room.z2 then
			return room.id
		end
	end
	return nil
end

function BankGeo.room(geo: Geo, id: string): any
	for _, room in geo.rooms do
		if room.id == id then
			return room
		end
	end
	return nil
end

-- Clamp a point inside a room (with a margin from its walls).
function BankGeo.clampToRoom(geo: Geo, roomId: string, x: number, z: number, margin: number): (number, number)
	local r = BankGeo.room(geo, roomId)
	if not r then
		return x, z
	end
	return math.clamp(x, r.x1 + margin, r.x2 - margin), math.clamp(z, r.z1 + margin, r.z2 - margin)
end

-- Path for a guard (indoors only) from a to b: door centres, then b. Returns nil when b can't be
-- reached indoors (outside the bank). Rooms are rectangles, so a straight line inside a room
-- (or from a door on its edge) never crosses a wall.
function BankGeo.path(geo: Geo, ax: number, az: number, bx: number, bz: number): { Point }?
	local from = BankGeo.roomAt(geo, ax, az)
	local to = BankGeo.roomAt(geo, bx, bz)
	if not to then
		return nil
	end
	if not from or from == to then
		return { { x = bx, z = bz } }
	end
	-- BFS over rooms (never through the street)
	local prev: { [string]: { door: any, from: string } } = {}
	local queue = { from }
	local seen = { [from] = true }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head += 1
		if current == to then
			break
		end
		for _, link in geo.links[current] or {} do
			if link.to ~= "Street" and not seen[link.to] then
				seen[link.to] = true
				prev[link.to] = { door = link.door, from = current }
				table.insert(queue, link.to)
			end
		end
	end
	if not seen[to] then
		return nil
	end
	local doors = {}
	local cursor = to
	while cursor ~= from do
		local step = prev[cursor]
		table.insert(doors, 1, step.door)
		cursor = step.from
	end
	local points: { Point } = {}
	for _, door in doors do
		table.insert(points, { x = door.x, z = door.z })
	end
	table.insert(points, { x = bx, z = bz })
	return points
end

-- The point just inside the exterior door nearest to (x, z): where a guard stops when you're
-- outside. Returns x, z.
function BankGeo.nearestExit(geo: Geo, x: number, z: number): (number, number)
	local best, bestD = nil, math.huge
	for _, door in geo.doors do
		if door.rooms[1] == "Street" or door.rooms[2] == "Street" then
			local d = (door.x - x) ^ 2 + (door.z - z) ^ 2
			if d < bestD then
				best, bestD = door, d
			end
		end
	end
	assert(best, "bank has no exterior door")
	local inside = if best.rooms[1] == "Street" then best.rooms[2] else best.rooms[1]
	local cx, cz = BankGeo.clampToRoom(geo, inside, best.x, best.z, 1.5)
	return cx, cz
end

return BankGeo
