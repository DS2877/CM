--!strict
local CrewRules = require("../src/shared/CrewRules")
local Idle = require("../src/shared/Idle")
local Crew = require("../src/shared/Config/Crew")
local City = require("../src/shared/Config/City")
local A = require("./Assert")

local function free(owned: boolean): CrewRules.MemberData
	return { Owned = owned, Task = "", Target = "", StartedAt = 0, EndsAt = 0 }
end

return function()
	local bosse = CrewRules.member(Crew, "Bosse")
	local mimmi = CrewRules.member(Crew, "Mimmi")
	A.truthy(bosse and mimmi, "both members exist")
	-- Bosse right after the first heist, Mimmi at 40 Rep
	A.falsy(CrewRules.unlocked(bosse, 0, 0))
	A.truthy(CrewRules.unlocked(bosse, 1, 0))
	A.falsy(CrewRules.unlocked(mimmi, 9, 39))
	A.truthy(CrewRules.unlocked(mimmi, 0, 40))

	-- Running a business adds 50 %
	local levels = { HotDog = 2, Laundry = 1, Arcade = 0 }
	local members = { Bosse = free(true), Mimmi = free(true) }
	A.eq(CrewRules.incomePerMinute(City, Crew, levels, members), 12 + 22)
	A.eq(CrewRules.incomePerMinute(City, Crew, levels, members), Idle.incomePerMinute(City, levels))
	members.Bosse.Task, members.Bosse.Target = "Business", "Laundry"
	A.eq(CrewRules.incomePerMinute(City, Crew, levels, members), 12 + 33)
	A.eq(CrewRules.businessIncome(City, Crew, "Laundry", 1, members), 33)
	A.eq(CrewRules.businessIncome(City, Crew, "HotDog", 2, members), 12)
	-- two on the same business count once
	members.Mimmi.Task, members.Mimmi.Target = "Business", "Laundry"
	A.eq(CrewRules.incomePerMinute(City, Crew, levels, members), 12 + 33)
	-- a member you don't own does nothing
	members.Bosse.Owned = false
	members.Mimmi.Task = ""
	A.eq(CrewRules.incomePerMinute(City, Crew, levels, members), 12 + 22)

	-- Jobs: 15 / 50 / 180 minutes of income, with a floor for new players
	A.eq(CrewRules.jobReward(Crew, CrewRules.job(Crew, "Short"), 100), 1500)
	A.eq(CrewRules.jobReward(Crew, CrewRules.job(Crew, "Medium"), 100), 5000)
	A.eq(CrewRules.jobReward(Crew, CrewRules.job(Crew, "Long"), 100), 18000)
	A.eq(CrewRules.jobReward(Crew, CrewRules.job(Crew, "Short"), 0), 15 * Crew.JobMinIncomePerMinute)
	A.eq(CrewRules.job(Crew, "Nope"), nil)

	-- At least 30 different reports, all with the name filled in
	A.truthy(#Crew.Reports >= 30, "30 reports")
	local seen = {}
	for i = 0, #Crew.Reports - 1 do
		local r = CrewRules.report(Crew, "Bosse", (i + 0.5) / #Crew.Reports)
		A.truthy(string.find(r, "Bosse", 1, true) ~= nil, "name in report")
		A.falsy(string.find(r, "{name}", 1, true) ~= nil, "no placeholder")
		A.falsy(seen[r], "report repeats")
		seen[r] = true
	end
	A.truthy(CrewRules.report(Crew, "X", 0.9999999) ~= nil)

	-- Stars: the first three heists give none, max 5, one fades every 20 min (also offline)
	local W = Crew.Wanted
	local s, at = CrewRules.addStar(W, 0, 0, 1000, 3)
	A.eq(s, 0, "3rd heist gives no star")
	s, at = CrewRules.addStar(W, s, at, 1000, 4)
	A.eq(s, 1)
	A.eq(at, 1000)
	for n = 5, 12 do
		s, at = CrewRules.addStar(W, s, at, 1000, n)
	end
	A.eq(s, 5, "capped at 5")
	A.eq(CrewRules.stars(W, s, at, 1000 + 20 * 60 - 1), 5)
	A.eq(CrewRules.stars(W, s, at, 1000 + 20 * 60), 4)
	A.eq(CrewRules.stars(W, s, at, 1000 + 100 * 60), 0)
	A.eq(CrewRules.nextFade(W, s, at, 1000 + 60), 19 * 60)
	A.eq(CrewRules.nextFade(W, s, at, 1000 + 100 * 60), nil)
	-- a heist after 30 minutes: 5 -> 4 (+10 min towards the next fade) -> 5
	local s2, at2 = CrewRules.addStar(W, s, at, 1000 + 30 * 60, 13)
	A.eq(s2, 5)
	A.eq(at2, 1000 + 20 * 60)
	A.eq(CrewRules.stars(W, s2, at2, 1000 + 40 * 60), 4, "progress towards the fade is kept")

	-- The M4 gate: away for one hour pays exactly one hour of income and 4 Rep
	local seconds = Idle.elapsed(City, 0, 3600, true)
	local income = CrewRules.incomePerMinute(City, Crew, levels, members)
	A.eq(math.floor(income * seconds / 60), 34 * 60)
	local rep = Idle.repFor(City, seconds)
	A.eq(rep, 4)
	-- and never more than 10 hours
	A.eq(Idle.elapsed(City, 0, 24 * 3600, true), 10 * 3600)
end
