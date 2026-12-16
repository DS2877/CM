--!strict
local Idle = require("../src/shared/Idle")
local City = require("../src/shared/Config/City")
local A = require("./Assert")

return function()
	local hotdog, laundry, arcade = City.Businesses[1], City.Businesses[2], City.Businesses[3]
	A.eq(Idle.price(City, hotdog, 1), 100)
	A.eq(Idle.price(City, hotdog, 2), 155)
	-- design doc: total to level 5
	A.near(Idle.totalPrice(City, hotdog, 5), 1445, 2)
	A.near(Idle.totalPrice(City, laundry, 5), 13004, 3)
	A.near(Idle.totalPrice(City, arcade, 5), 86690, 5)
	A.eq(Idle.incomePerMinute(City, { HotDog = 2, Laundry = 1 }), 34)
	A.near(Idle.incomePerMinute(City, { HotDog = 2 }, 0.5), 18)
	A.eq(Idle.elapsed(City, 100, 50, true), 0, "negative time counts as 0")
	A.eq(Idle.elapsed(City, 0, 20 * 3600, true), 10 * 3600, "offline capped at 10 h")
	local rep, left = Idle.repFor(City, 31 * 60)
	A.eq(rep, 2)
	A.eq(left, 60)
end
