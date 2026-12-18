--!strict
-- Guard thinking (DESIGN.md §2 "Vakterna"): states, sight lines and movement.
-- Pure module: bank geometry (BankGeo) and Config/Guards are passed in, so Lune tests can run it.
--
--   Patrol -> Suspicious ("?" fills) -> Chase ("!") -> Search -> Patrol
--   Any noise -> Investigate.  A thrown item -> Rescue (always before chasing you).
--   A guard with a post (Steve's desk, Ron's chair) walks back to it when calm and sits there
--   (Sleep / Seated / Eat) until he is woken. Sleep sees nothing; Seated / Eat see a short way.

-- Roblox: sibling ModuleScript. Lune (tests, tools/simulate): file next to this one.
local BankGeo = if script then require(script.Parent.BankGeo) else (require :: any)("./BankGeo")

export type State =
	"Patrol"
	| "Suspicious"
	| "Chase"
	| "Investigate"
	| "Rescue"
	| "Search"
	| "Sleep"
	| "Seated"
	| "Eat"

export type Post = { x: number, z: number, yaw: number, state: string }

export type Point = { x: number, z: number }

export type Guard = {
	id: string,
	name: string,
	x: number,
	z: number,
	yaw: number, -- radians; facing direction is (sin yaw, cos yaw) in (x, z)
	state: State,
	timer: number,
	meter: number, -- suspicion 0..1 ("?")
	grace: number,
	route: { Point },
	routeIndex: number,
	path: { Point }?,
	pathGoal: Point?,
	repath: number,
	target: Point?, -- where Investigate / Rescue / Chase is heading
	lostFor: number,
	rescueId: number?,
	post: Post?, -- where he sits while not awake
	awake: boolean, -- false: goes back to his post when calm
	blind: number, -- seconds left of seeing nothing (smoke bomb)
	hearsOnlyRoom: string?,
	searchTime: number?,
	checkRolled: boolean, -- rolled for "check the nearest hiding spot" in this search
	checkSpot: number?, -- index of the hiding spot he walks to
	slip: boolean, -- standing on wax this tick
	range: number, -- view range this tick (for clients)
	chaseSpeed: number?, -- overrides cfg.ChaseSpeed (Frank is slower)
	relentless: boolean, -- while awake and chasing he always knows where you are (unless you hide)
}

export type PlayerInput = {
	x: number,
	z: number,
	slots: number,
	hidden: boolean, -- can't be seen: just caught, hiding, or in a working disguise
	hideSpot: number?, -- index of the hiding spot you're in
}

export type Noise = { x: number, z: number, radius: number, itemId: number? }

export type Input = {
	player: PlayerInput?,
	detect: number, -- view range multiplier from the stack (HeistRules.detectMultiplier)
	speedMul: number, -- from the alarm
	noises: { Noise },
	hideSpots: { Point }?,
	waxRoom: string?, -- Fresh Floor Wax: guards slip in this room
	rng: (() -> number)?, -- 0..1 (tests pass a fixed one)
}

export type Event = {
	kind: "chase" | "caught" | "rescued",
	guard: string,
	itemId: number?,
	fromHide: boolean?, -- pulled out of a hiding spot
}

local GuardBrain = {}

local function angleDiff(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	if d > math.pi then
		d -= 2 * math.pi
	end
	return d
end

local function yawTo(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

local function isPost(state: State): boolean
	return state == "Sleep" or state == "Seated" or state == "Eat"
end

function GuardBrain.new(def: any): Guard
	local route: { Point } = {}
	for _, p in def.route do
		table.insert(route, { x = p[1], z = p[2] })
	end
	local post = def.post
	local startState: State = if post then post.state else "Patrol"
	return {
		id = def.id,
		name = def.name,
		x = def.start[1],
		z = def.start[2],
		yaw = if post then post.yaw else 0,
		state = startState,
		timer = 0,
		meter = 0,
		grace = 0,
		route = route,
		routeIndex = 1,
		path = nil,
		pathGoal = nil,
		repath = 0,
		target = nil,
		lostFor = 0,
		rescueId = nil,
		post = if post then { x = post.x, z = post.z, yaw = post.yaw, state = post.state } else nil,
		awake = post == nil,
		blind = 0,
		hearsOnlyRoom = def.hearsOnlyRoom,
		searchTime = def.searchTime,
		checkRolled = false,
		checkSpot = nil,
		slip = false,
		range = 0,
		chaseSpeed = def.chaseSpeed,
		relentless = def.relentless == true,
	}
end

-- How far this guard sees right now (before the stack multiplier).
function GuardBrain.viewRange(g: Guard, cfg: any): number
	if g.blind > 0 or g.state == "Sleep" then
		return 0
	end
	if g.state == "Seated" or g.state == "Eat" then
		return cfg.ViewRange * cfg.SeatedViewMul
	end
	return cfg.ViewRange
end

-- Can this guard see the point? Range grows with the player's stack (`detect`).
function GuardBrain.canSee(g: Guard, geo: any, cfg: any, px: number, pz: number, detect: number): boolean
	local dx, dz = px - g.x, pz - g.z
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > GuardBrain.viewRange(g, cfg) * detect then
		return false
	end
	if dist > 0.5 then
		local half = math.rad(cfg.ViewAngle) / 2
		if math.abs(angleDiff(yawTo(dx, dz), g.yaw)) > half then
			return false
		end
	end
	return BankGeo.lineOfSight(geo, g.x, g.z, px, pz)
end

local function turnTowards(g: Guard, yaw: number, cfg: any, dt: number)
	local d = angleDiff(yaw, g.yaw)
	local maxStep = math.rad(cfg.TurnSpeed) * dt * (if g.slip then cfg.WaxTurnMul else 1)
	g.yaw += math.clamp(d, -maxStep, maxStep)
end

local function nearestRouteIndex(g: Guard): number
	local best, bestD = 1, math.huge
	for i, p in g.route do
		local d = (p.x - g.x) ^ 2 + (p.z - g.z) ^ 2
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

local function setState(g: Guard, state: State)
	g.state = state
	g.timer = 0
	g.path = nil
	g.pathGoal = nil
	if state == "Patrol" then
		g.routeIndex = nearestRouteIndex(g)
		g.meter = 0
		g.target = nil
		g.rescueId = nil
	elseif state ~= "Suspicious" then
		g.meter = if state == "Chase" then 1 else 0
	end
	g.grace = 0
	if state ~= "Chase" then
		g.lostFor = 0
	end
	g.checkRolled = false
	g.checkSpot = nil
	local post = g.post
	if isPost(state) and post then
		g.yaw = post.yaw
	end
end

-- Walk towards (tx, tz) along a door path. Returns true when there.
local function moveTo(
	g: Guard,
	geo: any,
	cfg: any,
	tx: number,
	tz: number,
	speed: number,
	dt: number
): boolean
	-- Outside the bank (the street): guards stop just inside the nearest exterior door.
	if not BankGeo.roomAt(geo, tx, tz) then
		tx, tz = BankGeo.nearestExit(geo, tx, tz)
	end
	g.repath -= dt
	local goal = g.pathGoal
	if not g.path or not goal or g.repath <= 0 or (goal.x - tx) ^ 2 + (goal.z - tz) ^ 2 > 1 then
		g.path = BankGeo.path(geo, g.x, g.z, tx, tz) or { { x = tx, z = tz } }
		g.pathGoal = { x = tx, z = tz }
		g.repath = cfg.RepathEvery
	end
	local path = g.path :: { Point }
	local budget = speed * dt
	while budget > 0 and #path > 0 do
		local p = path[1]
		local dx, dz = p.x - g.x, p.z - g.z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist <= cfg.ArriveDistance then
			table.remove(path, 1)
			if #path == 0 then
				g.x, g.z = p.x, p.z
			end
		else
			local step = math.min(budget, dist)
			g.x += dx / dist * step
			g.z += dz / dist * step
			budget -= step
			turnTowards(g, yawTo(dx, dz), cfg, dt)
			if step >= dist then
				table.remove(path, 1)
			end
		end
	end
	return #path == 0
end

-- The player grabbed the item this guard was going to rescue: give up on it.
function GuardBrain.forgetItem(g: Guard, itemId: number)
	if g.state == "Rescue" and g.rescueId == itemId then
		setState(g, "Search")
	end
end

-- Admin / tests: force a state.
function GuardBrain.setState(g: Guard, state: State)
	setState(g, state)
end

-- Ron at alarm 2, Auction Day, the end of pizza: stop going back to the post and patrol.
function GuardBrain.wake(g: Guard)
	g.awake = true
	if isPost(g.state) then
		setState(g, "Patrol")
	end
end

-- Give the guard a new post (or none). If he's sitting at the old one, he gets up and walks.
function GuardBrain.setPost(g: Guard, post: Post?, awake: boolean?)
	g.post = post
	if awake ~= nil then
		g.awake = awake
	end
	if isPost(g.state) then
		setState(g, "Patrol")
	end
end

-- Frank: you lifted his Golden Hot Dog. He knows where you are and comes running.
-- Returns true if he started a chase now. A rescue (eating a thrown hot dog) always comes first.
function GuardBrain.hunt(g: Guard, x: number, z: number): boolean
	g.awake = true
	if g.state == "Chase" or g.state == "Rescue" then
		return false
	end
	setState(g, "Chase")
	g.target = { x = x, z = z }
	return true
end

-- Smoke bomb: sees nothing for `seconds`.
function GuardBrain.blind(g: Guard, seconds: number)
	g.blind = math.max(g.blind, seconds)
end

local function nearestSpot(g: Guard, spots: { Point }): number?
	local best, bestD = nil, math.huge
	for i, p in spots do
		local d = (p.x - g.x) ^ 2 + (p.z - g.z) ^ 2
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best
end

-- One tick. Returns what happened (the server raises the alarm, catches the player, etc.).
function GuardBrain.step(g: Guard, dt: number, geo: any, cfg: any, input: Input): { Event }
	local events: { Event } = {}
	local player = input.player

	g.blind = math.max(0, g.blind - dt)
	g.slip = input.waxRoom ~= nil and BankGeo.roomAt(geo, g.x, g.z) == input.waxRoom

	-- 1) Noises. A thrown item always wins: guards rescue the loot before chasing you.
	for _, noise in input.noises do
		local d = math.sqrt((noise.x - g.x) ^ 2 + (noise.z - g.z) ^ 2)
		local hears = d <= noise.radius
		if hears and g.hearsOnlyRoom then
			hears = BankGeo.roomAt(geo, noise.x, noise.z) == g.hearsOnlyRoom
		end
		if hears then
			if noise.itemId then
				if g.state ~= "Rescue" then
					setState(g, "Rescue")
					g.rescueId = noise.itemId
					g.target = { x = noise.x, z = noise.z }
				end
			elseif g.state == "Sleep" then
				-- woken up: looks around (Steve: 10 s), then goes back to sleep
				setState(g, "Search")
			elseif
				g.state == "Patrol"
				or g.state == "Search"
				or g.state == "Investigate"
				or g.state == "Seated"
				or g.state == "Eat"
			then
				setState(g, "Investigate")
				g.target = { x = noise.x, z = noise.z }
			end
		end
	end

	local sees = false
	if player and not player.hidden and g.blind <= 0 then
		sees = GuardBrain.canSee(g, geo, cfg, player.x, player.z, input.detect)
	end
	g.range = GuardBrain.viewRange(g, cfg)
	local walk = cfg.PatrolSpeed * input.speedMul
	local run = (g.chaseSpeed or cfg.ChaseSpeed) * input.speedMul * (if g.slip then cfg.WaxChaseMul else 1)

	-- 2) Seeing you interrupts calm states
	if
		sees
		and (
			g.state == "Patrol"
			or g.state == "Investigate"
			or g.state == "Search"
			or g.state == "Seated"
			or g.state == "Eat"
		)
	then
		setState(g, "Suspicious")
	end

	local state = g.state
	local post = g.post
	if state == "Patrol" and post and not g.awake then
		-- calm and not awake: back to the chair / desk / pizza
		if moveTo(g, geo, cfg, post.x, post.z, walk, dt) then
			setState(g, post.state :: State)
		end
	elseif state == "Patrol" then
		local p = g.route[g.routeIndex]
		if p and moveTo(g, geo, cfg, p.x, p.z, walk, dt) then
			g.routeIndex = g.routeIndex % #g.route + 1
			g.path = nil
		end
	elseif isPost(state) then
		if post then
			g.yaw = post.yaw
		end
	elseif state == "Suspicious" then
		if sees and player then
			local dx, dz = player.x - g.x, player.z - g.z
			turnTowards(g, yawTo(dx, dz), cfg, dt)
			local dist = math.sqrt(dx * dx + dz * dz)
			local fill = if dist < cfg.CloseRange then cfg.SuspicionTimeClose else cfg.SuspicionTime
			g.meter = math.min(1, g.meter + dt / fill)
			g.target = { x = player.x, z = player.z }
			if g.meter >= 1 then
				g.grace += dt
				if g.grace >= cfg.ChaseGrace then
					setState(g, "Chase")
					g.target = { x = player.x, z = player.z }
					table.insert(events, { kind = "chase", guard = g.id })
				end
			end
		else
			g.grace = 0
			g.meter -= cfg.SuspicionDecay * dt
			if g.meter <= 0 then
				setState(g, "Patrol")
			end
		end
	elseif state == "Chase" then
		if player and (sees or (g.relentless and g.awake and not player.hidden and g.blind <= 0)) then
			g.target = { x = player.x, z = player.z }
			g.lostFor = 0
		else
			g.lostFor += dt
		end
		local t = g.target
		if t then
			moveTo(g, geo, cfg, t.x, t.z, run, dt)
		end
		if
			player
			and not player.hidden
			and g.blind <= 0
			and (player.x - g.x) ^ 2 + (player.z - g.z) ^ 2 <= cfg.CatchRange ^ 2
			and BankGeo.lineOfSight(geo, g.x, g.z, player.x, player.z)
		then
			table.insert(events, { kind = "caught", guard = g.id })
			setState(g, "Search")
		elseif g.lostFor >= cfg.LoseSightAfter then
			setState(g, "Search")
		end
	elseif state == "Investigate" then
		local t = g.target
		if not t or moveTo(g, geo, cfg, t.x, t.z, walk, dt) then
			g.timer += dt
			if g.timer >= cfg.InvestigateStand then
				setState(g, "Patrol")
			end
		end
	elseif state == "Rescue" then
		local t = g.target
		if not t or moveTo(g, geo, cfg, t.x, t.z, run, dt) then
			g.timer += dt
			if g.timer >= cfg.RescueStand then
				table.insert(events, { kind = "rescued", guard = g.id, itemId = g.rescueId })
				setState(g, "Patrol")
			end
		end
	elseif state == "Search" then
		-- once per search: maybe go and check the nearest hiding spot
		local spots = input.hideSpots
		if not g.checkRolled then
			g.checkRolled = true
			local roll = if input.rng then input.rng() else math.random()
			if spots and #spots > 0 and roll < cfg.CheckHideChance then
				g.checkSpot = nearestSpot(g, spots)
			end
		end
		local check = g.checkSpot
		if check and spots then
			local spot = spots[check]
			if moveTo(g, geo, cfg, spot.x, spot.z, walk, dt) then
				g.checkSpot = nil
				if player and player.hideSpot == check then
					table.insert(events, { kind = "caught", guard = g.id, fromHide = true })
					setState(g, "Search")
					g.checkRolled = true
				end
			end
		else
			g.yaw += math.rad(cfg.SearchTurnSpeed) * dt
			g.timer += dt
			if g.timer >= (g.searchTime or cfg.SearchTime) then
				setState(g, "Patrol")
			end
		end
	end
	return events
end

-- Compact snapshot for clients: { id, x, z, yaw, state, meter, range }
-- range = how far the cone reaches before the stack multiplier (0 = sees nothing).
function GuardBrain.snapshot(g: Guard): { any }
	return {
		g.id,
		math.floor(g.x * 10 + 0.5) / 10,
		math.floor(g.z * 10 + 0.5) / 10,
		math.floor(g.yaw * 100 + 0.5) / 100,
		g.state,
		math.floor(g.meter * 100 + 0.5) / 100,
		math.floor(g.range * 10 + 0.5) / 10,
	}
end

return GuardBrain
