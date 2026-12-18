--!strict
local Goals = require("../src/shared/Goals")
local City = require("../src/shared/Config/City")
local Crew = require("../src/shared/Config/Crew")
local A = require("./Assert")

local function state(o: { [string]: any }): Goals.State
	return {
		cash = o.cash or 0,
		rep = o.rep or 0,
		heists = o.heists or 0,
		levels = o.levels or { HotDog = 0, Laundry = 0, Arcade = 0 },
		crew = o.crew or { Bosse = "locked", Mimmi = "locked" },
		bossDone = o.bossDone or false,
	}
end

return function()
	-- a brand-new player: first the heist, then the hot dog stand, then Bosse in it
	A.eq(Goals.next(City, Crew, state({})).kind, "heist")
	local g =
		Goals.next(City, Crew, state({ heists = 1, cash = 40, crew = { Bosse = "free", Mimmi = "locked" } }))
	A.eq(g.kind, "business")
	A.eq(g.target, "HotDog")
	A.eq(g.text, "Hot Dog Stand: $60 to go")
	A.falsy(g.ready)
	g = Goals.next(City, Crew, state({ heists = 1, cash = 150, crew = { Bosse = "free", Mimmi = "locked" } }))
	A.eq(g.text, "Buy the Hot Dog Stand!")
	A.truthy(g.ready)
	local bought = { HotDog = 1, Laundry = 0, Arcade = 0 }
	g = Goals.next(
		City,
		Crew,
		state({ heists = 1, levels = bought, crew = { Bosse = "free", Mimmi = "locked" } })
	)
	A.eq(g.kind, "crew")
	A.eq(g.target, "Bosse")
	-- Bosse busy: Mimmi is close (15 Rep or less), else the Laundry's Rep
	local busy = { Bosse = "Business:HotDog", Mimmi = "locked" }
	g = Goals.next(City, Crew, state({ heists = 2, rep = 30, levels = bought, crew = busy }))
	A.eq(g.text, "10 Rep to Mimmi")
	g = Goals.next(City, Crew, state({ heists = 2, rep = 10, levels = bought, crew = busy }))
	A.eq(g.text, "20 Rep to the Laundry")
	g = Goals.next(
		City,
		Crew,
		state({
			heists = 2,
			rep = 30,
			cash = 100,
			levels = bought,
			crew = { Bosse = "Job:Short", Mimmi = "free" },
		})
	)
	A.eq(g.kind, "crew", "Bosse is away and nobody runs the stand: put Mimmi there")
	A.eq(g.target, "Mimmi")
	-- all bought: towards Frank (cheapest place under level 5), then Frank himself
	local all1 = { HotDog = 1, Laundry = 1, Arcade = 1 }
	local working = { Bosse = "Business:HotDog", Mimmi = "Business:Laundry" }
	g = Goals.next(City, Crew, state({ heists = 9, rep = 200, levels = all1, crew = working }))
	A.eq(g.target, "HotDog")
	local all5 = { HotDog = 5, Laundry = 5, Arcade = 5 }
	g = Goals.next(City, Crew, state({ heists = 9, rep = 100, levels = all5, crew = working }))
	A.eq(g.text, "50 Rep to Frank")
	A.falsy(Goals.bossOpen(City, state({ rep = 100, levels = all5 })))
	A.truthy(Goals.bossOpen(City, state({ rep = 150, levels = all5 })))
	g = Goals.next(City, Crew, state({ heists = 9, rep = 150, levels = all5, crew = working }))
	A.eq(g.kind, "boss")
	-- after Frank: the cheapest upgrade
	g = Goals.next(
		City,
		Crew,
		state({ heists = 9, rep = 150, levels = all5, crew = working, bossDone = true })
	)
	A.eq(g.target, "HotDog")
	local max = { HotDog = 10, Laundry = 10, Arcade = 10 }
	g = Goals.next(City, Crew, state({ heists = 9, levels = max, crew = working, bossDone = true }))
	A.eq(g.kind, "done")
	-- N % yours
	A.eq(Goals.percentYours(City, { HotDog = 0, Laundry = 0, Arcade = 0 }, false), 0)
	A.eq(Goals.percentYours(City, { HotDog = 1, Laundry = 0, Arcade = 0 }, false), 3)
	A.eq(Goals.percentYours(City, max, false), 90)
	A.eq(Goals.percentYours(City, all5, true), 100)
end
