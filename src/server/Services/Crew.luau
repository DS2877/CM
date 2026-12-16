--!strict
-- Your crew (DESIGN.md §3 "Gänget"): Bosse joins after your first heist, Mimmi at 40 Rep. Each
-- does one thing at a time: run one of your businesses (+50 % there, also offline), go on a job
-- (30 min / 2 h / 8 h, never fails, pays minutes of your income and maybe a dream loot), or come
-- on a heist with you (picked on the pre-heist card, Services/Heist). Finished jobs wait on the
-- welcome card (Services/Economy). Clients only ask; every check is here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CrewConfig = require(Shared.Config.Crew)
local HeistConfig = require(Shared.Config.Heist)
local Loot = require(Shared.Config.Loot)
local CrewRules = require(Shared.CrewRules)
local Remotes = require(Shared.Remotes)

local Data = require(script.Parent.Data)
local City = require(script.Parent.City)
local Heist = require(script.Parent.Heist)
local Economy = require(script.Parent.Economy)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

local Crew = {}

local rng = Random.new()

local function notice(player: Player, text: string)
	Remotes.get(Remotes.Names.Notice):FireClient(player, { text = text })
end

-- Attributes the crew panel draws from: Crew_<id> = "locked" | "free" | "Business:HotDog" |
-- "Job:Short", Crew_<id>_Ends = server time the job ends.
local function sync(player: Player, data: Data.PlayerData)
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id] :: CrewRules.MemberData
		local state = "locked"
		if d.Owned then
			state = if d.Task == "" then "free" else d.Task .. ":" .. d.Target
		end
		player:SetAttribute("Crew_" .. m.id, state)
		player:SetAttribute("Crew_" .. m.id .. "_Ends", d.EndsAt)
	end
	City.refreshCrew(player)
end

-- A dream loot you don't have yet (for the trophy room), or "".
local function newTrophy(data: Data.PlayerData): string
	local missing = {}
	for _, id in Loot.DreamOrder do
		if not data.Trophies[id] then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return ""
	end
	local id = missing[rng:NextInteger(1, #missing)]
	data.Trophies[id] = true
	return id
end

-- Finish every job that has ended by `now`: the report goes on the welcome card.
local function finishJobs(player: Player, data: Data.PlayerData, now: number): boolean
	local any = false
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id] :: CrewRules.MemberData
		if d.Owned and d.Task == "Job" and d.EndsAt <= now then
			local job = CrewRules.job(CrewConfig, d.Target)
			local cash = if job
				then CrewRules.jobReward(CrewConfig, job, Economy.incomePerMinute(data))
				else 0
			local trophy = if rng:NextNumber() < CrewConfig.JobDreamChance then newTrophy(data) else ""
			Economy.addJob(player, {
				Member = m.id,
				Text = CrewRules.report(CrewConfig, m.name, rng:NextNumber()),
				Cash = cash,
				Trophy = trophy,
			})
			d.Task, d.Target, d.StartedAt, d.EndsAt = "", "", 0, 0
			any = true
		end
	end
	return any
end

-- New members join when you've done enough heists and have the Rep.
local function checkJoins(player: Player, data: Data.PlayerData): boolean
	local any = false
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id] :: CrewRules.MemberData
		if not d.Owned and CrewRules.unlocked(m, data.Heists.Done, data.Rep) then
			d.Owned = true
			any = true
			Remotes.get(Remotes.Names.CityEvent):FireClient(player, { kind = "joined", id = m.id })
		end
	end
	return any
end

-- After the data loaded and Economy.join settled the time away.
function Crew.join(player: Player)
	local data = Data.get(player)
	if not data then
		return
	end
	finishJobs(player, data, os.time())
	checkJoins(player, data)
	sync(player, data)
	Economy.welcome(player)
end

-- Admin "skip ahead": jobs move on by `seconds` too.
function Crew.skip(player: Player, seconds: number)
	local data = Data.get(player)
	if not data then
		return
	end
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id] :: CrewRules.MemberData
		if d.Task == "Job" then
			d.EndsAt -= seconds
			d.StartedAt -= seconds
		end
	end
	finishJobs(player, data, os.time())
	sync(player, data)
	Economy.welcome(player)
end

-- Members free to come on a heist: { { id, name, free } } for the pre-heist card.
function Crew.helpers(data: Data.PlayerData): { { id: string, free: boolean } }
	local out = {}
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id] :: CrewRules.MemberData
		if d.Owned then
			table.insert(out, { id = m.id, free = d.Task == "" })
		end
	end
	return out
end

local function setTask(player: Player, memberId: unknown, task: unknown, target: unknown)
	local data = Data.get(player)
	if not data or typeof(memberId) ~= "string" or typeof(task) ~= "string" or Heist.isInHeist(player) then
		return
	end
	local m = CrewRules.member(CrewConfig, memberId)
	local d = m and (data.Crew :: any)[memberId] :: CrewRules.MemberData
	if not m or not d or not d.Owned then
		return
	end
	if d.Task == "Job" then
		notice(player, m.name .. " is on a job. Wait until they're back!")
		return
	end
	if task == "Free" then
		d.Task, d.Target, d.StartedAt, d.EndsAt = "", "", 0, 0
	elseif task == "Business" then
		if typeof(target) ~= "string" or ((data.Businesses :: any)[target] or 0) < 1 then
			return
		end
		for _, other in CrewConfig.Members do
			local od = (data.Crew :: any)[other.id] :: CrewRules.MemberData
			if other.id ~= m.id and od.Task == "Business" and od.Target == target then
				notice(player, other.name .. " already runs that place.")
				return
			end
		end
		d.Task, d.Target, d.StartedAt, d.EndsAt = "Business", target, os.time(), 0
	elseif task == "Job" then
		local job = typeof(target) == "string" and CrewRules.job(CrewConfig, target)
		if not job then
			return
		end
		local now = os.time()
		d.Task, d.Target, d.StartedAt, d.EndsAt = "Job", job.id, now, now + job.minutes * 60
		notice(player, m.name .. " left on a job. Back in " .. job.label .. "!")
	else
		return
	end
	if data.Helper == m.id and d.Task ~= "" then
		data.Helper = ""
	end
	Economy.sync(player)
	sync(player, data)
	Data.save(player)
end

function Crew.setup()
	local limit = HeistConfig.Limits.Buy
	local allow = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.CrewTask).OnServerEvent:Connect(function(player, memberId, task, target)
		if allow(player) then
			setTask(player, memberId, task, target)
		end
	end)
	-- Jobs ending and members joining while you play
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			for _, player in Players:GetPlayers() do
				local data = Data.get(player)
				if data and player:GetAttribute("Loaded") == true then
					local done = finishJobs(player, data, now)
					local joined = checkJoins(player, data)
					if done or joined then
						Economy.sync(player)
						sync(player, data)
						Data.save(player)
					end
					if done then
						Economy.welcome(player)
					end
				end
			end
		end
	end)
	-- The welcome card waits until a heist is over
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("InHeist"):Connect(function()
			if player:GetAttribute("InHeist") ~= true then
				task.delay(4, Economy.welcome, player)
			end
		end)
	end)
end

return Crew
