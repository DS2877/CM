--!strict
-- Admin dashboard backend. Only admins (Config/Admin: experience owner, extra user ids, everyone
-- in Studio) may call AdminAction; everything is re-checked here, the client only asks.
-- M1 commands: give Cash/Rep, set the alarm, end/abort the heist, reset the profile.
-- "Show guard thinking" is purely visual and lives on the client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local AdminConfig = require(Shared.Config.Admin)
local HeistConfig = require(Shared.Config.Heist)
local Remotes = require(Shared.Remotes)

local Data = require(script.Parent.Data)
local Heist = require(script.Parent.Heist)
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

local function sync(player: Player)
	local data = Data.get(player)
	if data then
		player:SetAttribute("Cash", data.Cash)
		player:SetAttribute("Rep", data.Rep)
		player:SetAttribute("HeistsDone", data.Heists.Done)
	end
end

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
	rep = function(player)
		local data = Data.get(player)
		if data then
			data.Rep += AdminConfig.GiveRep
			sync(player)
			notice(player, "+" .. AdminConfig.GiveRep .. " Rep")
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
	reset = function(player)
		Heist.adminAbort(player)
		if Data.reset(player) then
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
