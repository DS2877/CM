--!strict
-- Tiny assertions for the Lune specs.
local Assert = {}

function Assert.eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(
			string.format(
				"%sexpected %s, got %s",
				if what then what .. ": " else "",
				tostring(expected),
				tostring(actual)
			),
			2
		)
	end
end

function Assert.near(actual: number, expected: number, eps: number?, what: string?)
	if math.abs(actual - expected) > (eps or 1e-6) then
		error(
			string.format(
				"%sexpected ~%s, got %s",
				if what then what .. ": " else "",
				tostring(expected),
				tostring(actual)
			),
			2
		)
	end
end

function Assert.truthy(v: any, what: string?)
	if not v then
		error((what or "expected truthy") .. ", got " .. tostring(v), 2)
	end
end

function Assert.falsy(v: any, what: string?)
	if v then
		error((what or "expected falsy") .. ", got " .. tostring(v), 2)
	end
end

return Assert
