--!strict
-- Audio direction and mix. IDs live in Config/Assets (Sounds / Music / Ambience); this file says
-- how each cue behaves. Change the mix here, never in controllers.
--
-- Identity: "cartoon caper": sneaky pizzicato, slapstick hits. Sound never carries information
-- on its own (DESIGN.md §6): everything you hear is also shown on screen.
--
-- Mix hierarchy (loudest first): police / payout > grab + load > UI > music > ambience.
-- Quick grabs climb in pitch like coin pickups ("combo").

export type Group = "Music" | "Ambience" | "SFX" | "UI"

export type Cue = {
	group: Group,
	volume: number,
	pitch: { number }, -- {min, max} random playback speed
	cooldown: number?, -- seconds before the cue may play again
	duck: number?, -- seconds to duck the music (big moments)
	positional: boolean?, -- played from a part in the world when one is given
	-- Fallback when the cue has no own asset yet: borrow another cue's sound with a pitch change,
	-- so the game is never silent and never the same "ping" for everything.
	fallback: string?,
	fallbackPitch: number?,
}

local Audio = {
	-- Bus volumes (SoundGroups)
	Groups = {
		Music = 0.32,
		Ambience = 0.28,
		SFX = 0.75,
		UI = 0.5,
	},

	-- Music ducking: how far the music bus drops (fraction of its volume) and how fast
	DuckTo = 0.25,
	DuckFadeIn = 0.15,
	DuckFadeOut = 1.2,

	-- Crossfade between music states (farm <-> boom)
	CrossfadeSeconds = 2.5,

	-- Grab combo: grabs within this window climb one step each, up to MaxSteps
	ComboWindow = 1.4,
	ComboStep = 0.06, -- playback speed added per step (~1 semitone)
	ComboMaxSteps = 8,

	Cues = {
		-- UI
		Click = { group = "UI", volume = 0.45, pitch = { 1.35, 1.45 }, cooldown = 0.05 },
		Open = { group = "UI", volume = 0.45, pitch = { 1.2, 1.25 } },
		Denied = {
			group = "UI",
			volume = 0.5,
			pitch = { 1, 1 },
			cooldown = 0.3,
			fallback = "Click",
			fallbackPitch = 0.45,
		},
		-- Heist
		Grab = { group = "SFX", volume = 0.7, pitch = { 0.95, 1.08 } }, -- + combo climb
		Throw = { group = "SFX", volume = 0.5, pitch = { 0.9, 1.1 } },
		Load = { group = "SFX", volume = 0.6, pitch = { 0.95, 1.05 }, cooldown = 0.05 },
		Spotted = {
			group = "SFX",
			volume = 0.6,
			pitch = { 1, 1 },
			cooldown = 0.5,
			fallback = "AlarmUp",
			fallbackPitch = 1.6,
		},
		AlarmUp = { group = "SFX", volume = 0.55, pitch = { 1, 1 }, cooldown = 0.5 },
		Police = {
			group = "SFX",
			volume = 0.7,
			pitch = { 1, 1 },
			duck = 3,
			fallback = "AlarmUp",
			fallbackPitch = 0.7,
		},
		Caught = {
			group = "SFX",
			volume = 0.7,
			pitch = { 1, 1 },
			cooldown = 1,
			fallback = "Throw",
			fallbackPitch = 0.6,
		},
		Drive = { group = "SFX", volume = 0.5, pitch = { 1, 1 }, duck = 2 },
		Payout = { group = "SFX", volume = 0.55, pitch = { 1, 1 }, duck = 3 },
	} :: { [string]: Cue },
}

return Audio
