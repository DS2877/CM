--!strict
-- City HUD (DESIGN.md §6 "Staden"): Cash and Rep pills top-left, the HEIST button bottom-right,
-- and short notices at the bottom. Mobile first: big buttons, nothing needs hover.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)

local CityHUD = {}

local player = Players.LocalPlayer
local noticeHolder: Frame? = nil
local heistButton: TextButton? = nil
local blocked = false -- the result card is open

local GLASS = Color3.fromRGB(20, 22, 32)

local function pill(parent: Instance, y: number, icon: string, color: Color3): TextLabel
	local frame = UI.new("Frame", {
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(170, 40),
		BackgroundColor3 = GLASS,
		BackgroundTransparency = 0.25,
		Parent = parent,
	}, { UI.corner(20), UI.stroke(color, 2.5) })
	UI.label({
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(32, 32),
		Text = icon,
		Font = Enum.Font.GothamBold,
		Parent = frame,
	})
	return UI.bigText({
		Position = UDim2.fromOffset(42, 6),
		Size = UDim2.new(1, -52, 0, 28),
		Text = "0",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color,
		Parent = frame,
	})
end

function CityHUD.notice(text: string)
	local holder = noticeHolder
	if not holder then
		return
	end
	local label = UI.bigText({
		Size = UDim2.new(1, 0, 0, 30),
		Text = text,
		TextColor3 = Color3.fromRGB(255, 240, 200),
		Parent = holder,
	})
	task.delay(2.6, function()
		UI.tween(label, 0.4, { TextTransparency = 1 })
		task.wait(0.45)
		label:Destroy()
	end)
	local labels = holder:GetChildren()
	local count = 0
	for _, c in labels do
		if c:IsA("TextLabel") then
			count += 1
		end
	end
	if count > 3 then
		for _, c in labels do
			if c:IsA("TextLabel") and c ~= label then
				c:Destroy()
				break
			end
		end
	end
end

local function refreshHeistButton()
	local b = heistButton
	if b then
		b.Visible = player:GetAttribute("InHeist") ~= true and not blocked
	end
end

-- The result card hides the HEIST button while it's open.
function CityHUD.setBlocked(value: boolean)
	blocked = value
	refreshHeistButton()
end

function CityHUD.start()
	local gui = UI.new("ScreenGui", {
		Name = "CityHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 2,
		Parent = player:WaitForChild("PlayerGui"),
	})
	UI.autoScale(gui)

	local cash = pill(gui, 56, "💵", Color3.fromRGB(120, 235, 120))
	local rep = pill(gui, 102, "⭐", Color3.fromRGB(255, 215, 80))
	-- during a heist the same spots show the van value and your stack (HeistController)
	local function pills()
		local inHeist = player:GetAttribute("InHeist") == true
		local cashPill = cash.Parent :: Frame
		local repPill = rep.Parent :: Frame
		cashPill.Visible = not inHeist
		repPill.Visible = not inHeist
	end
	player:GetAttributeChangedSignal("InHeist"):Connect(pills)
	pills()
	local function refresh()
		local c = player:GetAttribute("Cash")
		local r = player:GetAttribute("Rep")
		cash.Text = Format.cash(if typeof(c) == "number" then c else 0)
		rep.Text = Format.number(if typeof(r) == "number" then r else 0) .. " Rep"
	end
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		refresh()
		UI.bump(cash.Parent :: GuiObject)
	end)
	player:GetAttributeChangedSignal("Rep"):Connect(refresh)
	refresh()

	local button, label = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -150),
		Size = UDim2.fromOffset(170, 110),
		Parent = gui,
	}, Color3.fromRGB(255, 130, 40), Color3.fromRGB(120, 45, 10), "HEIST!")
	label.Size = UDim2.new(1, -12, 0, 60)
	UI.label({
		Position = UDim2.new(0, 6, 1, -40),
		Size = UDim2.new(1, -12, 0, 28),
		Text = "Rob the Pawn Shop",
		Font = Enum.Font.FredokaOne,
		Parent = button,
	})
	button.Activated:Connect(function()
		Sound.play("Click")
		button.Visible = false
		Remotes.get(Remotes.Names.HeistStart):FireServer()
		task.delay(3, refreshHeistButton)
	end)
	heistButton = button
	player:GetAttributeChangedSignal("InHeist"):Connect(refreshHeistButton)
	refreshHeistButton()

	noticeHolder = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(460, 100),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		UI.new("UIListLayout", {
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	Remotes.get(Remotes.Names.Notice).OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and typeof(payload.text) == "string" then
			CityHUD.notice(payload.text)
		end
	end)
end

return CityHUD
