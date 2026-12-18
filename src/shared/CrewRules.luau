--!strict
-- Crew and wanted-star rules (DESIGN.md §3). Pure: configs are passed in, times are server
-- os.time() seconds. Online and offline use the same functions.

local CrewRules = {}

export type MemberData = {
	Owned: boolean,
	Task: string, -- "" | "Business" | "Job"
	Target: string, -- business id or job id
	StartedAt: number,
	EndsAt: number,
}

function CrewRules.member(crew: any, id: string): any?
	for _, m in crew.Members do
		if m.id == id then
			return m
		end
	end
	return nil
end

function CrewRules.job(crew: any, id: string): any?
	for _, j in crew.Jobs do
		if j.id == id then
			return j
		end
	end
	return nil
end

-- Has this member joined you yet?
function CrewRules.unlocked(member: any, heistsDone: number, rep: number): boolean
	return heistsDone >= member.unlockHeists and rep >= member.unlockRep
end

-- The share added to each business by crew members running it ({ [id] = 0.5 }).
function CrewRules.businessBonus(crew: any, members: { [string]: MemberData }): { [string]: number }
	local out: { [string]: number } = {}
	for _, m in crew.Members do
		local d = members[m.id]
		if d and d.Owned and d.Task == "Business" and d.Target ~= "" then
			out[d.Target] = crew.BusinessBonus -- one member per business counts
		end
	end
	return out
end

-- $ per minute from your businesses with crew bonuses.
function CrewRules.incomePerMinute(
	city: any,
	crew: any,
	levels: { [string]: number },
	members: { [string]: MemberData },
	bossDone: boolean?
): number
	local bonus = CrewRules.businessBonus(crew, members)
	local total = 0
	for _, b in city.Businesses do
		total += b.incomePerLevel * (levels[b.id] or 0) * (1 + (bonus[b.id] or 0))
	end
	return total * CrewRules.bossMultiplier(city, bossDone)
end

-- Beat Frank: all income +25 % forever (City.BossIncomeBonus).
function CrewRules.bossMultiplier(city: any, bossDone: boolean?): number
	return if bossDone then 1 + (city.BossIncomeBonus or 0) else 1
end

-- Income of one business per minute (with its crew bonus).
function CrewRules.businessIncome(
	city: any,
	crew: any,
	id: string,
	level: number,
	members: { [string]: MemberData },
	bossDone: boolean?
): number
	local bonus = CrewRules.businessBonus(crew, members)[id] or 0
	for _, b in city.Businesses do
		if b.id == id then
			return b.incomePerLevel * level * (1 + bonus) * CrewRules.bossMultiplier(city, bossDone)
		end
	end
	return 0
end

-- What a job pays, from your income per minute when it ends.
function CrewRules.jobReward(crew: any, job: any, incomePerMinute: number): number
	return math.floor(job.incomeMinutes * math.max(incomePerMinute, crew.JobMinIncomePerMinute) + 0.5)
end

-- The report for a job: `roll` in [0, 1) picks one, {name} becomes the member's name.
function CrewRules.report(crew: any, name: string, roll: number): string
	local list = crew.Reports
	local i = math.clamp(math.floor(roll * #list) + 1, 1, #list)
	return (string.gsub(list[i], "{name}", name))
end

-- Stars right now, given what was saved (`stars` at time `at`).
function CrewRules.stars(wanted: any, stars: number, at: number, now: number): number
	if stars <= 0 then
		return 0
	end
	local faded = math.floor(math.max(0, now - at) / (wanted.DecayMinutes * 60))
	return math.max(0, stars - faded)
end

-- After a heist: returns the new saved stars and time. `heistsDone` counts this heist.
-- The time keeps the progress towards the next fade.
function CrewRules.addStar(
	wanted: any,
	stars: number,
	at: number,
	now: number,
	heistsDone: number
): (number, number)
	local step = wanted.DecayMinutes * 60
	local current = CrewRules.stars(wanted, stars, at, now)
	local newAt
	if current <= 0 then
		newAt = now
	else
		local faded = stars - current
		newAt = at + faded * step
	end
	if heistsDone <= wanted.FreeHeists then
		return current, newAt
	end
	return math.min(wanted.Max, current + 1), newAt
end

-- Seconds until the next star fades (nil = no stars).
function CrewRules.nextFade(wanted: any, stars: number, at: number, now: number): number?
	if CrewRules.stars(wanted, stars, at, now) <= 0 then
		return nil
	end
	local step = wanted.DecayMinutes * 60
	return step - (math.max(0, now - at) % step)
end

return CrewRules
