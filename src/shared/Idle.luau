--!strict
-- Income and Rep between two moments (DESIGN.md §3 "Medan du är borta", §4 "Ställen").
-- Online and offline use the same functions. Pure module: Config/City is passed in.
-- M1 only needs incomePerMinute (for the heist value K); the rest is used by tools/simulate and M3/M4.

local Idle = {}

-- Price to buy level `level` (1 = buying the business).
function Idle.price(city: any, business: any, level: number): number
	return math.floor(business.price * city.PriceGrowth ^ (level - 1) + 0.5)
end

-- Total cost from level 0 up to `level`.
function Idle.totalPrice(city: any, business: any, level: number): number
	local sum = 0
	for l = 1, level do
		sum += Idle.price(city, business, l)
	end
	return sum
end

-- $ per minute from business levels { [id] = level }. `bonus` = extra share (crew etc.).
function Idle.incomePerMinute(city: any, levels: { [string]: number }, bonus: number?): number
	local total = 0
	for _, b in city.Businesses do
		total += b.incomePerLevel * (levels[b.id] or 0)
	end
	return total * (1 + (bonus or 0))
end

-- Seconds between two server times that count (negative = 0, capped for offline).
function Idle.elapsed(city: any, from: number, to: number, offline: boolean): number
	local dt = math.max(0, to - from)
	if offline then
		dt = math.min(dt, city.OfflineCapHours * 3600)
	end
	return dt
end

-- Rep earned over `seconds` (+1 every RepEveryMinutes). Returns whole Rep and leftover seconds.
function Idle.repFor(city: any, seconds: number): (number, number)
	local every = city.RepEveryMinutes * 60
	local rep = math.floor(seconds / every)
	return rep, seconds - rep * every
end

return Idle
