--!strict
-- Your crew and the wanted stars (DESIGN.md §3 "Gänget", "Medan du är borta", "Efterlyst").
-- Every member does one thing at a time: run a business, go on a job or come on a heist.

export type Member = {
	id: string,
	name: string,
	icon: string,
	color: { number }, -- shirt
	skin: { number },
	hair: { number },
	scale: number, -- body size (Bosse is big, Mimmi is small)
	unlockHeists: number, -- heists done before they join
	unlockRep: number, -- Rep needed before they join
	heistText: string, -- what they do on a heist with you
	quote: string, -- what they say when they join
	extraSlots: number, -- on a heist: you carry this many more slots
	xray: boolean, -- on a heist: you see guards through walls
}

export type Job = {
	id: string,
	label: string, -- on the button
	minutes: number, -- how long it takes
	incomeMinutes: number, -- pays this many minutes of your total income
}

local Crew = {
	Members = {
		{
			id = "Bosse",
			name = "Bosse",
			icon = "🧔",
			color = { 255, 120, 60 },
			skin = { 255, 205, 160 },
			hair = { 140, 80, 40 },
			scale = 1.25,
			unlockHeists = 1,
			unlockRep = 0,
			heistText = "Big and kind. You carry 2 more slots.",
			quote = "I can cook. Sort of.",
			extraSlots = 2,
			xray = false,
		},
		{
			id = "Mimmi",
			name = "Mimmi",
			icon = "👧",
			color = { 120, 200, 255 },
			skin = { 250, 210, 170 },
			hair = { 250, 200, 60 },
			scale = 0.8,
			unlockHeists = 0,
			unlockRep = 40,
			heistText = "Small and quick. You see guards through walls.",
			quote = "I'm small. Nobody ever sees me coming.",
			extraSlots = 0,
			xray = true,
		},
	} :: { Member },

	BusinessBonus = 0.5, -- a business run by a crew member earns 50 % more (also offline)

	Jobs = {
		{ id = "Short", label = "30 min", minutes = 30, incomeMinutes = 15 },
		{ id = "Medium", label = "2 h", minutes = 120, incomeMinutes = 50 },
		{ id = "Long", label = "8 h", minutes = 480, incomeMinutes = 180 },
	} :: { Job },
	JobDreamChance = 0.1, -- chance that a job also brings home a new dream loot (a trophy)
	JobMinIncomePerMinute = 3, -- a job pays as if you earned at least this (new players earn $0)

	-- What happened on the job (never fails, but often goes funny). {name} = the crew member.
	Reports = {
		"{name} stole the wrong painting. It was worth double.",
		"{name} got lost in the museum gift shop and bought every postcard.",
		"{name} hid in a laundry basket for three hours. Very clean now.",
		"{name} tricked a guard with a fake moustache made of spaghetti.",
		"{name} carried a piano down twelve floors. It was the wrong piano.",
		"{name} won a staring contest with a security camera.",
		"{name} sneaked in with a group of tourists and got a free tour.",
		"{name} took a nap in the vault. Nobody noticed.",
		"{name} swapped a golden statue for a chocolate one. Took a bite first.",
		"{name} escaped on a stolen ice cream truck. Ate the evidence.",
		"{name} found a secret door behind a bookshelf. It was a bathroom.",
		"{name} disguised as a potted plant. A guard watered them.",
		"{name} brought back a crown, two clocks and a confused parrot.",
		"{name} slipped on a banana peel and slid right past the lasers.",
		"{name} made friends with the guard dog. Its name is Muffin.",
		"{name} robbed a cheese shop. The van smells amazing.",
		"{name} forgot the plan, improvised, and it worked even better.",
		"{name} squeezed through the air vent. Got stuck. Got unstuck. Got paid.",
		"{name} sold a fake treasure map to a real pirate.",
		"{name} tiptoed past a sleeping guard who was snoring in tune.",
		"{name} stole a whole bouncy castle. It is still bouncing.",
		"{name} counted the loot twice. Got a different number both times.",
		"{name} wore roller skates to the heist. Fastest getaway ever.",
		"{name} borrowed a museum's dinosaur bone. Will give it back. Maybe.",
		"{name} sneezed in the bank. The alarm said 'bless you'.",
		"{name} took the stairs, the elevator and a slide. In that order.",
		"{name} brought snacks for the guards. They shared the safe code.",
		"{name} hid the loot in a giant cake. Then ate half the cake.",
		"{name} drew a door on the wall. It somehow opened.",
		"{name} returned with gold coins and one very angry goose.",
		"{name} did the whole job backwards. Still came home rich.",
		"{name} met a famous thief, asked for an autograph, got their wallet.",
	},

	-- Wanted stars: every heist gives one (not the first ones), one fades every DecayMinutes,
	-- online and offline. High stars make the next heist harder, never cheaper.
	Wanted = {
		Max = 5,
		DecayMinutes = 20,
		FreeHeists = 3, -- the first three heists give no stars
		RonAwakeAt = 4, -- Big Ron is awake from the start
		AlarmStartAt = 5, -- the alarm starts at AlarmStart
		AlarmStart = 1,
	},
}

return Crew
