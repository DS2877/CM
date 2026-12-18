--!strict
-- Lune test runner: `lune run tests`
local process = require("@lune/process")

local suites = {
	{ name = "Format", run = require("./Format.spec") },
	{ name = "HeistRules", run = require("./HeistRules.spec") },
	{ name = "BankGeo", run = require("./BankGeo.spec") },
	{ name = "GuardBrain", run = require("./GuardBrain.spec") },
	{ name = "SecurityCam", run = require("./SecurityCam.spec") },
	{ name = "Idle", run = require("./Idle.spec") },
	{ name = "District", run = require("./District.spec") },
	{ name = "Crew", run = require("./Crew.spec") },
	{ name = "Goals", run = require("./Goals.spec") },
	{ name = "Simulate", run = require("./Simulate.spec") },
}

local failures = 0
for _, suite in suites do
	local ok, err = pcall(suite.run :: any)
	if ok then
		print("PASS  " .. suite.name)
	else
		failures += 1
		print("FAIL  " .. suite.name .. "\n      " .. tostring(err))
	end
end

if failures > 0 then
	print(string.format("\n%d suite(s) failed", failures))
	process.exit(1)
end
print("\nAll tests passed")
