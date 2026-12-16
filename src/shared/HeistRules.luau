--!strict
-- Heist math (DESIGN.md §2, §4): value, weight, speed, alarm, bonus and the cap.
-- Pure module: configs are passed in, so it runs in Lune tests and in tools/simulate.

local HeistRules = {}

-- Heist value K = max(base, minutes * income per minute). Locked when the heist starts.
function HeistRules.heistValue(cfg: any, incomePerMinute: number): number
	return math.max(cfg.BaseValue, cfg.IncomeMinutes * math.max(0, incomePerMinute))
end

-- Value of one item of a size (rounded to whole dollars, at least $1).
function HeistRules.itemValue(loot: any, size: string, k: number): number
	local s = loot.Sizes[size]
	assert(s, "unknown loot size " .. size)
	return math.max(1, math.floor(s.share * k + 0.5))
end

function HeistRules.slots(loot: any, size: string): number
	return loot.Sizes[size].slots
end

-- Gear step (0 = nothing bought) -> carry capacity and speed lost per slot.
function HeistRules.capacity(cfg: any, backpack: number): number
	return cfg.Backpack[math.clamp(backpack, 0, #cfg.Backpack - 1) + 1]
end

function HeistRules.speed(cfg: any, slots: number, sneakers: number): number
	local perSlot = cfg.Sneakers[math.clamp(sneakers, 0, #cfg.Sneakers - 1) + 1]
	return math.max(cfg.MinSpeed, cfg.BaseSpeed - perSlot * slots)
end

-- Guards see you this many times further when you carry `slots`.
function HeistRules.detectMultiplier(cfg: any, slots: number): number
	return 1 + cfg.DetectPerSlot * slots
end

function HeistRules.alarmBonus(cfg: any, alarm: number): number
	return cfg.AlarmBonus[math.clamp(alarm, 0, cfg.AlarmMax)] or 0
end

function HeistRules.guardSpeedMultiplier(cfg: any, alarm: number): number
	return cfg.GuardSpeedAtAlarm[alarm] or 1
end

-- The highest alarm this heist can reach.
function HeistRules.alarmCap(cfg: any, firstHeist: boolean): number
	return if firstHeist then cfg.FirstHeistAlarmMax else cfg.AlarmMax
end

-- Raise the alarm by `steps`, capped. Returns the new level.
function HeistRules.raiseAlarm(cfg: any, alarm: number, steps: number, firstHeist: boolean): number
	return math.min(HeistRules.alarmCap(cfg, firstHeist), alarm + steps)
end

export type Loaded = { value: number, bonus: number }

-- What the van's load is worth: every item with the alarm bonus it got when loaded.
function HeistRules.vanValue(loaded: { Loaded }): number
	local total = 0
	for _, item in loaded do
		total += item.value * (1 + item.bonus)
	end
	return math.floor(total + 0.5)
end

export type Payout = {
	gross: number, -- van value
	policeTook: number,
	closeCall: number, -- added by CLOSE CALL
	capped: number, -- taken off by the 200 % cap
	minimumAdded: number, -- added by the first-heist minimum
	total: number,
}

-- Final payout. `police` = the police arrived before you drove off (they take a share).
-- `closeCall` = you drove off with under CloseCallSeconds left (+CloseCallBonus).
function HeistRules.payout(
	cfg: any,
	k: number,
	loaded: { Loaded },
	police: boolean,
	firstHeist: boolean,
	closeCall: boolean?
): Payout
	local gross = HeistRules.vanValue(loaded)
	local policeTook = if police then math.floor(gross * cfg.PoliceTakesVan + 0.5) else 0
	local extra = if closeCall and not police then math.floor(gross * cfg.CloseCallBonus + 0.5) else 0
	local afterPolice = gross - policeTook + extra
	local cap = math.floor(cfg.CapFraction * k + 0.5)
	local capped = math.max(0, afterPolice - cap)
	local total = afterPolice - capped
	local minimumAdded = 0
	if firstHeist and total < cfg.FirstHeistMinimum then
		minimumAdded = cfg.FirstHeistMinimum - total
		total = cfg.FirstHeistMinimum
	end
	return {
		gross = gross,
		policeTook = policeTook,
		closeCall = extra,
		capped = capped,
		minimumAdded = minimumAdded,
		total = total,
	}
end

-- Did you drive off just in time? policeLeft = seconds until the police (nil = not coming).
function HeistRules.isCloseCall(cfg: any, policeLeft: number?): boolean
	return policeLeft ~= nil and policeLeft > 0 and policeLeft < cfg.CloseCallSeconds
end

-- Lock picking -----------------------------------------------------------------------------
-- The marker slides 0 -> 1 -> 0 once per LockPeriod, starting at 0 when picking starts.
function HeistRules.lockMarker(cfg: any, elapsed: number): number
	local p = (elapsed / cfg.LockPeriod) % 1
	return if p < 0.5 then p * 2 else 2 - p * 2
end

-- Green zone width after `hits` good taps.
function HeistRules.lockZoneWidth(cfg: any, hits: number): number
	return math.max(cfg.LockMinZone, cfg.LockZone - cfg.LockShrink * hits)
end

-- Where the next green zone sits (its centre), from a 0..1 random number.
function HeistRules.lockZoneCenter(width: number, r: number): number
	return width / 2 + r * (1 - width)
end

-- Was the marker inside the zone at any moment in the last LockLatency seconds before `elapsed`?
-- (The phone's tap left a little earlier than the server sees it.)
function HeistRules.lockHit(cfg: any, elapsed: number, center: number, width: number): boolean
	local from = math.max(0, elapsed - cfg.LockLatency)
	local t = from
	while t <= elapsed + 1e-9 do
		if math.abs(HeistRules.lockMarker(cfg, t) - center) <= width / 2 then
			return true
		end
		t += 0.01
	end
	return false
end

function HeistRules.rep(cfg: any, chased: boolean): number
	return cfg.RepPerHeist + (if chased then 0 else cfg.RepNeverChased)
end

return HeistRules
