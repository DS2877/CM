--!strict
-- Build gate (DESIGN.md §4): the boss may not open faster than 2 h for an active player or
-- slower than 48 h for an idle one.
local SimCore = require("../tools/simcore")

return function()
	local ok, why = SimCore.check(SimCore.runAll())
	if not ok then
		error(why)
	end
end
