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
local cashPillRef: Frame? = nil
local heistButton: TextButton? = nil
local blocked = false -- the result card is open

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

-- Screen centre of the cash pill (flying bills land here), or nil before the HUD exists.
function CityHUD.cashTarget(): Vector2?
	local pill = cashPillRef
	if not pill or not pill.Visible then
		return nil
	end
	return pill.AbsolutePosition + pill.AbsoluteSize / 2
end

function CityHUD.bumpCash()
	local pill = cashPillRef
	if pill then
		UI.bump(pill)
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
	local top = UI.topRow(gui)
	local cashPill, cash = UI.pill(top, "💵", Color3.fromRGB(130, 240, 130), 150, 1)
	cashPillRef = cashPill
	local repPill, rep = UI.pill(top, "⭐", Color3.fromRGB(255, 215, 90), 130, 2)
	-- during a heist the same row shows the van value and your stack (HeistController)
	local function pills()
		local inHeist = player:GetAttribute("InHeist") == true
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
		UI.bump(cashPill)
	end)
	player:GetAttributeChangedSignal("Rep"):Connect(refresh)
	refresh()

	local button, label = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -170),
		Size = UDim2.fromOffset(150, 92),
		Parent = gui,
	}, Color3.fromRGB(255, 130, 40), Color3.fromRGB(120, 45, 10), "HEIST!")
	UI.scaleObject(button)
	label.Position = UDim2.fromOffset(8, 8)
	label.Size = UDim2.new(1, -16, 0, 48)
	UI.label({
		Position = UDim2.new(0, 8, 1, -32),
		Size = UDim2.new(1, -16, 0, 22),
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
	UI.scaleObject(noticeHolder :: Frame)
	Remotes.get(Remotes.Names.Notice).OnClientEvent:Connect(function(payload: any)
		if typeof(payload) == "table" and typeof(payload.text) == "string" then
			CityHUD.notice(payload.text)
		end
	end)
end

return CityHUD
