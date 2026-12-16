--!strict
-- All RemoteEvents in one place. The server creates them, clients wait for them.
-- Client -> server remotes carry intents only ("act on plot 3"), never values.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Names = {
	-- client -> server (intents only, never values)
	HeistStart = "HeistStart", -- () start a heist (HEIST button / AGAIN / walk into the van)
	HeistReady = "HeistReady", -- (heistId: number) the bank is built on the client
	HeistGrab = "HeistGrab", -- (itemId: number)
	HeistThrow = "HeistThrow", -- () throw the top item
	HeistLoad = "HeistLoad", -- () load the stack into the van
	HeistDrive = "HeistDrive", -- () drive off and end the heist
	AdminAction = "AdminAction", -- (action: string, arg: any) admins only, re-checked on the server
	-- server -> client
	HeistBegin = "HeistBegin", -- (Types.HeistBegin) build the bank
	HeistTick = "HeistTick", -- (Types.HeistTick) 10x per second: guards, alarm, police, van
	HeistEvent = "HeistEvent", -- (Types.HeistEvent) item moved, thrown, loaded, caught, spotted
	HeistResult = "HeistResult", -- (Types.HeistResult) the heist is over
	Notice = "Notice", -- ({ text: string }) short message at the bottom
}

local FOLDER_NAME = "Remotes"

local function folder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing :: Folder
		end
		local f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = ReplicatedStorage
		return f
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

-- Server: create every remote up front.
function Remotes.setup()
	assert(RunService:IsServer(), "Remotes.setup is server-only")
	local f = folder()
	for _, name: string in Remotes.Names :: { [string]: string } do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
	end
end

function Remotes.get(name: string): RemoteEvent
	local f = folder()
	if RunService:IsServer() then
		local r = f:FindFirstChild(name)
		assert(r and r:IsA("RemoteEvent"), "Unknown remote " .. name)
		return r
	end
	return f:WaitForChild(name) :: RemoteEvent
end

return Remotes
