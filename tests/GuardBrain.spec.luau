--!strict
local GuardBrain = require("../src/shared/GuardBrain")
local BankGeo = require("../src/shared/BankGeo")
local Bank = require("../src/shared/Config/Bank")
local Guards = require("../src/shared/Config/Guards")
local A = require("./Assert")

local geo = BankGeo.new(Bank)
local DT = 0.1

local function guardAt(x: number, z: number, yaw: number)
	local g = GuardBrain.new(Guards.Roster[1])
	g.x, g.z, g.yaw = x, z, yaw
	-- stand still: a one-point route where it stands
	g.route = { { x = x, z = z } }
	g.routeIndex = 1
	return g
end

local function run(g: any, seconds: number, input: any): { any }
	local all = {}
	local t = 0
	while t < seconds - 1e-9 do
		for _, e in GuardBrain.step(g, DT, geo, Guards, input) do
			table.insert(all, e)
		end
		input.noises = {}
		t += DT
	end
	return all
end

local function input(px: number?, pz: number?, slots: number?): any
	return {
		player = if px then { x = px, z = pz, slots = slots or 0, hidden = false } else nil,
		detect = 1 + 0.04 * (slots or 0),
		speedMul = 1,
		noises = {},
	}
end

return function()
	-- Sight: in front within range, not behind, not through walls
	local g = guardAt(10, 5, 0) -- facing +z
	A.truthy(GuardBrain.canSee(g, geo, Guards, 10, 20, 1), "in front")
	A.falsy(GuardBrain.canSee(g, geo, Guards, 10, 1, 1), "behind")
	A.falsy(GuardBrain.canSee(g, geo, Guards, 10, 40, 1), "through the walls")
	A.falsy(GuardBrain.canSee(g, geo, Guards, 30, 6, 1), "outside the 70 degree cone")
	-- 22 studs, +4 % per slot
	local far = guardAt(4, 1, math.atan2(1, 0)) -- facing +x along the shop
	A.falsy(GuardBrain.canSee(far, geo, Guards, 27.5, 1, 1), "23.5 studs empty-handed")
	A.truthy(GuardBrain.canSee(far, geo, Guards, 27.5, 1, 1 + 0.04 * 4), "23.5 studs with 4 slots")

	-- Suspicious: "?" fills in 0.9 s (+0.2 s grace) at distance, then chase
	g = guardAt(10, 5, 0)
	local inp = input(10, 18)
	local ev = run(g, 0.5, inp)
	A.eq(g.state, "Suspicious")
	A.eq(#ev, 0)
	ev = run(g, 0.7, inp)
	A.eq(g.state, "Chase", "chase after 0.9 + 0.2 s")
	A.eq(ev[1] and ev[1].kind, "chase")

	-- Close range fills much faster
	g = guardAt(10, 5, 0)
	ev = run(g, 0.6, input(10, 10))
	A.eq(g.state, "Chase", "close range: chase after 0.35 + 0.2 s")

	-- Losing you: "?" drains back to patrol
	g = guardAt(10, 5, 0)
	run(g, 0.4, input(10, 18))
	A.eq(g.state, "Suspicious")
	run(g, 2, input(nil))
	A.eq(g.state, "Patrol", "back to patrol when you vanish")

	-- Chase catches a slow player standing still
	g = guardAt(10, 5, 0)
	ev = run(g, 3, input(10, 14))
	local caught = false
	for _, e in ev do
		if e.kind == "caught" then
			caught = true
		end
	end
	A.truthy(caught, "caught when standing still")

	-- Hidden (just thrown out) = invisible
	g = guardAt(10, 5, 0)
	local hidden = input(10, 14)
	hidden.player.hidden = true
	run(g, 1, hidden)
	A.eq(g.state, "Patrol", "can't see a hidden player")

	-- Chase lost: 4 s without seeing you -> search 5 s -> patrol
	g = guardAt(10, 5, 0)
	GuardBrain.setState(g, "Chase")
	g.target = { x = 10, z = 6 }
	run(g, 4.1, input(nil))
	A.eq(g.state, "Search")
	run(g, 5.1, input(nil))
	A.eq(g.state, "Patrol")

	-- A thrown item beats a chase: the guard rescues it first
	g = guardAt(10, 5, 0)
	GuardBrain.setState(g, "Chase")
	local t = input(10, 14)
	t.noises = { { x = 16, z = 5, radius = 18, itemId = 7 } }
	run(g, 0.1, t)
	A.eq(g.state, "Rescue", "rescue before chase")
	ev = run(g, 4, input(nil))
	local rescued = nil
	for _, e in ev do
		if e.kind == "rescued" then
			rescued = e.itemId
		end
	end
	A.eq(rescued, 7, "rescued item 7")
	A.eq(g.state, "Patrol")

	-- Out of earshot: nothing happens
	g = guardAt(10, 5, 0)
	local quiet = input(nil)
	quiet.noises = { { x = 40, z = 50, radius = 18, itemId = 3 } }
	run(g, 0.1, quiet)
	A.eq(g.state, "Patrol")

	-- Grabbing the item back cancels the rescue
	g = guardAt(10, 5, 0)
	local n = input(nil)
	n.noises = { { x = 16, z = 5, radius = 18, itemId = 9 } }
	run(g, 0.1, n)
	GuardBrain.forgetItem(g, 9)
	A.eq(g.state, "Search")

	-- Gary walks his whole route without going through walls
	local gary = GuardBrain.new(Guards.Roster[1])
	local px, pz = gary.x, gary.z
	for _ = 1, 600 do
		GuardBrain.step(gary, DT, geo, Guards, input(nil))
		A.truthy(BankGeo.lineOfSight(geo, px, pz, gary.x, gary.z), "Gary walked through a wall")
		local room = BankGeo.roomAt(geo, gary.x, gary.z)
		A.truthy(room == "Shop" or room == "Hallway", "Gary stays in shop/hallway, got " .. tostring(room))
		px, pz = gary.x, gary.z
	end

	-- Chasing a player who ran outside: the guard stops inside the front door
	g = guardAt(22, 10, math.pi)
	GuardBrain.setState(g, "Chase")
	g.target = { x = 22, z = -10 }
	run(g, 3, input(nil))
	A.eq(BankGeo.roomAt(geo, g.x, g.z), "Shop", "guards never leave the bank")

	-- Snapshot shape
	local snap = GuardBrain.snapshot(gary)
	A.eq(snap[1], "Gary")
	A.eq(#snap, 6)
end
