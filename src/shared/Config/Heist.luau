--!strict
-- Heist balance (DESIGN.md §2 and §4). Every number the heist uses lives here.
-- Pure data (no Roblox APIs) so Lune tests and tools/simulate can read it.

local Heist = {
	-- Heist value K = max(BaseValue, IncomeMinutes * income per minute). Locked when the heist starts.
	BaseValue = 150,
	IncomeMinutes = 20,
	CapFraction = 2.0, -- a heist pays at most 200 % of K, alarm bonus included
	FirstHeistMinimum = 120, -- the very first heist always pays at least this (enough for the Hot Dog Stand)

	-- Rep per heist
	RepPerHeist = 10,
	RepNeverChased = 5,

	-- The stack on your back
	BaseSpeed = 16, -- studs/s with nothing on your back
	MinSpeed = 6,
	DetectPerSlot = 0.04, -- guards see you 4 % further per carried slot

	-- Gear steps (index 1 = no upgrade bought). DESIGN.md §4 "Egna uppgraderingar".
	Backpack = { 8, 10, 12, 14 }, -- slots you can carry
	Sneakers = { 0.5, 0.45, 0.4, 0.35 }, -- speed lost per carried slot
	GearPrices = { 250, 1500, 8000 }, -- price of step 1, 2, 3

	-- Alarm 0..5
	AlarmMax = 5,
	AlarmEverySeconds = 40,
	AlarmBonus = { [0] = 0, [1] = 0, [2] = 0, [3] = 0.2, [4] = 0.4, [5] = 0.6 } :: { [number]: number },
	GuardSpeedAtAlarm = { [4] = 1.1, [5] = 1.1 } :: { [number]: number },
	PoliceSeconds = 30, -- at alarm 5 the police arrive after this
	PoliceTakesVan = 0.5, -- share of the van's load the police take if you're still there

	-- The first heist ever: only Gary, the alarm stops at 2 and the police never come
	FirstHeistAlarmMax = 2,

	-- Actions (server checks the distances, client uses them for the button)
	GrabRange = 7,
	VanRange = 10, -- LOAD VAN / DRIVE! from this close to the van's back doors
	ThrowDistance = 14,
	ThrowNoise = 18, -- guards within this hear the throw and go rescue the item
	CaughtImmunity = 3, -- after being thrown out, guards can't see you for this long
	HideRange = 4, -- HIDE from this close to a hiding spot
	KeycardRange = 6,

	-- Lock picking (DESIGN.md §2 "Lås"): a marker slides back and forth, tap in the green zone.
	-- The server runs the marker from server time; the client draws the same formula.
	LockRange = 6, -- PICK LOCK from this close to the door
	LockPeriod = 1.4, -- seconds for the marker to go there and back
	LockZone = 0.3, -- green zone width (fraction of the bar) on the first hit
	LockShrink = 0.035, -- the zone shrinks this much per hit
	LockMinZone = 0.14,
	LockLatency = 0.25, -- a tap counts if the marker was green at any moment this long before it
	LockNoise = 24, -- a miss is heard this far away

	-- CLOSE CALL: drive off with less than this many seconds before the police: +10 %
	CloseCallSeconds = 5,
	CloseCallBonus = 0.1,

	-- Pre-heist card (night, gadget, GO!). The server waits this long for GO! before starting.
	CardTimeout = 45,

	-- Running the heist
	TickRate = 10, -- server heist/guard ticks per second
	StartTimeout = 6, -- seconds to wait for the client to build the bank before teleporting anyway
	SlotSpacing = 400, -- each running heist gets its own spot in the world, this far apart
	SlotBaseX = 3000, -- first heist slot (far away from the city)
	MaxSlots = 16,
	-- Anti-cheat: max studs a player may move per second (averaged over half a second)
	MaxStudsPerSecond = 45,

	-- Camera during a heist (looks down at you from behind, so vision cones are readable)
	CameraHeight = 34,
	CameraBack = 24,
	CameraFov = 58,

	-- The van rolls up and you hop out (DESIGN.md: a heist starts within 10 s of the button).
	-- The server keeps you still and unseen this long after the start.
	IntroSeconds = 3,

	-- Rate limits (actions per second, burst)
	Limits = {
		Start = { rate = 0.5, burst = 2 },
		Ready = { rate = 1, burst = 3 },
		Grab = { rate = 6, burst = 6 },
		Throw = { rate = 3, burst = 3 },
		Load = { rate = 3, burst = 3 },
		Drive = { rate = 1, burst = 2 },
		Hide = { rate = 3, burst = 3 },
		Lock = { rate = 6, burst = 4 },
		Gadget = { rate = 2, burst = 2 },
		Admin = { rate = 5, burst = 10 },
		Buy = { rate = 4, burst = 6 },
	},
}

return Heist
