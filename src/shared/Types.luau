--!strict
-- Shared types for remotes.

-- One loot item as the client sees it (positions are bank-local x, z).
export type ItemView = { id: number, kind: string, x: number, z: number, value: number }

export type HeistBegin = {
	id: number,
	origin: { number }, -- world x, y, z of the bank's corner
	items: { ItemView },
	guards: { { id: string, name: string, color: { number } } },
	night: string,
	first: boolean,
	k: number,
	capacity: number,
}

-- guards: { { id, x, z, yaw, state, meter } } (GuardBrain.snapshot)
export type HeistTick = {
	guards: { { any } },
	alarm: number,
	alarmMax: number,
	police: number?, -- seconds until the police arrive (nil = not coming)
	van: number, -- current van value
	time: number, -- seconds since the heist started
}

-- kind: "item" (state change), "thrown", "loaded", "caught", "spotted", "alarm"
export type HeistEvent = { [string]: any }

export type ResultLine = { name: string, value: number, bonus: number }

export type HeistResult = {
	id: number,
	lines: { ResultLine },
	gross: number,
	policeTook: number,
	capped: number,
	minimumAdded: number,
	total: number,
	rep: number,
	k: number,
	police: boolean,
	reason: string, -- "drive" | "police" | "left"
}

return {}
