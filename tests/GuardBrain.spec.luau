--!strict
local GuardBrain = require("../src/shared/GuardBrain")
local BankGeo = require("../src/shared/BankGeo")
local Bank = require("../src/shared/Config/Bank")
local Guards = require("../src/shared/Config/Guards")
local A = require("./Assert")

local geo = BankGeo.new(Bank)
local S = Bank.Scale -- the layout is drawn on a grid and scaled (Config/Bank)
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
	g = guardAt(S * 22, S * 10, math.pi)
	GuardBrain.setState(g, "Chase")
	g.target = { x = S * 22, z = -S * 10 }
	run(g, 3, input(nil))
	A.eq(BankGeo.roomAt(geo, g.x, g.z), "Shop", "guards never leave the bank")

	-- Snapshot shape
	local snap = GuardBrain.snapshot(gary)
	A.eq(snap[1], "Gary")
	A.eq(#snap, 7)

	local function byId(id: string): any
		for _, def in Guards.Roster do
			if def.id == id then
				return def
			end
		end
		error("no guard " .. id)
	end
	local function hasEvent(events: { any }, kind: string): any
		for _, e in events do
			if e.kind == kind then
				return e
			end
		end
		return nil
	end

	-- Sleepy Steve: asleep at his desk, sees nothing even right in front of him
	local steve = GuardBrain.new(byId("Steve"))
	A.eq(steve.state, "Sleep")
	run(steve, 2, input(S * 60, S * 14))
	A.eq(steve.state, "Sleep", "asleep: sees nothing")
	-- a noise in the hallway (in range) doesn't wake him; one in the office does
	local hall = input(nil)
	hall.noises = { { x = S * 58, z = S * 27, radius = 24 } }
	run(steve, 0.1, hall)
	A.eq(steve.state, "Sleep", "only hears his own room")
	local office = input(nil)
	office.noises = { { x = S * 50, z = S * 10, radius = 24 } }
	run(steve, 0.1, office)
	A.eq(steve.state, "Search", "woken up")
	local noCheck = input(nil)
	noCheck.rng = function()
		return 0.99
	end
	run(steve, 9.5, noCheck)
	A.eq(steve.state, "Search", "looks around for 10 s")
	run(steve, 3, noCheck)
	A.eq(steve.state, "Sleep", "back to sleep at the desk")

	-- Big Ron: seated with his back to the room. Doesn't see you behind him; wakes at alarm 2.
	local ron = GuardBrain.new(byId("Ron"))
	A.eq(ron.state, "Seated")
	run(ron, 2, input(S * 26, S * 46))
	A.eq(ron.state, "Seated", "back to the room")
	GuardBrain.wake(ron)
	A.eq(ron.state, "Patrol")
	px, pz = ron.x, ron.z
	for _ = 1, 600 do
		GuardBrain.step(ron, DT, geo, Guards, input(nil))
		A.truthy(BankGeo.lineOfSight(geo, px, pz, ron.x, ron.z), "Ron walked through a wall")
		local room = BankGeo.roomAt(geo, ron.x, ron.z)
		A.truthy(
			room == "Storage" or room == "Hallway",
			"Ron patrols storage/hallway, got " .. tostring(room)
		)
		px, pz = ron.x, ron.z
	end

	-- A seated guard only sees a short way (busy eating)
	local eater = guardAt(10, 5, 0)
	GuardBrain.setPost(eater, { x = 10, z = 5, yaw = 0, state = "Eat" }, false)
	run(eater, 0.5, input(nil))
	A.eq(eater.state, "Eat", "walks to the pizza and eats")
	run(eater, 0.5, input(10, 18))
	A.eq(eater.state, "Eat", "13 studs away: too busy to notice")
	run(eater, 0.3, input(10, 9))
	A.eq(eater.state, "Suspicious", "4 studs away: noticed")
	-- after the pizza he patrols
	eater = guardAt(10, 5, 0)
	GuardBrain.setPost(eater, { x = 10, z = 5, yaw = 0, state = "Eat" }, false)
	run(eater, 0.2, input(nil))
	GuardBrain.setPost(eater, nil, true)
	A.eq(eater.state, "Patrol")

	-- Smoke bomb: blind for 4 s, can't see or catch
	g = guardAt(10, 5, 0)
	GuardBrain.blind(g, 4)
	run(g, 3, input(10, 14))
	A.eq(g.state, "Patrol", "blind")
	A.eq(GuardBrain.snapshot(g)[7], 0, "no cone while blind")
	run(g, 2, input(10, 14))
	A.truthy(g.state ~= "Patrol", "sees again after 4 s")

	-- Searching guard checks the nearest hiding spot (25 %): finds you there
	local spots = {}
	for _, h in Bank.HideSpots do
		table.insert(spots, { x = h.x, z = h.z })
	end
	g = guardAt(S * 30, S * 27, 0) -- in the hallway, nearest spot is the plant at (40, 30.5) * S
	GuardBrain.setState(g, "Search")
	local hiding = input(S * 40, S * 30.5)
	hiding.player.hidden = true
	hiding.player.hideSpot = 2
	hiding.hideSpots = spots
	hiding.rng = function()
		return 0.1
	end
	ev = run(g, 6, hiding)
	local found = hasEvent(ev, "caught")
	A.truthy(found and found.fromHide, "pulled out of the plant")
	-- unlucky roll: he doesn't check, you stay hidden
	g = guardAt(S * 30, S * 27, 0)
	GuardBrain.setState(g, "Search")
	hiding.rng = function()
		return 0.5
	end
	ev = run(g, 8, hiding)
	A.falsy(hasEvent(ev, "caught"), "75 %: not checked")
	A.eq(g.state, "Patrol")

	-- Wax: a guard chasing down the hallway slips (slower) and turns slowly
	local dry, wet = guardAt(S * 6, S * 28, math.pi / 2), guardAt(S * 6, S * 28, math.pi / 2)
	for _, guard in { dry, wet } do
		GuardBrain.setState(guard, "Chase")
		guard.target = { x = S * 60, z = S * 28 }
	end
	local waxed = input(nil)
	waxed.waxRoom = "Hallway"
	run(dry, 1, input(nil))
	run(wet, 1, waxed)
	A.truthy(wet.x < dry.x - 1, "slips on the wax")

	-- Frank (boss heist): eats behind the counter until you lift the Golden Hot Dog
	local frank = GuardBrain.new(Guards.Frank)
	A.eq(frank.state, "Eat", "Frank starts eating")
	A.falsy(frank.awake)
	A.eq(frank.chaseSpeed, Guards.Frank.chaseSpeed)
	-- you lift it in the vault: he knows where you are, through walls
	local vx, vz = S * 60, S * 50
	A.truthy(GuardBrain.hunt(frank, vx, vz), "hunt starts a chase")
	A.falsy(GuardBrain.hunt(frank, vx, vz), "already chasing")
	A.eq(frank.state, "Chase")
	local fx, fz = frank.x, frank.z
	run(frank, 1, input(vx, vz))
	local moved = math.sqrt((frank.x - fx) ^ 2 + (frank.z - fz) ^ 2)
	A.truthy(moved <= Guards.Frank.chaseSpeed + 0.01, "Frank is slower than other guards: " .. moved)
	A.truthy(moved > Guards.Frank.chaseSpeed * 0.8, "but he runs")
	ev = run(frank, 12, input(vx, vz))
	A.truthy(hasEvent(ev, "caught"), "caught in the vault without ever seeing you first")
	-- a thrown hot dog stops him (rescue first), then he hunts again
	frank = GuardBrain.new(Guards.Frank)
	GuardBrain.hunt(frank, vx, vz)
	local thrown = input(vx, vz)
	thrown.noises = { { x = frank.x + 3, z = frank.z, radius = 18, itemId = 7 } }
	ev = run(frank, 0.1, thrown)
	A.eq(frank.state, "Rescue", "stops for the hot dog")
	A.falsy(GuardBrain.hunt(frank, vx, vz), "keeps eating")
	ev = run(frank, Guards.RescueStand + 1, input(vx, vz))
	local ate = hasEvent(ev, "rescued")
	A.truthy(ate and ate.itemId == 7, "ate it")
	A.truthy(GuardBrain.hunt(frank, vx, vz), "and comes for you again")
	-- hiding works: he loses you
	local hid = input(vx, vz)
	hid.player.hidden = true
	run(frank, Guards.LoseSightAfter + 0.5, hid)
	A.eq(frank.state, "Search", "lost you while you hid")
	-- not hunting (asleep at the counter): spotting you is an ordinary chase, he can lose you
	local calm = GuardBrain.new(Guards.Frank)
	GuardBrain.setState(calm, "Chase")
	calm.target = { x = calm.x, z = calm.z + 2 }
	run(calm, Guards.LoseSightAfter + 0.5, input(vx, vz))
	A.eq(calm.state, "Search", "only relentless while hunting")
	-- calm again: he walks back to his hot dogs
	GuardBrain.setPost(frank, frank.post, false)
	run(frank, 30, input(nil))
	A.eq(frank.state, "Eat", "back behind the counter")
end
