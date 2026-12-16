--!strict
local DistrictGeo = require("../src/shared/DistrictGeo")
local Economy = require("../src/shared/Economy")
local City = require("../src/shared/Config/City")
local Heist = require("../src/shared/Config/Heist")
local A = require("./Assert")

return function()
	local d = City.District
	local f = DistrictGeo.front(d)
	A.eq(f, d.PlazaHalf + d.RoadWidth + d.SidewalkWidth)

	-- Eight plots that don't overlap each other or the road, all facing the square
	local boxes = {}
	for i = 1, d.Plots do
		local p = DistrictGeo.plot(d, i)
		local x1, x2, z1, z2 = DistrictGeo.bounds(d, p)
		A.truthy(
			math.max(math.abs(x1), math.abs(x2), math.abs(z1), math.abs(z2)) >= f,
			"plot outside the road"
		)
		for _, b in boxes do
			local overlap = x1 < b[2] - 1e-6 and b[1] < x2 - 1e-6 and z1 < b[4] - 1e-6 and b[3] < z2 - 1e-6
			A.falsy(overlap, "plots overlap: " .. i)
		end
		table.insert(boxes, { x1, x2, z1, z2 })
		-- the front centre is on the front line, the back points away from the centre
		A.near(math.abs(p.x * p.bx + p.z * p.bz), f, 1e-6)
		A.truthy(p.x * p.bx + p.z * p.bz > 0, "faces the square")
		-- round trip
		local wx, wz = DistrictGeo.toWorld(p, 12, 7)
		local lx, lz = DistrictGeo.toLocal(p, wx, wz)
		A.near(lx, 12, 1e-6)
		A.near(lz, 7, 1e-6)
		-- the van parks on the road, between the curb and the square
		local vx, vz = DistrictGeo.toWorld(p, d.VanSpot.x, d.VanSpot.z)
		local r = vx * p.bx + vz * p.bz
		A.truthy(r > d.PlazaHalf and r < d.PlazaHalf + d.RoadWidth, "van on the road")
	end

	-- Lots fit inside the plot and don't overlap
	local spans = {}
	for _, lot in d.Lots do
		A.truthy(lot.x - lot.w / 2 >= -d.PlotWidth / 2 and lot.x + lot.w / 2 <= d.PlotWidth / 2, "lot inside")
		for _, s in spans do
			A.truthy(lot.x + lot.w / 2 <= s[1] or lot.x - lot.w / 2 >= s[2], "lots overlap")
		end
		table.insert(spans, { lot.x - lot.w / 2, lot.x + lot.w / 2 })
	end

	-- Buying
	local hot = Economy.nextBusiness(City, "HotDog", 0, 0)
	A.eq(hot.price, 100)
	A.eq(hot.level, 1)
	A.eq(hot.reason, nil)
	A.eq(Economy.nextBusiness(City, "Laundry", 0, 10).reason, "rep", "Laundry needs 30 Rep")
	A.eq(Economy.nextBusiness(City, "Laundry", 0, 30).reason, nil)
	A.eq(Economy.nextBusiness(City, "Laundry", 3, 0).reason, nil, "upgrades need no Rep")
	A.eq(Economy.nextBusiness(City, "HotDog", 1, 0).price, 155)
	A.eq(Economy.nextBusiness(City, "HotDog", City.MaxLevel, 0).reason, "max")
	A.eq(Economy.nextBusiness(City, "Nope", 0, 0).reason, "max")
	-- Looks change at 1, 4, 7 and 10
	A.eq(Economy.tier(City, 0), 0)
	A.eq(Economy.tier(City, 1), 1)
	A.eq(Economy.tier(City, 3), 1)
	A.eq(Economy.tier(City, 4), 2)
	A.eq(Economy.tier(City, 9), 3)
	A.eq(Economy.tier(City, 10), 4)
	-- Gear
	A.eq(Economy.nextGear(Heist, 0).price, 250)
	A.eq(Economy.nextGear(Heist, 2).price, 8000)
	A.eq(Economy.nextGear(Heist, 3).reason, "max")
	A.eq(Economy.businessIncome(City, "Laundry", 2), 44)
end
