--!strict
-- Guards (DESIGN.md §2 "Vakterna"). Speeds in studs/s, times in seconds, angles in degrees.

export type GuardDef = {
	id: string,
	name: string,
	start: { number }, -- x, z
	route: { { number } }, -- patrol waypoints (x, z), walked in a loop
	color: { number }, -- uniform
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

	-- M1: only Gary. Steve and Ron come in M2.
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
	} :: { GuardDef },
}

return Guards
