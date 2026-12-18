--!strict
-- "Always a next step" (DESIGN.md §5): the one goal the line under your cash shows, e.g.
-- "Laundry: $340 to go" or "12 Rep to Mimmi". Pure: configs and a snapshot are passed in.

local Economy = if script then require(script.Parent.Economy) else (require :: any)("./Economy")
local Format = if script then require(script.Parent.Format) else (require :: any)("./Format")

local Goals = {}

export type State = {
	cash: number,
	rep: number,
	heists: number,
	levels: { [string]: number },
	crew: { [string]: string }, -- member id -> "locked" | "free" | "Business:HotDog" | "Job:Short"
	bossDone: boolean,
}

export type Goal = {
	text: string,
	kind: string, -- "heist" | "business" | "crew" | "boss" | "done"
	target: string, -- business id, member id or ""
	ready: boolean, -- you can do it right now (the line glows)
}

local function runner(state: State, id: string): boolean
	for _, s in state.crew do
		if s == "Business:" .. id then
			return true
		end
	end
	return false
end

-- Can the boss heist be started? (150 Rep and every place at level 5)
function Goals.bossOpen(city: any, state: State): boolean
	if state.rep < city.BossRep then
		return false
	end
	for _, b in city.Businesses do
		if (state.levels[b.id] or 0) < city.BossLevel then
			return false
		end
	end
	return true
end

-- What to buy towards `level` of business b: "Laundry: $340 to go" / "Buy the Laundry!"
local function buyGoal(city: any, state: State, b: any): Goal
	local level = state.levels[b.id] or 0
	local offer = Economy.nextBusiness(city, b.id, level, state.rep)
	if offer.reason == "rep" then
		return {
			text = (b.rep - state.rep) .. " Rep to the " .. b.name,
			kind = "heist",
			target = "",
			ready = false,
		}
	end
	local name = if level == 0 then b.name else b.name .. " Lv " .. offer.level
	if state.cash >= offer.price then
		return {
			text = (if level == 0 then "Buy the " .. b.name else "Upgrade: " .. name) .. "!",
			kind = "business",
			target = b.id,
			ready = true,
		}
	end
	return {
		text = name .. ": " .. Format.cash(offer.price - state.cash) .. " to go",
		kind = "business",
		target = b.id,
		ready = false,
	}
end

function Goals.next(city: any, crew: any, state: State): Goal
	if state.heists == 0 then
		return { text = "Rob the Pawn Shop! Tap HEIST", kind = "heist", target = "", ready = true }
	end
	local first = city.Businesses[1]
	if (state.levels[first.id] or 0) == 0 then
		return buyGoal(city, state, first)
	end
	-- a free crew member and a place nobody runs: put them to work
	for _, m in crew.Members do
		if state.crew[m.id] == "free" then
			for _, b in city.Businesses do
				if (state.levels[b.id] or 0) > 0 and not runner(state, b.id) then
					return {
						text = "Put " .. m.name .. " in your " .. b.name .. " (CREW)",
						kind = "crew",
						target = m.id,
						ready = true,
					}
				end
			end
		end
	end
	-- a crew member who's close
	for _, m in crew.Members do
		if
			state.crew[m.id] == "locked"
			and state.heists >= m.unlockHeists
			and m.unlockRep - state.rep <= 15
		then
			return {
				text = (m.unlockRep - state.rep) .. " Rep to " .. m.name,
				kind = "heist",
				target = "",
				ready = false,
			}
		end
	end
	-- the next place to buy
	for _, b in city.Businesses do
		if (state.levels[b.id] or 0) == 0 then
			return buyGoal(city, state, b)
		end
	end
	if not state.bossDone then
		if Goals.bossOpen(city, state) then
			return { text = "Frank the Hot Dog Baron is waiting!", kind = "boss", target = "", ready = true }
		end
		-- the cheapest place still under the boss level
		local best: Goal? = nil
		local bestPrice = math.huge
		for _, b in city.Businesses do
			local level = state.levels[b.id] or 0
			if level < city.BossLevel then
				local offer = Economy.nextBusiness(city, b.id, level, state.rep)
				if offer.price < bestPrice then
					best, bestPrice = buyGoal(city, state, b), offer.price
				end
			end
		end
		if best then
			return best
		end
		return {
			text = (city.BossRep - state.rep) .. " Rep to Frank",
			kind = "heist",
			target = "",
			ready = false,
		}
	end
	-- after Frank: the cheapest upgrade left
	local best: Goal? = nil
	local bestPrice = math.huge
	for _, b in city.Businesses do
		local offer = Economy.nextBusiness(city, b.id, state.levels[b.id] or 0, state.rep)
		if offer.reason == nil and offer.price < bestPrice then
			best, bestPrice = buyGoal(city, state, b), offer.price
		end
	end
	return best or { text = "The whole block is yours!", kind = "done", target = "", ready = false }
end

-- How much of the city is yours, 0..100: your places' levels, and Frank's turf at the end.
function Goals.percentYours(city: any, levels: { [string]: number }, bossDone: boolean): number
	if bossDone then
		return 100
	end
	local sum, max = 0, 0
	for _, b in city.Businesses do
		sum += levels[b.id] or 0
		max += city.MaxLevel
	end
	return math.floor(sum / max * city.PercentBeforeBoss)
end

return Goals
