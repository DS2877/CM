--!strict
local SecurityCam = require("../src/shared/SecurityCam")
local BankGeo = require("../src/shared/BankGeo")
local Bank = require("../src/shared/Config/Bank")
local Guards = require("../src/shared/Config/Guards")
local A = require("./Assert")

return function()
	local S = Bank.Scale
	local geo = BankGeo.new(Bank)
	local cfg = Guards.Camera
	local def = Guards.Cameras[1]
	A.eq(BankGeo.roomAt(geo, def.x, def.z), "Hallway", "camera hangs in the hallway")

	-- Sweeps: after half a period it points at the other side
	local cam = SecurityCam.new(def)
	local startYaw = cam.yaw
	for _ = 1, 30 do
		SecurityCam.step(cam, 0.1, geo, cfg, 0, nil, nil, false, 1)
	end
	A.near(cam.yaw, def.yaw + math.rad(def.sweep), 0.05, "other end after 3 s")
	A.near(startYaw, def.yaw - math.rad(def.sweep), 1e-6)

	-- Standing in the light for 1 s raises the alarm, then a 15 s cooldown
	cam = SecurityCam.new(def)
	cam.sweep = 0 -- hold it still, pointing straight down the hallway
	local function standFor(seconds: number, x: number, z: number, hidden: boolean?): number
		local alarms = 0
		local t = 0
		while t < seconds - 1e-9 do
			if SecurityCam.step(cam, 0.1, geo, cfg, 0, x, z, hidden == true, 1) then
				alarms += 1
			end
			t += 0.1
		end
		return alarms
	end
	A.eq(standFor(0.8, S * 60, S * 28), 0, "not yet")
	A.eq(standFor(0.3, S * 60, S * 28), 1, "alarm after 1 s")
	A.eq(standFor(5, S * 60, S * 28), 0, "cooldown")
	A.eq(standFor(11, S * 60, S * 28), 1, "again after 15 s")

	-- Not through walls, not when hidden, not when blinded by smoke
	cam = SecurityCam.new(def)
	cam.sweep = 0
	A.eq(standFor(3, S * 60, S * 20), 0, "office is behind the wall")
	A.eq(standFor(3, S * 60, S * 28, true), 0, "hidden")
	cam.blind = 5
	A.eq(standFor(3, S * 60, S * 28), 0, "smoke")

	-- Faster sweep from alarm 3
	local slow, fast = SecurityCam.new(def), SecurityCam.new(def)
	SecurityCam.step(slow, 1, geo, cfg, 0, nil, nil, false, 1)
	SecurityCam.step(fast, 1, geo, cfg, 3, nil, nil, false, 1)
	A.truthy(fast.phase > slow.phase, "sweeps faster at alarm 3")

	A.eq(#SecurityCam.snapshot(cam), 5)
end
