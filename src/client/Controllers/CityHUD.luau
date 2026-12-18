--!strict
-- City HUD (DESIGN.md §6 "Staden"): Cash and Rep pills top-left, the HEIST button bottom-right,
-- and short notices at the bottom. Mobile first: big buttons, nothing needs hover.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Format = require(Shared.Format)
local CrewConfig = require(Shared.Config.Crew)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)

local CityHUD = {}

local player = Players.LocalPlayer
local noticeHolder: Frame? = nil
local cashPillRef: Frame? = nil
local topRowRef: Frame? = nil
local heistButton: TextButton? = nil
local frankButton: TextButton? = nil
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
	local f = frankButton
	if f then
		f.Visible = player:GetAttribute("InHeist") ~= true
			and not blocked
			and player:GetAttribute("BossOpen") == true
	end
end

-- The result card hides the HEIST button while it's open.
function CityHUD.setBlocked(value: boolean)
	blocked = value
	refreshHeistButton()
end

-- Is a heist or its result card on screen? (cards like the welcome card wait for this)
function CityHUD.busy(): boolean
	return blocked or player:GetAttribute("InHeist") == true
end

-- The top row (Cash, Rep, …), for things placed under it.
function CityHUD.topRow(): Frame?
	return topRowRef
end

-- A round-ended button in the top row (hidden during heists), e.g. CREW.
function CityHUD.addTopButton(text: string, color: Color3, width: number, order: number): TextButton
	local row = topRowRef
	assert(row, "CityHUD.start first")
	local b: TextButton = UI.new("TextButton", {
		Size = UDim2.fromOffset(width, 40),
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Text = "",
		LayoutOrder = order,
		Parent = row,
	}, { UI.corner(20), UI.stroke(color:Lerp(Color3.new(0, 0, 0), 0.45), 2.5) })
	UI.bigText({
		Position = UDim2.fromOffset(8, 5),
		Size = UDim2.new(1, -16, 1, -10),
		Text = text,
		Parent = b,
	}, color:Lerp(Color3.new(0, 0, 0), 0.5), 2)
	local function vis()
		b.Visible = player:GetAttribute("InHeist") ~= true
	end
	player:GetAttributeChangedSignal("InHeist"):Connect(vis)
	vis()
	return b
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
	topRowRef = top
	local cashPill, cash = UI.pill(top, "💵", Color3.fromRGB(130, 240, 130), 150, 1)
	cashPillRef = cashPill
	local repPill, rep = UI.pill(top, "⭐", Color3.fromRGB(255, 215, 90), 130, 2)
	-- during a heist the same row shows the van value and your stack (HeistController)
	-- wanted stars (only when you have some)
	local starsPill, starsLabel = UI.pill(top, "🚨", Color3.fromRGB(255, 230, 90), 150, 3)
	local function pills()
		local inHeist = player:GetAttribute("InHeist") == true
		cashPill.Visible = not inHeist
		repPill.Visible = not inHeist
		local st = player:GetAttribute("Stars")
		local n = if typeof(st) == "number" then st else 0
		starsPill.Visible = not inHeist and n > 0
		starsLabel.Text = string.rep("★", n) .. string.rep("☆", math.max(0, CrewConfig.Wanted.Max - n))
	end
	player:GetAttributeChangedSignal("Stars"):Connect(function()
		pills()
		UI.bump(starsPill)
	end)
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

	-- The boss heist (DESIGN.md §5): a gold button above HEIST once Frank is open
	local frank, frankLabel = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -278),
		Size = UDim2.fromOffset(150, 92),
		Parent = gui,
	}, Color3.fromRGB(255, 205, 50), Color3.fromRGB(150, 70, 10), "ROB FRANK!")
	UI.scaleObject(frank)
	frankLabel.Position = UDim2.fromOffset(8, 8)
	frankLabel.Size = UDim2.new(1, -16, 0, 48)
	UI.label({
		Position = UDim2.new(0, 8, 1, -32),
		Size = UDim2.new(1, -16, 0, 22),
		Text = "🌭 The Hot Dog Baron",
		Font = Enum.Font.FredokaOne,
		Parent = frank,
	})
	frank.Activated:Connect(function()
		Sound.play("Click")
		frank.Visible = false
		Remotes.get(Remotes.Names.HeistStart):FireServer(false, true)
		task.delay(3, refreshHeistButton)
	end)
	frankButton = frank
	task.spawn(function()
		while frank.Parent do
			task.wait(2.2)
			if frank.Visible then
				UI.bump(frankLabel, 0.12) -- (the button itself already has a UIScale)
			end
		end
	end)
	player:GetAttributeChangedSignal("BossOpen"):Connect(refreshHeistButton)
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
