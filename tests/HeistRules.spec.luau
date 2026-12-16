--!strict
local HeistRules = require("../src/shared/HeistRules")
local Heist = require("../src/shared/Config/Heist")
local Loot = require("../src/shared/Config/Loot")
local A = require("./Assert")

return function()
	-- K = max(150, 20 x income per minute)
	A.eq(HeistRules.heistValue(Heist, 0), 150, "K with no income")
	A.eq(HeistRules.heistValue(Heist, 7), 150, "K below the floor")
	A.eq(HeistRules.heistValue(Heist, 30), 600, "K = 20 min of income")

	-- Item values are shares of K
	A.eq(HeistRules.itemValue(Loot, "Small", 150), 6)
	A.eq(HeistRules.itemValue(Loot, "Medium", 1000), 90)
	A.eq(HeistRules.itemValue(Loot, "Large3", 1000), 150)
	A.eq(HeistRules.itemValue(Loot, "Large4", 1000), 220)
	A.eq(HeistRules.itemValue(Loot, "Dream", 1000), 350)
	A.eq(HeistRules.itemValue(Loot, "Pig", 1000), 400)
	A.eq(HeistRules.slots(Loot, "Pig"), 5)

	-- Every loot kind points at a real size, and every size has kinds
	for id, kind in Loot.Kinds do
		A.truthy(Loot.Sizes[kind.size], "size of " .. id)
		A.truthy(#kind.parts > 0, "parts of " .. id)
	end
	for size, kinds in Loot.BySize do
		A.truthy(Loot.Sizes[size], "BySize " .. size)
		for _, k in kinds do
			A.eq(Loot.Kinds[k].size, size, "kind " .. k)
		end
	end
	A.eq(#Loot.DreamOrder, 12, "12 dream items")

	-- Stack: 8 slots, 16 studs/s minus 0.5 per slot
	A.eq(HeistRules.capacity(Heist, 0), 8)
	A.eq(HeistRules.capacity(Heist, 3), 14)
	A.eq(HeistRules.capacity(Heist, 99), 14, "capacity clamps")
	A.eq(HeistRules.speed(Heist, 0, 0), 16)
	A.eq(HeistRules.speed(Heist, 4, 0), 14)
	A.near(HeistRules.speed(Heist, 4, 3), 14.6)
	-- Empty you outrun a guard; from 4 slots up the guard catches up (DESIGN.md §2)
	A.truthy(HeistRules.speed(Heist, 0, 0) > 14.5, "empty is faster than a chasing guard")
	A.truthy(HeistRules.speed(Heist, 4, 0) < 14.5, "4 slots is slower than a chasing guard")
	A.near(HeistRules.detectMultiplier(Heist, 5), 1.2)

	-- Alarm
	A.eq(HeistRules.alarmBonus(Heist, 2), 0)
	A.near(HeistRules.alarmBonus(Heist, 3), 0.2)
	A.near(HeistRules.alarmBonus(Heist, 5), 0.6)
	A.near(HeistRules.alarmBonus(Heist, 9), 0.6, nil, "clamped")
	A.eq(HeistRules.raiseAlarm(Heist, 4, 3, false), 5)
	A.eq(HeistRules.raiseAlarm(Heist, 1, 3, true), 2, "first heist stops at 2")
	A.near(HeistRules.guardSpeedMultiplier(Heist, 4), 1.1)
	A.eq(HeistRules.guardSpeedMultiplier(Heist, 2), 1)

	-- Payout: bonus per item, police take half, 200 % cap, first-heist minimum
	local loaded = { { value = 100, bonus = 0 }, { value = 100, bonus = 0.6 } }
	A.eq(HeistRules.vanValue(loaded), 260)
	local p = HeistRules.payout(Heist, 1000, loaded, false, false)
	A.eq(p.total, 260)
	local police = HeistRules.payout(Heist, 1000, loaded, true, false)
	A.eq(police.policeTook, 130)
	A.eq(police.total, 130)
	local big = HeistRules.payout(Heist, 100, { { value = 500, bonus = 0 } }, false, false)
	A.eq(big.total, 200, "capped at 200 % of K")
	A.eq(big.capped, 300)
	local first = HeistRules.payout(Heist, 150, { { value = 12, bonus = 0 } }, false, true)
	A.eq(first.total, 120, "first heist pays at least $120")
	A.eq(first.minimumAdded, 108)
	local empty = HeistRules.payout(Heist, 150, {}, false, false)
	A.eq(empty.total, 0)

	-- Rep
	A.eq(HeistRules.rep(Heist, true), 10)
	A.eq(HeistRules.rep(Heist, false), 15)
end
