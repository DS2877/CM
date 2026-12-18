--!strict
-- Shared types for remotes.

-- One loot item as the client sees it (positions are bank-local x, z).
export type ItemView = { id: number, kind: string, x: number, z: number, value: number }

export type HeistBegin = {
	id: number,
	origin: { number }, -- world x, y, z of the bank's corner
	items: { ItemView },
	guards: { { id: string, name: string, color: { number }, scale: number } },
	cams: { { id: string, x: number, z: number } },
	night: { id: string, name: string, text: string },
	first: boolean,
	k: number,
	capacity: number,
	card: boolean, -- show the pre-heist card (night, gadget, GO!) and wait for GO!
	gadgets: { { id: string, unlocked: boolean } },
	gadget: string, -- last picked
	helpers: { { id: string, free: boolean } }, -- crew members you own (free = can come along)
	helper: string, -- last picked ("" = nobody)
	stars: number, -- wanted stars (4: Ron awake, 5: alarm starts at 1)
	locks: { [string]: number }, -- locked door id -> hits needed
	keycard: boolean, -- the keycard lies on Steve's desk
	pizza: boolean,
	boss: boolean, -- Frank's heist
}

-- guards: { { id, x, z, yaw, state, meter, range } } (GuardBrain.snapshot)
-- cams: { { id, yaw, meter, cooling, blind } } (SecurityCam.snapshot)
export type HeistTick = {
	guards: { { any } },
	cams: { { any } },
	alarm: number,
	alarmMax: number,
	police: number?, -- seconds until the police arrive (nil = not coming)
	van: number, -- current van value
	time: number, -- seconds since the heist started
}

-- kind: "item" (state change), "thrown", "loaded", "caught", "spotted", "alarm", "police",
-- "wake", "camera", "door", "lock", "lockMiss", "lockCancel", "keycard", "hide", "gadget",
-- "gadgetOver", "pizzaOver", "frank" (text, hunt: Frank shouts; hunt = he's coming for you)
export type HeistEvent = { [string]: any }

export type ResultLine = { name: string, value: number, bonus: number }

export type HeistResult = {
	id: number,
	lines: { ResultLine },
	gross: number,
	policeTook: number,
	closeCall: number,
	night: string,
	capped: number,
	minimumAdded: number,
	total: number,
	rep: number,
	k: number,
	police: boolean,
	reason: string, -- "drive" | "police" | "left"
	trophies: { string }, -- dream loot kinds that are new in your trophy room
	bossWon: boolean, -- the Golden Hot Dog made it home: the block is yours
}

-- kind "income": amounts { [businessId] = $ } earned since the last one (only a visual)
-- kind "level": id, level, tier, tierUp (a business got a level after you bought it)
-- kind "gear": id, level
-- kind "welcome": cash, rep, seconds, jobs { { Member, Text, Cash, Trophy } } (the welcome card)
-- kind "collected": cash (you pressed COLLECT)
-- kind "joined": id (a crew member joined you)
-- kind "bossWon": (you beat Frank: play the end scene, then tell the server BossSceneDone)
export type CityEvent = { [string]: any }

return {}
