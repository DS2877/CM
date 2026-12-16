--!strict
-- Who may open the admin dashboard. The experience owner is always an admin (user-owned game:
-- the creator; group-owned: rank >= GroupMinRank). Everyone is an admin in Studio for testing.
-- Add extra admins by user id here. Every action is re-checked in Server/Services/Admin.

local Admin = {
	UserIds = {} :: { number },
	GroupMinRank = 254,
	GiveCash = { 1000, 100000 },
	GiveRep = { 10, 50 },
}

return Admin
