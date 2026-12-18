--!strict
-- City of Thieves client entry point. The client only renders and sends intents.

local Players = game:GetService("Players")

local player = Players.LocalPlayer
local Controllers = script.Controllers

local CityHUD = require(Controllers.CityHUD)
local HeistController = require(Controllers.HeistController)
local LootStack = require(Controllers.LootStack)
local AdminPanel = require(Controllers.AdminPanel)
local DistrictUI = require(Controllers.DistrictUI)
local CrewUI = require(Controllers.CrewUI)
local GoalUI = require(Controllers.GoalUI)
local BossScene = require(Controllers.BossScene)
local Look = require(script.Util.Look)

Look.apply("City")

-- Stacks and heist events can arrive before our data is loaded.
LootStack.start()
HeistController.start()

local waited = 0
while player:GetAttribute("Loaded") ~= true and waited < 60 do
	waited += task.wait(0.1)
end

CityHUD.start()
DistrictUI.start()
CrewUI.start()
GoalUI.start()
BossScene.start()
AdminPanel.start()
