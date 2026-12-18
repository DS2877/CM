--!strict
-- All RemoteEvents in one place. The server creates them, clients wait for them.
-- Client -> server remotes carry intents only ("act on plot 3"), never values.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Names = {
	-- client -> server (intents only, never values)
	HeistStart = "HeistStart", -- (again: boolean?, boss: boolean?) start a heist (HEIST / AGAIN / ROB FRANK! / the van)
	HeistReady = "HeistReady", -- (heistId: number, gadget: string?) bank built, GO! pressed
	HeistGrab = "HeistGrab", -- (itemId: number | "keycard")
	HeistLock = "HeistLock", -- (doorId: string) start picking / tap the lock / open with the keycard
	HeistHide = "HeistHide", -- () hide in the nearest hiding spot, or come out
	HeistGadget = "HeistGadget", -- () use this heist's gadget
	HeistThrow = "HeistThrow", -- () throw the top item
	HeistLoad = "HeistLoad", -- () load the stack into the van
	HeistDrive = "HeistDrive", -- () drive off and end the heist
	BuyBusiness = "BuyBusiness", -- (id: string) buy the next level of your business (HotDog/Laundry/Arcade)
	BuyGear = "BuyGear", -- (kind: string) buy the next step of Backpack or Sneakers
	Collect = "Collect", -- () take everything on the welcome card
	CrewTask = "CrewTask", -- (member: string, task: string, target: string?) "Business" | "Job" | "Free"
	Tutorial = "Tutorial", -- (step: number) the tutorial step you've reached (only moves forward)
	BossSceneDone = "BossSceneDone", -- () the end scene showed Frank's sign falling: raise your flag
	AdminAction = "AdminAction", -- (action: string, arg: any) admins only, re-checked on the server
	-- server -> client
	HeistBegin = "HeistBegin", -- (Types.HeistBegin) build the bank
	HeistTick = "HeistTick", -- (Types.HeistTick) 10x per second: guards, alarm, police, van
	HeistEvent = "HeistEvent", -- (Types.HeistEvent) item, thrown, loaded, caught, spotted, door, lock...
	HeistResult = "HeistResult", -- (Types.HeistResult) the heist is over
	CityEvent = "CityEvent", -- (Types.CityEvent) income, level up, gear, while you were away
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
