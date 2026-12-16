--!strict
-- The five nights (DESIGN.md §2 "Samma bank blir aldrig likadan"). One is rolled per heist with
-- equal chance; the first heist ever is always Normal Night. Admins can pick the next one.

export type Night = {
	id: string,
	name: string,
	text: string, -- one short line on the pre-heist card
	viewMul: number?, -- guards' and the camera's view range
	pizzaSeconds: number?, -- Gary and Ron eat at the shop counter this long
	waxRoom: string?, -- you and the guards slide in this room
	extraLoot: { [string]: { [string]: number } }?, -- room -> size -> count
	ronAwake: boolean?, -- Big Ron patrols from the start
}

local Nights = {
	Default = "Normal",
	List = {
		{ id = "Normal", name = "Normal Night", text = "Nothing special. Or is it?" },
		{ id = "Blackout", name = "Blackout", text = "Lights out! Guards see 30% less.", viewMul = 0.7 },
		{
			id = "Pizza",
			name = "Pizza Night",
			text = "Gary and Ron eat pizza in the shop for the first minute.",
			pizzaSeconds = 60,
		},
		{
			id = "Wax",
			name = "Fresh Floor Wax",
			text = "Slippery hallway! You and the guards slide.",
			waxRoom = "Hallway",
		},
		{
			id = "Auction",
			name = "Auction Day",
			text = "Two extra big items in storage, but Big Ron is awake.",
			extraLoot = { Storage = { Large = 2 } },
			ronAwake = true,
		},
	} :: { Night },
}

function Nights.get(id: string): Night?
	for _, n in Nights.List do
		if n.id == id then
			return n
		end
	end
	return nil
end

return Nights
