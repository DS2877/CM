--!strict
-- Gadgets (DESIGN.md §2 "Prylar"). You pick one before each heist and use it once. Free once
-- unlocked by Rep.

export type Gadget = {
	id: string,
	name: string,
	icon: string,
	rep: number, -- Rep needed to unlock
	text: string,
	seconds: number,
	radius: number?, -- Smoke Bomb: guards within this see nothing
	maxSlots: number?, -- Fake Mustache: only fools them while you carry this much at most
}

local Gadgets = {
	Default = "SmokeBomb",
	List = {
		{
			id = "SmokeBomb",
			name = "Smoke Bomb",
			icon = "💨",
			rep = 0,
			seconds = 4,
			radius = 12,
			text = "Guards within 12 studs see nothing for 4 s",
		},
		{
			id = "Mustache",
			name = "Fake Mustache",
			icon = "🥸",
			rep = 20,
			seconds = 20,
			maxSlots = 2,
			text = "Guards think you work here for 20 s (carry 2 or less)",
		},
		{
			id = "Skateboard",
			name = "Skateboard",
			icon = "🛹",
			rep = 60,
			seconds = 5,
			text = "Full speed for 5 s, however much you carry",
		},
	} :: { Gadget },
}

function Gadgets.get(id: string): Gadget?
	for _, g in Gadgets.List do
		if g.id == id then
			return g
		end
	end
	return nil
end

return Gadgets
