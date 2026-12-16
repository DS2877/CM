--!strict
-- City of Thieves server entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Services = script.Services

local Data = require(Services.Data)
local City = require(Services.City)
local Heist = require(Services.Heist)
local Economy = require(Services.Economy)
local Crew = require(Services.Crew)
local Admin = require(Services.Admin)

Remotes.setup()
City.build()
Heist.setup()
Economy.setup()
Crew.setup()
Admin.setup()

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and not Heist.isInHeist(player) then
			City.applyMovement(humanoid)
			-- respawn on your own block
			character:WaitForChild("HumanoidRootPart", 10)
			task.defer(City.sendHome, player)
		end
	end)
	local data = Data.load(player)
	if not data then
		return
	end
	City.assign(player)
	Economy.join(player)
	City.sendHome(player)
	player:SetAttribute("Loaded", true)
	Crew.join(player)
end

local function onPlayerRemoving(player: Player)
	Heist.onLeave(player)
	Economy.leave(player)
	City.release(player)
	Data.release(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
