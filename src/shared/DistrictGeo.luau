--!strict
-- Where things are in the district (DESIGN.md §3). Pure: Config/City.District is passed in.
-- Plots are numbered 1..8: two on each side of the square, all facing it. A plot has its own
-- coordinates: x across the street front (looking at the plot from the square, + is right),
-- z inwards from the front line (0 = where the sidewalk meets the plot, + away from the square).

local DistrictGeo = {}

export type Plot = {
	index: number,
	x: number, -- world position of the plot's front centre
	z: number,
	bx: number, -- unit vector away from the square ("back")
	bz: number,
	rx: number, -- unit vector to the right, seen from the square
	rz: number,
}

-- Distance from the centre of the square to the plots' front line.
function DistrictGeo.front(d: any): number
	return d.PlazaHalf + d.RoadWidth + d.SidewalkWidth
end

-- Side 0 north (+z), 1 east (+x), 2 south, 3 west.
local BACKS = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }

function DistrictGeo.plot(d: any, index: number): Plot
	local side = (index - 1) // 2
	local slot = (index - 1) % 2
	local b = BACKS[side + 1]
	local bx, bz = b[1], b[2]
	-- looking along "back" (from the square at the plot), right = (-bz, bx)
	local rx, rz = -bz, bx
	local along = (slot - 0.5) * d.PlotWidth
	local f = DistrictGeo.front(d)
	return {
		index = index,
		x = bx * f + rx * along,
		z = bz * f + rz * along,
		bx = bx,
		bz = bz,
		rx = rx,
		rz = rz,
	}
end

-- Plot coordinates -> world x, z.
function DistrictGeo.toWorld(p: Plot, lx: number, lz: number): (number, number)
	return p.x + p.rx * lx + p.bx * lz, p.z + p.rz * lx + p.bz * lz
end

-- World x, z -> plot coordinates.
function DistrictGeo.toLocal(p: Plot, x: number, z: number): (number, number)
	local dx, dz = x - p.x, z - p.z
	return dx * p.rx + dz * p.rz, dx * p.bx + dz * p.bz
end

-- The plot's footprint in world space: x1, x2, z1, z2.
function DistrictGeo.bounds(d: any, p: Plot): (number, number, number, number)
	local ax, az = DistrictGeo.toWorld(p, -d.PlotWidth / 2, 0)
	local cx, cz = DistrictGeo.toWorld(p, d.PlotWidth / 2, d.PlotDepth)
	return math.min(ax, cx), math.max(ax, cx), math.min(az, cz), math.max(az, cz)
end

return DistrictGeo
