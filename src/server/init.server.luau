--!strict
-- City of Thieves server entry point.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Services = script.Services

local Data = require(Services.Data)
local City = require(Services.City)
local Heist = require(Services.Heist)
local Admin = require(Services.Admin)

Remotes.setup()
City.build()
Heist.setup()
Admin.setup()

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") and not Heist.isInHeist(player) then
			City.applyMovement(humanoid)
		end
	end)
	local data = Data.load(player)
	if not data then
		return
	end
	Admin.sync(player)
	player:SetAttribute("Loaded", true)
end

local function onPlayerRemoving(player: Player)
	Heist.onLeave(player)
	Data.release(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
