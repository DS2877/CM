--!strict
-- Money in the city (DESIGN.md §3, §4): buying and upgrading your businesses and gear, income
-- every second while you play, Rep over time, and what you earned while you were away (capped
-- by Config/City.OfflineCapHours). Clients only ask "buy the next level of X"; the price, the
-- Rep check and the cash all come from here (Shared/Economy decides what the next step costs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local HeistConfig = require(Shared.Config.Heist)
local EconomyRules = require(Shared.Economy)
local Idle = require(Shared.Idle)
local Format = require(Shared.Format)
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
	for _, id in BUSINESSES do
		player:SetAttribute("Biz_" .. id, (data.Businesses :: any)[id] or 0)
	end
	for _, id in GEAR do
		player:SetAttribute("Gear_" .. id, (data.Gear :: any)[id] or 0)
	end
	player:SetAttribute(
		"IncomePerMinute",
		math.floor(Idle.incomePerMinute(CityConfig, data.Businesses :: any) + 0.5)
	)
end

-- Add `seconds` of income and Rep time. Returns whole $ and Rep added.
local function earn(player: Player, data: Data.PlayerData, seconds: number): (number, number)
	local income = Idle.incomePerMinute(CityConfig, data.Businesses :: any)
	local exact = income * seconds / 60 + (pennies[player] or 0)
	local cash = math.floor(exact)
	pennies[player] = exact - cash
	data.Cash += cash
	local rep, left = Idle.repFor(CityConfig, data.RepSeconds + seconds)
	data.RepSeconds = left
	data.Rep += rep
	-- for the bills
	local bills = billed[player]
	if bills then
		for _, id in BUSINESSES do
			local per = EconomyRules.businessIncome(CityConfig, id, (data.Businesses :: any)[id] or 0)
			bills[id] = (bills[id] or 0) + per * seconds / 60
		end
	end
	return cash, rep
end

-- Called once the player's data loaded: pay what they earned while away.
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
		local cash, rep = earn(player, data, seconds)
		billed[player] = {}
		if cash > 0 or rep > 0 then
			event(player, { kind = "away", cash = cash, rep = rep, seconds = seconds })
		end
	end
	data.LastSettled = now
	Economy.sync(player)
end

function Economy.leave(player: Player)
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

-- Admin: jump ahead in time (same income and Rep as being away that long, no cap).
function Economy.skip(player: Player, hours: number)
	local data = Data.get(player)
	if not data then
		return
	end
	local cash, rep = earn(player, data, hours * 3600)
	billed[player] = {}
	Economy.sync(player)
	notice(player, "+" .. hours .. " h: +" .. Format.cash(cash) .. ", +" .. rep .. " Rep")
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
