--!strict
-- What you can buy next and for how much (DESIGN.md §3 "Ditt kvarter", §4 "Ställen" and
-- "Egna uppgraderingar"). Pure: configs are passed in. The server uses this to decide, the
-- client only to draw the buy card.

local Idle = if script then require(script.Parent.Idle) else (require :: any)("./Idle")

local Economy = {}

export type Offer = {
	price: number, -- 0 when nothing more can be bought
	level: number, -- the level (or gear step) you'd get
	reason: string?, -- nil = can buy (if the cash is there); "max" | "rep"
}

function Economy.business(city: any, id: string): any?
	for _, b in city.Businesses do
		if b.id == id then
			return b
		end
	end
	return nil
end

-- 0 = not bought (the run-down building), then 1..#LookLevels: the look for this level.
function Economy.tier(city: any, level: number): number
	local tier = 0
	for i, at in city.LookLevels do
		if level >= at then
			tier = i
		end
	end
	return tier
end

-- The next level of business `id` for someone at `level` with `rep`.
function Economy.nextBusiness(city: any, id: string, level: number, rep: number): Offer
	local b = Economy.business(city, id)
	if not b or level >= city.MaxLevel then
		return { price = 0, level = level, reason = "max" }
	end
	local nextLevel = level + 1
	local offer: Offer = { price = Idle.price(city, b, nextLevel), level = nextLevel, reason = nil }
	if level == 0 and rep < b.rep then
		offer.reason = "rep"
	end
	return offer
end

-- The next step of your Backpack or Sneakers (`step` = steps bought so far, 0 = none).
function Economy.nextGear(heist: any, step: number): Offer
	local prices = heist.GearPrices
	if step >= #prices then
		return { price = 0, level = step, reason = "max" }
	end
	return { price = prices[step + 1], level = step + 1, reason = nil }
end

-- Income per minute of one business at `level`.
function Economy.businessIncome(city: any, id: string, level: number): number
	local b = Economy.business(city, id)
	return if b then b.incomePerLevel * level else 0
end

return Economy
