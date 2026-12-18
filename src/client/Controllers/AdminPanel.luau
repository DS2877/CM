--!strict
-- Admin dashboard (⚙️ top-right, admins only). The server re-checks every action
-- (Server/Services/Admin). "Guard brain" only changes what this client draws.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Remotes = require(Shared.Remotes)
local Nights = require(Shared.Config.Nights)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)

local AdminPanel = {}

local player = Players.LocalPlayer

local function send(action: string, arg: any?)
	Remotes.get(Remotes.Names.AdminAction):FireServer(action, arg)
end

function AdminPanel.start()
	local built = false
	local function build()
		if built or player:GetAttribute("IsAdmin") ~= true then
			return
		end
		built = true
		local gui = UI.new("ScreenGui", {
			Name = "AdminButton",
			ResetOnSpawn = false,
			DisplayOrder = 5,
			Parent = player:WaitForChild("PlayerGui"),
		})
		UI.autoScale(gui)
		local gear = UI.new("TextButton", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -14, 0, 10),
			Size = UDim2.fromOffset(48, 48),
			BackgroundColor3 = Color3.fromRGB(60, 62, 75),
			Text = "⚙️",
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			Parent = gui,
		}, { UI.corner(24), UI.stroke(Color3.fromRGB(20, 20, 25), 2.5) })

		local panel = Panel.new(
			"Admin",
			"ADMIN",
			Color3.fromRGB(90, 95, 120),
			Color3.fromRGB(25, 25, 40),
			Vector2.new(600, 400)
		)
		UI.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(130, 56),
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = panel.body,
		})
		local order = 0
		local function button(text: string, color: Color3, onPress: (b: TextButton, l: TextLabel) -> ())
			order += 1
			local b, l = Panel.button(
				{ LayoutOrder = order, Parent = panel.body },
				color,
				Color3.fromRGB(25, 25, 35),
				text
			)
			b.Activated:Connect(function()
				Sound.play("Click")
				onPress(b, l)
			end)
		end
		local money = Color3.fromRGB(110, 210, 110)
		local heist = Color3.fromRGB(255, 150, 60)
		local info = Color3.fromRGB(120, 180, 255)
		local danger = Color3.fromRGB(255, 90, 90)
		button("+$1K", money, function()
			send("cash", 1000)
		end)
		button("+$100K", money, function()
			send("cash", 100000)
		end)
		button("+10 Rep", money, function()
			send("rep", 10)
		end)
		button("+50 Rep", money, function()
			send("rep", 50)
		end)
		button("Skip 1 h", money, function()
			send("skip", 1)
		end)
		button("Skip 10 h", money, function()
			send("skip", 10)
		end)
		local starsChoice = 0
		button("Stars: 0", info, function(_, l)
			starsChoice = (starsChoice + 1) % 6
			l.Text = "Stars: " .. starsChoice
			send("stars", starsChoice)
		end)
		for level = 0, 5 do
			button("Alarm " .. level, heist, function()
				send("alarm", level)
			end)
		end
		-- Pick the next heist's night (cycles through Random and the five nights)
		local nightChoices = { "Random" }
		for _, n in Nights.List do
			table.insert(nightChoices, n.id)
		end
		local nightIndex = 1
		button("Night: Random", info, function(_, l)
			nightIndex = nightIndex % #nightChoices + 1
			local id = nightChoices[nightIndex]
			l.Text = "Night: " .. id
			send("night", id)
		end)
		button("End heist (pay)", heist, function()
			send("endHeist")
		end)
		button("Abort heist", heist, function()
			send("abortHeist")
		end)
		button("Skip 1st heist", heist, function()
			send("skipFirst")
		end)
		button("Open Frank", heist, function()
			send("frankOpen")
		end)
		button("Beat Frank", heist, function()
			send("frankWin")
		end)
		button("Frank: reset", heist, function()
			send("frankReset")
		end)
		button("Guard brain: OFF", info, function(_, l)
			local on = player:GetAttribute("ShowBrain") ~= true
			player:SetAttribute("ShowBrain", on)
			l.Text = if on then "Guard brain: ON" else "Guard brain: OFF"
		end)
		local armed = false
		button("Reset save", danger, function(_, l)
			if not armed then
				armed = true
				l.Text = "Tap again!"
				task.delay(3, function()
					armed = false
					l.Text = "Reset save"
				end)
				return
			end
			armed = false
			l.Text = "Reset save"
			send("reset")
		end)
		gear.Activated:Connect(function()
			Sound.play("Click")
			panel.toggle()
		end)
	end
	player:GetAttributeChangedSignal("IsAdmin"):Connect(build)
	build()
end

return AdminPanel
