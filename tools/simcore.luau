--!strict
-- Economy simulation core (DESIGN.md §4 "Hur lång tid prototypen tar"). Pure: uses the real
-- config and math modules. tools/simulate.luau prints the report; tests/Simulate.spec.luau
-- stops the build if the boss opens too early for an active player or too late for an idle one.
--
-- Model (as in the design doc): every heist pays 100 % of K and takes 5 minutes including
-- pauses; the crew adds 25 % income after the first heist; the player buys the cheapest thing
-- they can afford and have the Rep for, whenever they are in the game.

local HeistRules = require("../src/shared/HeistRules")
local Idle = require("../src/shared/Idle")
local Heist = require("../src/shared/Config/Heist")
local City = require("../src/shared/Config/City")

local SimCore = {}

export type Profile = {
	name: string,
	heistMinutes: number, -- minutes per heist (incl. pauses) while playing
	visitEveryHours: number?, -- nil = plays nonstop; otherwise one visit this often
	heistsPerVisit: number, -- heists per visit (math.huge = nonstop)
	firstHeistOnly: boolean?,
}

export type Result = {
	name: string,
	laundry: number?, -- hours
	arcade: number?,
	boss: number?,
	allMax: number?,
	heists: number,
}

SimCore.Profiles = {
	{ name = "Bara aktiv, speltid", heistMinutes = 5, heistsPerVisit = math.huge },
	{ name = "En kupp vid sex besök per dag", heistMinutes = 5, visitEveryHours = 4, heistsPerVisit = 1 },
	{
		name = "Bara första kuppen, sedan idle",
		heistMinutes = 5,
		visitEveryHours = 4,
		heistsPerVisit = 1,
		firstHeistOnly = true,
	},
} :: { Profile }

local MAX_HOURS = 400

local function buyAll(cash: number, rep: number, levels: { [string]: number }): number
	while true do
		local best, bestPrice = nil, math.huge
		for _, b in City.Businesses do
			local lvl = levels[b.id] or 0
			if lvl < City.MaxLevel and rep >= b.rep then
				local price = Idle.price(City, b, lvl + 1)
				if price < bestPrice then
					best, bestPrice = b, price
				end
			end
		end
		if not best or bestPrice > cash then
			return cash
		end
		cash -= bestPrice
		levels[best.id] = (levels[best.id] or 0) + 1
	end
end

function SimCore.run(profile: Profile): Result
	local levels: { [string]: number } = {}
	local cash, rep, repSeconds = 0, 0, 0
	local heists = 0
	local result: Result = { name = profile.name, heists = 0 }
	local minute = 0
	local nextVisit = 0
	local heistsLeftThisVisit = 0
	local heistTimer = 0
	while minute < MAX_HOURS * 60 do
		local hours = minute / 60
		-- arrive for a visit
		if profile.visitEveryHours then
			if minute >= nextVisit then
				nextVisit += profile.visitEveryHours * 60
				heistsLeftThisVisit = profile.heistsPerVisit
				heistTimer = 0
				if profile.firstHeistOnly and heists > 0 then
					heistsLeftThisVisit = 0
				end
				cash = buyAll(cash, rep, levels)
			end
		else
			heistsLeftThisVisit = math.huge
		end
		-- a heist finishes every `heistMinutes` while playing
		if heistsLeftThisVisit > 0 then
			heistTimer += 1
			if heistTimer >= profile.heistMinutes then
				heistTimer = 0
				heistsLeftThisVisit -= 1
				local bonus = if heists > 0 then City.CrewIncomeBonus else 0
				local k = HeistRules.heistValue(Heist, Idle.incomePerMinute(City, levels, bonus))
				local pay = k
				if heists == 0 then
					pay = math.max(pay, Heist.FirstHeistMinimum)
				end
				cash += pay
				rep += Heist.RepPerHeist
				heists += 1
				cash = buyAll(cash, rep, levels)
			end
		end
		-- one minute of income and Rep (visits are short, the cap never binds at 4 h)
		local bonus = if heists > 0 then City.CrewIncomeBonus else 0
		cash += Idle.incomePerMinute(City, levels, bonus)
		repSeconds += 60
		local gained
		gained, repSeconds = Idle.repFor(City, repSeconds)
		rep += gained
		if not profile.visitEveryHours then
			cash = buyAll(cash, rep, levels)
		end
		minute += 1

		hours = minute / 60
		if not result.laundry and (levels.Laundry or 0) >= 1 then
			result.laundry = hours
		end
		if not result.arcade and (levels.Arcade or 0) >= 1 then
			result.arcade = hours
		end
		if not result.boss and rep >= City.BossRep then
			local ok = true
			for _, b in City.Businesses do
				if (levels[b.id] or 0) < City.BossLevel then
					ok = false
				end
			end
			if ok then
				result.boss = hours
			end
		end
		if not result.allMax then
			local ok = true
			for _, b in City.Businesses do
				if (levels[b.id] or 0) < City.MaxLevel then
					ok = false
				end
			end
			if ok then
				result.allMax = hours
				break
			end
		end
	end
	result.heists = heists
	return result
end

function SimCore.runAll(): { Result }
	local out = {}
	for _, p in SimCore.Profiles do
		table.insert(out, SimCore.run(p))
	end
	return out
end

-- Build gates (DESIGN.md §4): boss no faster than 2 h active, no slower than 48 h idle.
SimCore.ActiveBossMinHours = 2
SimCore.IdleBossMaxHours = 48

function SimCore.check(results: { Result }): (boolean, string)
	local active, idle = results[1], results[3]
	if not active.boss or active.boss < SimCore.ActiveBossMinHours then
		return false,
			string.format(
				"boss opens after %s h for an active player (min %d h)",
				tostring(active.boss),
				SimCore.ActiveBossMinHours
			)
	end
	if not idle.boss or idle.boss > SimCore.IdleBossMaxHours then
		return false,
			string.format(
				"boss opens after %s h for an idle player (max %d h)",
				tostring(idle.boss),
				SimCore.IdleBossMaxHours
			)
	end
	return true, "ok"
end

return SimCore
