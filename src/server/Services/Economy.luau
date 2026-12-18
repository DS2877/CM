--!strict
-- Money in the city (DESIGN.md §3, §4): buying and upgrading your businesses and gear, income
-- every second while you play, Rep over time, and what you earned while you were away (capped
-- by Config/City.OfflineCapHours). Clients only ask "buy the next level of X"; the price, the
-- Rep check and the cash all come from here (Shared/Economy decides what the next step costs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local CrewConfig = require(Shared.Config.Crew)
local CrewRules = require(Shared.CrewRules)
local HeistConfig = require(Shared.Config.Heist)
local EconomyRules = require(Shared.Economy)
local Idle = require(Shared.Idle)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local Data = require(script.Parent.Data)
local City = require(script.Parent.City)
local Heist = require(script.Parent.Heist)
local RateLimit = require(script.Parent.Parent.Util.RateLimit)

local Economy = {}

local BUSINESSES = { "HotDog", "Laundry", "Arcade" }
local GEAR = { "Backpack", "Sneakers" }
local GEAR_NAMES: { [string]: string } = { Backpack = "Backpack", Sneakers = "Sneakers" }

-- $ that didn't make a whole dollar yet, per player
local pennies: { [Player]: number } = {}
-- $ per business since the last bill (only for the flying bills)
local billed: { [Player]: { [string]: number } } = {}

local function event(player: Player, e: Types.CityEvent)
	Remotes.get(Remotes.Names.CityEvent):FireClient(player, e)
end

local function notice(player: Player, text: string)
	Remotes.get(Remotes.Names.Notice):FireClient(player, { text = text })
end

-- Everything the client draws from (cash pill, buy cards).
function Economy.sync(player: Player)
	local data = Data.get(player)
	if not data then
		return
	end
	player:SetAttribute("Cash", data.Cash)
	player:SetAttribute("Rep", data.Rep)
	player:SetAttribute("HeistsDone", data.Heists.Done)
	player:SetAttribute("Trophies", Heist.trophyList(data))
	player:SetAttribute("TutorialStep", data.TutorialStep)
	player:SetAttribute("BossOpen", Economy.bossOpen(data))
	player:SetAttribute("BossDone", data.District.Owned)
	for _, id in BUSINESSES do
		player:SetAttribute("Biz_" .. id, (data.Businesses :: any)[id] or 0)
	end
	for _, id in GEAR do
		player:SetAttribute("Gear_" .. id, (data.Gear :: any)[id] or 0)
	end
	player:SetAttribute("IncomePerMinute", math.floor(Economy.incomePerMinute(data) + 0.5))
	local now = os.time()
	player:SetAttribute("Stars", CrewRules.stars(CrewConfig.Wanted, data.Stars, data.StarsAt, now))
	player:SetAttribute(
		"StarsFadeAt",
		now + (CrewRules.nextFade(CrewConfig.Wanted, data.Stars, data.StarsAt, now) or 0)
	)
end

-- $ per minute right now, with the crew running businesses.
function Economy.incomePerMinute(data: Data.PlayerData): number
	return CrewRules.incomePerMinute(
		CityConfig,
		CrewConfig,
		data.Businesses :: any,
		data.Crew :: any,
		data.District.Owned
	)
end

-- Frank's heist is open (and not beaten yet): 150 Rep and every place at level 5.
function Economy.bossOpen(data: Data.PlayerData): boolean
	return Heist.bossOpen(data)
end

-- You beat Frank (the Golden Hot Dog got home): +25 % income, then the end scene on the
-- client. Your flag goes up when the scene has toppled his sign (or after a fallback).
local scenePending: { [Player]: boolean } = {}
local function raiseFlag(player: Player)
	if scenePending[player] then
		scenePending[player] = nil
		City.refreshTurf(player, true)
	end
end

function Economy.bossWon(player: Player)
	Economy.sync(player)
	Data.save(player)
	scenePending[player] = true
	event(player, { kind = "bossWon", bonus = CityConfig.BossIncomeBonus })
	task.delay(CityConfig.BossSceneFallback, raiseFlag, player)
end

-- Is anything waiting on the welcome card?
local function hasWelcome(data: Data.PlayerData): boolean
	local w = data.Welcome
	return w.Cash > 0 or w.Rep > 0 or #w.Jobs > 0
end

-- Show the welcome card (if anything waits). Not during a heist: it comes after.
function Economy.welcome(player: Player)
	local data = Data.get(player)
	if data and hasWelcome(data) and not Heist.isInHeist(player) then
		local w = data.Welcome
		event(player, { kind = "welcome", cash = w.Cash, rep = w.Rep, seconds = w.Seconds, jobs = w.Jobs })
	end
end

-- Put a finished crew job on the welcome card.
function Economy.addJob(player: Player, report: Data.JobReport)
	local data = Data.get(player)
	if data then
		table.insert(data.Welcome.Jobs, report)
	end
end

local function collect(player: Player)
	local data = Data.get(player)
	if not data or not hasWelcome(data) then
		return
	end
	local w = data.Welcome
	local cash = w.Cash
	for _, job in w.Jobs do
		cash += job.Cash
	end
	data.Cash += cash
	data.Rep += w.Rep
	data.Welcome = { Cash = 0, Rep = 0, Seconds = 0, Jobs = {} }
	Economy.sync(player)
	Data.save(player)
	event(player, { kind = "collected", cash = cash })
end

-- Add `seconds` of income and Rep time. Returns whole $ and Rep added. `away` puts it on the
-- welcome card instead of straight into your pocket.
local function earn(player: Player, data: Data.PlayerData, seconds: number, away: boolean?): (number, number)
	local income = Economy.incomePerMinute(data)
	local exact = income * seconds / 60 + (pennies[player] or 0)
	local cash = math.floor(exact)
	pennies[player] = exact - cash
	local rep, left = Idle.repFor(CityConfig, data.RepSeconds + seconds)
	data.RepSeconds = left
	if away then
		data.Welcome.Cash += cash
		data.Welcome.Rep += rep
		data.Welcome.Seconds += seconds
		return cash, rep
	end
	data.Cash += cash
	data.Rep += rep
	-- for the bills
	local bills = billed[player]
	if bills then
		for _, id in BUSINESSES do
			local per = CrewRules.businessIncome(
				CityConfig,
				CrewConfig,
				id,
				(data.Businesses :: any)[id] or 0,
				data.Crew :: any,
				data.District.Owned
			)
			bills[id] = (bills[id] or 0) + per * seconds / 60
		end
	end
	return cash, rep
end

-- Called once the player's data loaded: what they earned while away goes on the welcome card
-- (the crew's finished jobs are added by Services/Crew before the card is shown).
function Economy.join(player: Player)
	local data = Data.get(player)
	if not data then
		return
	end
	pennies[player] = 0
	billed[player] = {}
	local now = os.time()
	if data.LastSettled > 0 then
		local seconds = Idle.elapsed(CityConfig, data.LastSettled, now, true)
		earn(player, data, seconds, true)
		billed[player] = {}
	end
	data.LastSettled = now
	Economy.sync(player)
end

function Economy.leave(player: Player)
	scenePending[player] = nil
	pennies[player] = nil
	billed[player] = nil
end

local function buyBusiness(player: Player, id: unknown)
	local data = Data.get(player)
	if not data or typeof(id) ~= "string" or not table.find(BUSINESSES, id) or Heist.isInHeist(player) then
		return
	end
	local levels = data.Businesses :: any
	local level = levels[id] or 0
	local offer = EconomyRules.nextBusiness(CityConfig, id, level, data.Rep)
	if offer.reason == "rep" then
		local b = EconomyRules.business(CityConfig, id)
		notice(player, "You need " .. (if b then b.rep else 0) .. " Rep to buy this.")
		return
	elseif offer.reason ~= nil then
		return
	end
	if data.Cash < offer.price then
		notice(player, "Not enough cash. Pull off a heist!")
		return
	end
	data.Cash -= offer.price
	levels[id] = offer.level
	local tier = EconomyRules.tier(CityConfig, offer.level)
	local tierUp = tier ~= EconomyRules.tier(CityConfig, level)
	City.refresh(player)
	Economy.sync(player)
	Data.save(player)
	event(player, { kind = "level", id = id, level = offer.level, tier = tier, tierUp = tierUp })
end

local function buyGear(player: Player, kind: unknown)
	local data = Data.get(player)
	if not data or typeof(kind) ~= "string" or not table.find(GEAR, kind) or Heist.isInHeist(player) then
		return
	end
	local gear = data.Gear :: any
	local offer = EconomyRules.nextGear(HeistConfig, gear[kind] or 0)
	if offer.reason ~= nil then
		return
	end
	if data.Cash < offer.price then
		notice(player, "Not enough cash. Pull off a heist!")
		return
	end
	data.Cash -= offer.price
	gear[kind] = offer.level
	Economy.sync(player)
	Data.save(player)
	event(player, { kind = "gear", id = kind, level = offer.level })
	notice(player, GEAR_NAMES[kind :: string] .. " level " .. offer.level .. "!")
end

-- Admin: jump ahead in time, as if you'd been away that long (the crew's jobs move on too, see
-- Services/Admin). It lands on the welcome card.
function Economy.skip(player: Player, hours: number)
	local data = Data.get(player)
	if not data then
		return
	end
	local seconds = Idle.elapsed(CityConfig, 0, hours * 3600, true)
	earn(player, data, seconds, true)
	billed[player] = {}
	Economy.sync(player)
end

function Economy.setup()
	local limit = HeistConfig.Limits.Buy
	local allowBusiness = RateLimit.new(limit.rate, limit.burst)
	local allowGear = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.BuyBusiness).OnServerEvent:Connect(function(player, id: unknown)
		if allowBusiness(player) then
			buyBusiness(player, id)
		end
	end)
	Remotes.get(Remotes.Names.BuyGear).OnServerEvent:Connect(function(player, kind: unknown)
		if allowGear(player) then
			buyGear(player, kind)
		end
	end)
	-- The tutorial only ever moves forward (Controllers/GoalUI tells us what you've seen)
	local allowTutorial = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.Tutorial).OnServerEvent:Connect(function(player, step: unknown)
		local data = Data.get(player)
		if
			data
			and allowTutorial(player)
			and typeof(step) == "number"
			and step % 1 == 0
			and step > data.TutorialStep
			and step <= CityConfig.TutorialSteps
		then
			data.TutorialStep = step
			player:SetAttribute("TutorialStep", step)
		end
	end)
	Heist.onBossWon = Economy.bossWon
	local allowScene = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.BossSceneDone).OnServerEvent:Connect(function(player)
		if allowScene(player) then
			raiseFlag(player)
		end
	end)
	local allowCollect = RateLimit.new(limit.rate, limit.burst)
	Remotes.get(Remotes.Names.Collect).OnServerEvent:Connect(function(player)
		if allowCollect(player) then
			collect(player)
		end
	end)

	-- Income while you play (also during heists: your businesses keep running)
	task.spawn(function()
		local sinceBill = 0
		while true do
			local dt = task.wait(CityConfig.IncomeTickSeconds)
			sinceBill += dt
			local now = os.time()
			for _, player in Players:GetPlayers() do
				local data = Data.get(player)
				if data and pennies[player] then
					local _, rep = earn(player, data, dt)
					data.LastSettled = now
					player:SetAttribute("Cash", data.Cash)
					local stars = CrewRules.stars(CrewConfig.Wanted, data.Stars, data.StarsAt, now)
					if
						player:GetAttribute("Stars") ~= stars
						or player:GetAttribute("BossOpen") ~= Economy.bossOpen(data)
					then
						Economy.sync(player)
					end
					if rep > 0 then
						player:SetAttribute("Rep", data.Rep)
						notice(player, "+" .. rep .. " Rep")
					end
				end
			end
			if sinceBill >= CityConfig.BillSeconds then
				sinceBill = 0
				for player, bills in billed do
					local amounts = {}
					local any = false
					for id, amount in bills do
						if amount >= 1 then
							amounts[id] = math.floor(amount)
							any = true
						end
					end
					billed[player] = {}
					if any and not Heist.isInHeist(player) then
						event(player, { kind = "income", amounts = amounts })
					end
				end
			end
		end
	end)
end

return Economy
