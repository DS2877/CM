--!strict
-- Admin dashboard backend. Only admins (Config/Admin: experience owner, extra user ids, everyone
-- in Studio) may call AdminAction; everything is re-checked here, the client only asks.
-- Commands: give Cash/Rep, skip ahead 1 h / 10 h, set the alarm, pick the night, end/abort the heist,
-- open Frank / win / reset Frank, reset the profile.
-- "Show guard thinking" is purely visual and lives on the client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AdminConfig = require(Shared.Config.Admin)
local HeistConfig = require(Shared.Config.Heist)
local CrewConfig = require(Shared.Config.Crew)
local CityConfig = require(Shared.Config.City)
local Remotes = require(Shared.Remotes)

local Data = require(script.Parent.Data)
local Heist = require(script.Parent.Heist)
local City = require(script.Parent.City)
local Economy = require(script.Parent.Economy)
local Crew = require(script.Parent.Crew)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

local Admin = {}

local cache: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function computeAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if table.find(AdminConfig.UserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(game.CreatorId)
	end)
	return ok and typeof(rank) == "number" and rank >= AdminConfig.GroupMinRank
end

function Admin.isAdmin(player: Player): boolean
	local cached = cache[player]
	if cached == nil then
		cached = computeAdmin(player)
		cache[player] = cached
	end
	return cached == true
end

local function notice(player: Player, text: string)
	Remotes.get(Remotes.Names.Notice):FireClient(player, { text = text })
end

local sync = Economy.sync

local actions: { [string]: (player: Player, arg: unknown) -> () } = {
	cash = function(player, arg)
		local data = Data.get(player)
		local amount = if typeof(arg) == "number" and table.find(AdminConfig.GiveCash, arg)
			then arg
			else AdminConfig.GiveCash[1]
		if data then
			data.Cash += amount
			sync(player)
			notice(player, "+$" .. amount)
		end
	end,
	rep = function(player, arg)
		local data = Data.get(player)
		local amount = if typeof(arg) == "number" and table.find(AdminConfig.GiveRep, arg)
			then arg
			else AdminConfig.GiveRep[1]
		if data then
			data.Rep += amount
			sync(player)
			notice(player, "+" .. amount .. " Rep")
		end
	end,
	-- Pick the next heist's night ("Random" = roll as usual)
	night = function(player, arg)
		if typeof(arg) == "string" then
			local name = Heist.adminSetNight(player, arg)
			if name then
				notice(player, "Next night: " .. name)
			end
		end
	end,
	alarm = function(player, arg)
		if typeof(arg) == "number" and arg >= 0 and arg <= HeistConfig.AlarmMax then
			Heist.adminSetAlarm(player, arg)
		end
	end,
	endHeist = function(player)
		Heist.adminEnd(player)
	end,
	abortHeist = function(player)
		Heist.adminAbort(player)
	end,
	-- Skip the gentle first heist (police and full alarm from the next one)
	skipFirst = function(player)
		local data = Data.get(player)
		if data and data.Heists.Done == 0 then
			data.Heists.Done = 1
			sync(player)
			notice(player, "First heist skipped: police are on!")
		end
	end,
	-- Set the wanted stars (0..5) to test Ron awake (4) and the alarm at 1 (5)
	stars = function(player, arg)
		local data = Data.get(player)
		if
			data
			and typeof(arg) == "number"
			and arg >= 0
			and arg <= CrewConfig.Wanted.Max
			and arg % 1 == 0
		then
			data.Stars = arg
			data.StarsAt = os.time()
			sync(player)
			notice(player, "Wanted stars: " .. arg)
		end
	end,
	-- Jump ahead in time: income and Rep as if you'd been away (1 or 10 hours)
	skip = function(player, arg)
		if arg == 1 or arg == 10 then
			Economy.skip(player, arg :: number)
			Crew.skip(player, (arg :: number) * 3600)
		end
	end,
	-- Frank: open the boss heist (150 Rep, every place at level 5), win at once, or undo the win
	frankOpen = function(player)
		local data = Data.get(player)
		if not data then
			return
		end
		data.Rep = math.max(data.Rep, CityConfig.BossRep)
		data.Heists.Done = math.max(data.Heists.Done, 1)
		for _, b in CityConfig.Businesses do
			local levels = data.Businesses :: any
			levels[b.id] = math.max(levels[b.id] or 0, CityConfig.BossLevel)
		end
		data.District.Owned = false
		City.refresh(player)
		City.refreshTurf(player, false)
		sync(player)
		notice(player, "Frank is open: press ROB FRANK!")
	end,
	frankWin = function(player)
		local data = Data.get(player)
		if data and not data.District.Owned and not Heist.isInHeist(player) then
			data.District.Owned = true
			data.District.At = os.time()
			Economy.bossWon(player)
		end
	end,
	frankReset = function(player)
		local data = Data.get(player)
		if data then
			data.District.Owned = false
			data.District.At = 0
			City.refreshTurf(player, false)
			sync(player)
			notice(player, "Frank owns the block again.")
		end
	end,
	reset = function(player)
		Heist.adminAbort(player)
		if Data.reset(player) then
			City.refresh(player)
			City.refreshTurf(player, false)
			Economy.join(player)
			Crew.join(player)
			sync(player)
			notice(player, "Profile reset. Next heist is your first again.")
		end
	end,
}

function Admin.setup()
	local limit = HeistConfig.Limits.Admin
	local allow = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.AdminAction).OnServerEvent
		:Connect(function(player, action: unknown, arg: unknown)
			if not Admin.isAdmin(player) or not allow(player) or typeof(action) ~= "string" then
				return
			end
			local fn = actions[action]
			if fn then
				fn(player, arg)
			end
		end)
	local function mark(player: Player)
		player:SetAttribute("IsAdmin", Admin.isAdmin(player))
	end
	Players.PlayerAdded:Connect(mark)
	for _, p in Players:GetPlayers() do
		task.spawn(mark, p)
	end
end

Admin.sync = sync

return Admin
