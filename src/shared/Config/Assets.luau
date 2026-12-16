--!strict
-- Asset IDs. An empty string means "not uploaded yet": the game falls back to primitives / silence
-- (or borrows another cue, see Config/Audio). Missing assets are listed in STATUS.md.
-- The IDs below are Roblox Creator Store sounds (ProSoundEffects / APM) carried over from the
-- old game as placeholders until heist-specific sounds are picked.

local Assets = {
	Sounds = {
		-- UI
		Click = "rbxassetid://9112872070", -- Small Bubbles ... Pop 4 (SFX)
		Open = "rbxassetid://9112872058", -- Small Bubbles ... Pop 3 (SFX)
		Denied = "",
		-- Heist
		Grab = {
			"rbxassetid://9112872239", -- Small Bubbles ... Pop 5 (SFX)
			"rbxassetid://9112872244", -- Small Bubbles ... Pop 6 (SFX)
		},
		Throw = "rbxassetid://9114083260", -- Dirt Dig Dirt Throws From Shovel 1 (SFX)
		Load = {
			"rbxassetid://9125444889", -- Coins Drop 3 Inch Medallions Metal Hits (SFX)
			"rbxassetid://9125445531", -- Coins Drop 3 Inch Medallions Metal Hits (SFX)
		},
		Spotted = "", -- "!" sting
		AlarmUp = "rbxassetid://9125935023", -- Shop Door Bell ... Ring (SFX), placeholder for a siren blip
		Police = "", -- siren
		Caught = "", -- cartoon boing / trash can crash
		Drive = "rbxassetid://9040476898", -- Early Bird - Hit1 (APM, 2 s)
		Payout = "rbxassetid://1843090702", -- The Joyous Return - Hook (APM, 3 s)
	},
	Music = {},
	Ambience = {},
	Meshes = {},
	Images = {
		Cash = "",
		Rep = "",
	},
}

return Assets
