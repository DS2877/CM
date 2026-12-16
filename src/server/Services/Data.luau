--!strict
-- Player data with ProfileStore (session locking). Versioned profile with migrations from day one.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local Save = require(ReplicatedStorage.Shared.Config.Save)

-- DESIGN.md §7 "Sparad data"
export type CrewMember = {
	Owned: boolean,
	Task: string, -- "" | "Business" | "Job"
	Target: string,
	StartedAt: number,
	EndsAt: number,
}

-- One finished crew job waiting on the welcome card.
export type JobReport = { Member: string, Text: string, Cash: number, Trophy: string }

-- What waits on the welcome card until you press COLLECT (DESIGN.md §3 "Medan du är borta").
export type Welcome = { Cash: number, Rep: number, Seconds: number, Jobs: { JobReport } }

export type PlayerData = {
	Version: number,
	Cash: number,
	Rep: number,
	Stars: number,
	StarsAt: number,
	LastSettled: number, -- server os.time() of the last income settlement (0 = never)
	RepSeconds: number, -- time towards the next +1 Rep
	Businesses: { HotDog: number, Laundry: number, Arcade: number },
	Crew: { Bosse: CrewMember, Mimmi: CrewMember },
	Gear: { Backpack: number, Sneakers: number },
	Gadget: string, -- the gadget picked for the last heist (AGAIN reuses it)
	Helper: string, -- the crew member picked for the last heist ("" = nobody)
	Welcome: Welcome,
	Trophies: { [string]: boolean },
	Heists: { Done: number, Best: number, LastId: number },
	District: { Owned: boolean, At: number },
	TutorialStep: number,
}

local function crew(): CrewMember
	return { Owned = false, Task = "", Target = "", StartedAt = 0, EndsAt = 0 }
end

local TEMPLATE: PlayerData = {
	Version = Save.ProfileVersion,
	Cash = Save.StartingCash,
	Rep = Save.StartingRep,
	Stars = 0,
	StarsAt = 0,
	LastSettled = 0,
	RepSeconds = 0,
	Businesses = { HotDog = 0, Laundry = 0, Arcade = 0 },
	Crew = { Bosse = crew(), Mimmi = crew() },
	Gear = { Backpack = 0, Sneakers = 0 },
	Gadget = "SmokeBomb",
	Helper = "",
	Welcome = { Cash = 0, Rep = 0, Seconds = 0, Jobs = {} },
	Trophies = {},
	Heists = { Done = 0, Best = 0, LastId = 0 },
	District = { Owned = false, At = 0 },
	TutorialStep = 0,
}

-- Migrations: MIGRATIONS[n] upgrades a profile from version n to n + 1. (None yet.)
local MIGRATIONS: { [number]: (data: PlayerData) -> () } = {}

local Data = {}

-- (player, data, message) -> true when the message was handled
local messageHandlers: { (player: Player, data: PlayerData, message: any) -> boolean } = {}

local store = ProfileStore.New(Save.StoreName, TEMPLATE)
local profiles: { [Player]: any } = {}

local function migrate(data: PlayerData)
	local version = data.Version or 0
	while version < Save.ProfileVersion do
		local step = MIGRATIONS[version]
		if step then
			step(data)
		end
		version += 1
	end
	data.Version = version
	-- Fill nested defaults that Reconcile may not cover after migrations.
	for _, key in { "Businesses", "Gear", "Heists", "District", "Welcome" } do
		local t = (data :: any)[key]
		for k, v in (TEMPLATE :: any)[key] do
			if t[k] == nil then
				t[k] = v
			end
		end
	end
end

-- Yields. Returns the data, or nil if the player left or the profile could not be loaded.
function Data.load(player: Player): PlayerData?
	local profile = store:StartSessionAsync(
		"Player_" .. player.UserId,
		{
			Cancel = function()
				return player.Parent ~= Players
			end,
		} :: any
	)
	if profile == nil then
		if player.Parent == Players then
			player:Kick("Could not load your save. Please rejoin in a moment.")
		end
		return nil
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	migrate(profile.Data)

	-- Messages from other servers (unused in the prototype, kept for later).
	profile:MessageHandler(function(message: any, processed: () -> ())
		for _, handler in messageHandlers do
			if handler(player, profile.Data, message) then
				processed()
				return
			end
		end
	end)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return nil
	end
	profiles[player] = profile
	return profile.Data
end

function Data.get(player: Player): PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

local function deep(t: any): any
	if typeof(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = deep(v)
	end
	return out
end

-- Admin: wipe the profile back to a brand-new player.
function Data.reset(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.Data = deep(TEMPLATE)
	return true
end

-- Save soon (payouts are saved right away; ProfileStore batches the write).
function Data.save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Saves now and waits until the DataStore write finished. Returns success.
function Data.saveAndWait(player: Player, timeout: number?): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	local done = false
	local conn = profile.OnAfterSave:Connect(function()
		done = true
	end)
	profile:Save()
	local waited = 0
	local limit = timeout or 15
	while not done and waited < limit and profile:IsActive() do
		waited += task.wait(0.1)
	end
	conn:Disconnect()
	return done
end

-- Deliver a message to a player's profile, wherever they are (or next time they join).
function Data.message(userId: number, message: { [string]: any }): boolean
	local ok, result = pcall(function()
		return store:MessageAsync("Player_" .. userId, message)
	end)
	return ok and result == true
end

function Data.onMessage(handler: (player: Player, data: PlayerData, message: any) -> boolean)
	table.insert(messageHandlers, handler)
end

function Data.release(player: Player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
end

return Data
