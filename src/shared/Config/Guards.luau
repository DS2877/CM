--!strict
-- Guards (DESIGN.md §2 "Vakterna"). Speeds in studs/s, times in seconds, angles in degrees.

local Bank = if script then require(script.Parent.Bank) else (require :: any)("./Bank")

-- A post is where a guard sits or sleeps while he isn't awake (Steve's desk, Ron's chair, the
-- pizza table). state: "Sleep" sees nothing, "Seated" / "Eat" see only SeatedViewMul as far.
export type Post = { x: number, z: number, yaw: number, state: string }

export type GuardDef = {
	id: string,
	name: string,
	start: { number }, -- x, z
	route: { { number } }, -- patrol waypoints (x, z), walked in a loop once awake
	color: { number }, -- uniform
	scale: number?, -- body size (Big Ron is big)
	post: Post?, -- sits/sleeps here until woken (Ron: alarm WakeAtAlarm)
	wakeAtAlarm: number?,
	hearsOnlyRoom: string?, -- only hears noises in this room (Sleepy Steve)
	searchTime: number?, -- overrides SearchTime
	chaseSpeed: number?, -- overrides ChaseSpeed
	relentless: boolean?, -- while chasing he always knows where you are (Frank)
}

export type CameraDef = {
	id: string,
	x: number,
	z: number,
	yaw: number, -- middle of the sweep, radians (facing (sin yaw, cos yaw))
	sweep: number, -- degrees to each side
}

local Guards = {
	PatrolSpeed = 8,
	ChaseSpeed = 14.5,
	TurnSpeed = 540, -- degrees per second when turning to face something

	ViewRange = 22,
	ViewAngle = 70, -- full cone width

	SuspicionTime = 0.9, -- seconds of seeing you before "?" is full
	SuspicionTimeClose = 0.35, -- ... when you're closer than CloseRange
	CloseRange = 8,
	SuspicionDecay = 0.6, -- "?" drains this much per second when you're out of sight
	ChaseGrace = 0.2, -- extra seconds the server waits before a chase starts (covers phone lag)

	InvestigateStand = 4, -- stands at the noise this long
	RescueStand = 2.5, -- takes care of a thrown item this long
	LoseSightAfter = 4, -- chase ends after this long without seeing you
	SearchTime = 5, -- looks around this long before going back on patrol
	SearchTurnSpeed = 120, -- degrees per second while looking around
	CatchRange = 3, -- caught when a chasing guard is this close

	ArriveDistance = 0.6,
	RepathEvery = 0.5,

	-- Posts and sleepers
	SeatedViewMul = 0.35, -- a seated / eating guard is busy: he sees this fraction as far
	CheckHideChance = 0.25, -- a searching guard checks the nearest hiding spot this often

	-- Fresh Floor Wax night: in the waxed room guards turn slowly and slip when they run
	WaxTurnMul = 0.25,
	WaxChaseMul = 0.8,

	-- The first heist ever has only these guards
	FirstHeistRoster = { "Gary" },

	-- Security camera in the hallway (DESIGN.md §2 "Pantbanken")
	Camera = {
		ViewRange = 20,
		ViewAngle = 36,
		SeeTime = 1, -- seconds in the light before the alarm goes up
		Cooldown = 15, -- at most once per this many seconds
		Decay = 2, -- meter drains this fast when you're out of the light
		Period = 6, -- seconds for one full sweep back and forth
		FastPeriod = 3.5, -- from FastAtAlarm
		FastAtAlarm = 3,
	},
	Cameras = {
		{ id = "Cam", x = 71, z = 28, yaw = -math.pi / 2, sweep = 38 },
	} :: { CameraDef },

	-- Pizza Night: Gary and Ron eat at the shop counter first
	PizzaPosts = {
		Gary = { x = 14.5, z = 11.5, yaw = math.pi / 2, state = "Eat" },
		Ron = { x = 29.5, z = 11.5, yaw = -math.pi / 2, state = "Eat" },
	} :: { [string]: Post },

	Roster = {
		{
			id = "Gary",
			name = "Gary",
			start = { 8, 6 },
			color = { 50, 80, 160 },
			route = {
				{ 8, 6 },
				{ 36, 6 },
				{ 36, 18 },
				{ 22, 19 },
				{ 22, 28 },
				{ 64, 28 },
				{ 6, 28 },
				{ 22, 28 },
				{ 22, 19 },
				{ 8, 18 },
			},
		},
		{
			-- Sleeps at his desk. Wakes up from noise in the office, looks around 10 s, sleeps again.
			id = "Steve",
			name = "Sleepy Steve",
			start = { 60, 18 },
			color = { 110, 150, 90 },
			post = { x = 60, z = 18, yaw = math.pi, state = "Sleep" },
			hearsOnlyRoom = "Office",
			searchTime = 10,
			route = { { 60, 18 } },
		},
		{
			-- Sits in storage with his back to the room until the alarm reaches 2, then patrols
			-- storage and the hallway.
			id = "Ron",
			name = "Big Ron",
			start = { 26, 53 },
			color = { 150, 70, 70 },
			scale = 1.25,
			post = { x = 26, z = 53, yaw = 0, state = "Seated" },
			wakeAtAlarm = 2,
			route = {
				{ 26, 50 },
				{ 36, 44 },
				{ 36, 37 },
				{ 22, 36 },
				{ 22, 28 },
				{ 40, 28 },
				{ 22, 28 },
				{ 22, 36 },
				{ 8, 40 },
				{ 8, 50 },
			},
		},
	} :: { GuardDef },

	-- Frank the Hot Dog Baron (boss heist only). Eats behind the shop counter until you lift his
	-- Golden Hot Dog, then he always knows where you are. Slower than you, unless you carry a lot.
	-- He stops for every thrown item; thrown hot dogs he eats on the spot.
	Frank = {
		id = "Frank",
		name = "Frank",
		start = { 22, 15 },
		color = { 255, 200, 60 },
		scale = 1.45,
		post = { x = 22, z = 15, yaw = math.pi, state = "Eat" },
		route = { { 22, 15 } },
		chaseSpeed = 10.5,
		relentless = true,
		searchTime = 3,
	} :: GuardDef,
}

-- Routes, posts and cameras are drawn on the same grid as Config/Bank and scaled the same way.
do
	local S = Bank.Scale
	local function post(p: Post?)
		if p then
			p.x, p.z = p.x * S, p.z * S
		end
	end
	local all = table.clone(Guards.Roster)
	table.insert(all, Guards.Frank)
	for _, g in all do
		g.start = { g.start[1] * S, g.start[2] * S }
		for i, w in g.route do
			g.route[i] = { w[1] * S, w[2] * S }
		end
		post(g.post)
	end
	for _, p in Guards.PizzaPosts do
		post(p)
	end
	for _, c in Guards.Cameras do
		c.x, c.z = c.x * S, c.z * S
	end
end

return Guards
