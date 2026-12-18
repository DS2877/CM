--!strict
-- Your crew and the welcome card (DESIGN.md §3 "Gänget", "Medan du är borta", §6 "Välkommen
-- tillbaka"). CREW in the top row opens a panel with one bright card per member: run one of
-- your places, go on a job (30 min / 2 h / 8 h) or come home. The welcome card shows what you
-- earned while away and what the crew did, with one COLLECT button. When someone joins, a
-- big card says hello. Only intents go to the server (CrewTask, Collect).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local HeistConfig = require(Shared.Config.Heist)
local CrewConfig = require(Shared.Config.Crew)
local Loot = require(Shared.Config.Loot)
local CrewRules = require(Shared.CrewRules)
local Economy = require(Shared.Economy)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)
local Haptics = require(script.Parent.Parent.Util.Haptics)
local CityHUD = require(script.Parent.CityHUD)

local CrewUI = {}

local openPanel: (() -> ())? = nil

-- Open the crew panel (the goal line uses this).
function CrewUI.open()
	if openPanel then
		openPanel()
	end
end

local player = Players.LocalPlayer

local PLACES = {
	{ id = "HotDog", icon = "🌭" },
	{ id = "Laundry", icon = "🧺" },
	{ id = "Arcade", icon = "🕹️" },
}
local CREAM = Color3.fromRGB(255, 248, 230)
local INK = Color3.fromRGB(60, 40, 35)
local GREEN = Color3.fromRGB(110, 215, 110)
local GREY = Color3.fromRGB(185, 180, 190)
local SUNNY = Color3.fromRGB(255, 196, 60)

local function num(name: string): number
	local v = player:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

local function state(id: string): string
	local v = player:GetAttribute("Crew_" .. id)
	return if typeof(v) == "string" then v else "locked"
end

local function businessName(id: string): string
	local b = Economy.business(CityConfig, id)
	return if b then b.name else id
end

-- The member's state as (task, target): "free" -> ("", ""), "Job:Short" -> ("Job", "Short")
local function split(s: string): (string, string)
	local task, target = string.match(s, "^(%a+):(%a+)$")
	if task and target then
		return task, target
	end
	return if s == "free" then "" else s, ""
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

local function send(member: string, task: string, target: string?)
	Sound.play("Click")
	Remotes.get(Remotes.Names.CrewTask):FireServer(member, task, target)
end

-- One member's card in the panel. Returns a refresh function.
local function memberCard(parent: Instance, m: any, order: number): () -> ()
	local color = UI.rgb(m.color)
	local card: Frame = UI.new("Frame", {
		LayoutOrder = order,
		Size = UDim2.fromOffset(340, 318),
		BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.78),
		Parent = parent,
	}, { UI.corner(18), UI.stroke(color, 3) })
	local portrait: Frame = UI.new("Frame", {
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(66, 66),
		BackgroundColor3 = color,
		Parent = card,
	}, { UI.corner(33), UI.stroke(Color3.new(1, 1, 1), 3) })
	local face = UI.label({
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.new(1, -16, 1, -16),
		Text = m.icon,
		Font = Enum.Font.GothamBold,
		Parent = portrait,
	})
	UI.bigText({
		Position = UDim2.fromOffset(88, 10),
		Size = UDim2.new(1, -100, 0, 34),
		Text = m.name,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = card,
	}, color:Lerp(Color3.new(0, 0, 0), 0.45), 2.5)
	local status = UI.label({
		Position = UDim2.fromOffset(88, 46),
		Size = UDim2.new(1, -100, 0, 34),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		TextColor3 = INK,
		Font = Enum.Font.FredokaOne,
		Parent = card,
	})
	local function caption(text: string, y: number)
		UI.label({
			Position = UDim2.fromOffset(14, y),
			Size = UDim2.new(1, -28, 0, 18),
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color:Lerp(Color3.new(0, 0, 0), 0.4),
			Font = Enum.Font.FredokaOne,
			Parent = card,
		})
	end
	local function button(x: number, y: number, w: number, h: number): (TextButton, TextLabel)
		return Panel.button({
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			Parent = card,
		}, GREEN, Color3.fromRGB(30, 80, 30), "")
	end
	caption("RUN A PLACE (+50 %)", 84)
	local placeButtons: { { b: TextButton, l: TextLabel, id: string } } = {}
	for i, p in PLACES do
		local b, l = button(14 + (i - 1) * 106, 104, 98, 50)
		table.insert(placeButtons, { b = b, l = l, id = p.id })
		b.Activated:Connect(function()
			local task, target = split(state(m.id))
			if task == "Business" and target == p.id then
				send(m.id, "Free")
			elseif num("Biz_" .. p.id) < 1 then
				Sound.play("Denied")
				CityHUD.notice("Buy the " .. businessName(p.id) .. " first!")
			elseif task == "Job" then
				Sound.play("Denied")
			else
				send(m.id, "Business", p.id)
			end
		end)
	end
	caption("SEND ON A JOB (never fails!)", 162)
	local jobButtons: { { b: TextButton, l: TextLabel, job: any } } = {}
	for i, job in CrewConfig.Jobs do
		local b, l = button(14 + (i - 1) * 106, 182, 98, 62)
		table.insert(jobButtons, { b = b, l = l, job = job })
		b.Activated:Connect(function()
			local task = split(state(m.id))
			if task == "Job" then
				Sound.play("Denied")
			else
				send(m.id, "Job", job.id)
			end
		end)
	end
	-- job progress (over the job buttons' row while away)
	local barBack: Frame = UI.new("Frame", {
		Position = UDim2.fromOffset(14, 256),
		Size = UDim2.new(1, -28, 0, 46),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		Visible = false,
		Parent = card,
	}, { UI.corner(14), UI.stroke(color, 2) })
	local barFill: Frame = UI.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = color,
		Parent = barBack,
	}, { UI.corner(14) })
	local barText = UI.bigText({
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 1, -12),
		Text = "",
		ZIndex = 2,
		Parent = barBack,
	}, color:Lerp(Color3.new(0, 0, 0), 0.5), 2)
	local tip = UI.label({
		Position = UDim2.fromOffset(14, 256),
		Size = UDim2.new(1, -28, 0, 46),
		Text = "",
		TextWrapped = true,
		TextColor3 = INK,
		Font = Enum.Font.FredokaOne,
		Parent = card,
	})
	-- locked: a grey cover with how to get them
	local cover: Frame = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(150, 145, 165),
		BackgroundTransparency = 0.08,
		ZIndex = 10,
		Visible = false,
		Parent = card,
	}, { UI.corner(18) })
	UI.bigText({
		Position = UDim2.fromOffset(10, 40),
		Size = UDim2.new(1, -20, 0, 70),
		Text = "❓",
		ZIndex = 11,
		Parent = cover,
	})
	UI.bigText({
		Position = UDim2.fromOffset(10, 120),
		Size = UDim2.new(1, -20, 0, 40),
		Text = m.name,
		ZIndex = 11,
		Parent = cover,
	}, Color3.fromRGB(60, 55, 75), 2.5)
	local how = UI.label({
		Position = UDim2.fromOffset(16, 170),
		Size = UDim2.new(1, -32, 0, 90),
		Text = "",
		TextWrapped = true,
		ZIndex = 11,
		Font = Enum.Font.FredokaOne,
		Parent = cover,
	})

	return function()
		local s = state(m.id)
		cover.Visible = s == "locked"
		if s == "locked" then
			if m.unlockHeists > 0 and num("HeistsDone") < m.unlockHeists then
				how.Text = "Joins after your first heist!"
			else
				how.Text = string.format("Joins at %d ⭐ Rep (you have %d)", m.unlockRep, num("Rep"))
			end
			return
		end
		local task, target = split(s)
		local onJob = task == "Job"
		face.Text = m.icon
		if task == "" then
			status.Text = "Free. " .. m.heistText
		elseif task == "Business" then
			status.Text = "Running the " .. businessName(target) .. ". It earns 50 % more!"
		else
			status.Text = "On a job. Back soon with a story!"
		end
		for _, pb in placeButtons do
			local owned = num("Biz_" .. pb.id) >= 1
			local here = task == "Business" and target == pb.id
			local icon = ""
			for _, p in PLACES do
				if p.id == pb.id then
					icon = p.icon
				end
			end
			pb.l.Text = if here then icon .. " ✔" else icon
			pb.b.BackgroundColor3 = if here then SUNNY elseif owned and not onJob then GREEN else GREY
		end
		local income = num("IncomePerMinute")
		for _, jb in jobButtons do
			jb.l.Text = jb.job.label .. "\n+" .. Format.cash(CrewRules.jobReward(CrewConfig, jb.job, income))
			jb.b.BackgroundColor3 = if onJob then GREY else GREEN
		end
		barBack.Visible = onJob
		tip.Visible = not onJob
		if onJob then
			local job = CrewRules.job(CrewConfig, target)
			local ends = num("Crew_" .. m.id .. "_Ends")
			local left = ends - workspace:GetServerTimeNow()
			local total = if job then job.minutes * 60 else 1
			barFill.Size = UDim2.fromScale(math.clamp(1 - left / total, 0.03, 1), 1)
			barText.Text = "Back in " .. clock(left)
		else
			tip.Text = if task == "Business"
				then "Tap the ✔ place again to call them home."
				else "Or bring them on your next heist (pick them on the heist card)."
		end
	end
end

-- The cheapest thing you could buy with `cash` (for the welcome card), or nil.
local function affordable(cash: number): string?
	local best, bestPrice = nil, math.huge
	for _, p in PLACES do
		local level = num("Biz_" .. p.id)
		local offer = Economy.nextBusiness(CityConfig, p.id, level, num("Rep"))
		if offer.reason == nil and offer.price <= cash and offer.price < bestPrice then
			best = businessName(p.id) .. (if level == 0 then "" else " Lv " .. offer.level)
			bestPrice = offer.price
		end
	end
	for _, kind in { "Backpack", "Sneakers" } do
		local offer = Economy.nextGear(HeistConfig, num("Gear_" .. kind))
		if offer.reason == nil and offer.price <= cash and offer.price < bestPrice then
			best = kind .. " Lv " .. offer.level
			bestPrice = offer.price
		end
	end
	return best
end

local function duration(seconds: number): string
	local m = math.floor(seconds / 60)
	if m < 60 then
		return m .. " min"
	end
	local h = m // 60
	return if m % 60 == 0 then h .. " h" else string.format("%d h %d min", h, m % 60)
end

function CrewUI.start()
	-- The crew panel ---------------------------------------------------------------------------
	local panel = Panel.new(
		"Crew",
		"YOUR CREW",
		Color3.fromRGB(255, 170, 60),
		Color3.fromRGB(150, 70, 20),
		Vector2.new(730, 400)
	)
	UI.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 14),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel.body,
	})
	local refreshers: { () -> () } = {}
	for i, m in CrewConfig.Members do
		table.insert(refreshers, memberCard(panel.body, m, i))
	end
	local function refreshAll()
		if panel.isOpen() then
			for _, r in refreshers do
				r()
			end
		end
	end
	openPanel = function()
		panel.setOpen(true)
	end
	panel.onOpen = function()
		for _, r in refreshers do
			r()
		end
	end
	for _, attr in { "Rep", "HeistsDone", "IncomePerMinute", "Biz_HotDog", "Biz_Laundry", "Biz_Arcade" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshAll)
	end
	for _, m in CrewConfig.Members do
		player:GetAttributeChangedSignal("Crew_" .. m.id):Connect(refreshAll)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			refreshAll()
		end
	end)

	local crewButton = CityHUD.addTopButton("👥 CREW", Color3.fromRGB(255, 170, 60), 120, 5)
	-- a red dot when someone is free and could be working
	local dot: Frame = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.fromRGB(255, 70, 80),
		Visible = false,
		Parent = crewButton,
	}, { UI.corner(8), UI.stroke(Color3.new(1, 1, 1), 2) })
	local function refreshDot()
		local free = false
		for _, m in CrewConfig.Members do
			if state(m.id) == "free" then
				free = true
			end
		end
		dot.Visible = free
	end
	for _, m in CrewConfig.Members do
		player:GetAttributeChangedSignal("Crew_" .. m.id):Connect(refreshDot)
	end
	refreshDot()
	crewButton.Activated:Connect(function()
		Sound.play("Click")
		panel.toggle()
	end)

	-- The big centre card (welcome back / someone joined) ----------------------------------------
	local gui = UI.new("ScreenGui", {
		Name = "WelcomeCard",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 8,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local frame: Frame = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 420),
		BackgroundColor3 = CREAM,
		Parent = gui,
	}, { UI.corner(26), UI.stroke(Color3.fromRGB(150, 70, 20), 4) })
	UI.scaleObject(frame, UI.PANEL_SCALE)
	local band: Frame = UI.new("Frame", {
		Size = UDim2.new(1, 0, 0, 70),
		BackgroundColor3 = SUNNY,
		Parent = frame,
	}, { UI.corner(26) })
	UI.new("Frame", {
		Position = UDim2.new(0, 0, 1, -26),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = SUNNY,
		BorderSizePixel = 0,
		Parent = band,
	})
	local title = UI.bigText({
		Position = UDim2.fromOffset(20, 12),
		Size = UDim2.new(1, -40, 0, 48),
		Text = "",
		Parent = band,
	}, Color3.fromRGB(150, 70, 20), 3.5)
	local list: ScrollingFrame = UI.new("ScrollingFrame", {
		Position = UDim2.fromOffset(20, 82),
		Size = UDim2.new(1, -40, 1, -180),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local collect, collectLabel = Panel.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(330, 76),
		Parent = frame,
	}, GREEN, Color3.fromRGB(20, 90, 20), "")

	local onButton: (() -> ())? = nil
	local showing = "" -- what the card shows: "welcome" | "joined" | ""
	collect.Activated:Connect(function()
		local fn = onButton
		onButton = nil
		showing = ""
		gui.Enabled = false
		if fn then
			fn()
		end
	end)

	local order = 0
	local function line(text: string, right: string?, color: Color3?)
		order += 1
		local row: Frame = UI.new("Frame", {
			LayoutOrder = order,
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Parent = list,
		}, {
			UI.corner(12),
			UI.new("UIPadding", {
				PaddingLeft = UDim.new(0, 12),
				PaddingRight = UDim.new(0, 12),
				PaddingTop = UDim.new(0, 8),
				PaddingBottom = UDim.new(0, 8),
			}),
		})
		UI.new("TextLabel", {
			Size = UDim2.new(1, if right then -110 else 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = text,
			TextSize = 22,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color or INK,
			Font = Enum.Font.FredokaOne,
			Parent = row,
		})
		if right then
			UI.new("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.fromOffset(105, 26),
				BackgroundTransparency = 1,
				Text = right,
				TextSize = 24,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Color3.fromRGB(40, 160, 60),
				Font = Enum.Font.FredokaOne,
				Parent = row,
			})
		end
	end
	local function clearList()
		for _, c in list:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		order = 0
	end

	-- Cards wait while a heist or its result card is on screen, and come one at a time.
	local queue: { () -> () } = {}
	local function pump()
		if gui.Enabled or #queue == 0 then
			return
		end
		local show = table.remove(queue, 1)
		if show then
			show()
			gui.Enabled = true
			Sound.play("Open")
			UI.bump(frame, 0.08)
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.4)
			if not CityHUD.busy() then
				pump()
			end
		end
	end)

	local welcomeQueued = false
	local lastWelcome: any = nil
	local function showWelcome()
		welcomeQueued = false
		showing = "welcome"
		local w = lastWelcome
		if not w then
			return
		end
		clearList()
		local total = tonumber(w.cash) or 0
		local seconds = tonumber(w.seconds) or 0
		title.Text = if seconds > 0 then "WELCOME BACK!" else "YOUR CREW IS BACK!"
		if total > 0 then
			line(
				"💵 Your places earned this while you were away (" .. duration(seconds) .. ")",
				"+" .. Format.cash(total)
			)
		end
		if (tonumber(w.rep) or 0) > 0 then
			line("⭐ Rep for your reputation on the street", "+" .. tostring(w.rep), nil)
		end
		for _, job in (w.jobs or {}) :: { any } do
			local m = CrewRules.member(CrewConfig, job.Member)
			local cash = tonumber(job.Cash) or 0
			total += cash
			line((if m then m.icon .. " " else "") .. tostring(job.Text), "+" .. Format.cash(cash))
			if typeof(job.Trophy) == "string" and job.Trophy ~= "" then
				local kind = Loot.Kinds[job.Trophy]
				line(
					"🏆 New trophy: " .. (if kind then kind.name else job.Trophy) .. "!",
					nil,
					Color3.fromRGB(200, 120, 20)
				)
			end
		end
		local can = affordable(num("Cash") + total)
		if can then
			line("🛒 Now you can afford: " .. can, nil, Color3.fromRGB(60, 120, 200))
		end
		collectLabel.Text = "COLLECT " .. Format.cash(total)
		onButton = function()
			Remotes.get(Remotes.Names.Collect):FireServer()
		end
	end

	local function showJoined(id: string)
		local m = CrewRules.member(CrewConfig, id)
		if not m then
			return
		end
		clearList()
		showing = "joined"
		title.Text = string.upper(m.name) .. " JOINED YOUR CREW!"
		line(m.icon .. '  "' .. m.quote .. '"', nil, UI.rgb(m.color):Lerp(Color3.new(0, 0, 0), 0.35))
		line("🎒 On a heist: " .. m.heistText)
		line("🏪 Let them run one of your places: it earns 50 % more, even when you're away.")
		line("🧳 Or send them on a job. Jobs never fail, and the stories are silly.")
		line("👥 Open CREW at the top to give them something to do.", nil, Color3.fromRGB(60, 120, 200))
		collectLabel.Text = "YAY!"
		onButton = function()
			Sound.play("Click")
		end
		Haptics.pulse("medium")
	end

	-- Bills flying from the middle of the screen to the cash pill
	local bills = UI.new("ScreenGui", {
		Name = "CollectBills",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 9,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local function shower()
		local camera = workspace.CurrentCamera
		local target = CityHUD.cashTarget()
		if not camera or not target then
			return
		end
		local center = camera.ViewportSize / 2
		for i = 1, 8 do
			task.delay(i * 0.06, function()
				local label = UI.bigText({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(
						center.X + math.random(-120, 120),
						center.Y + math.random(-50, 50)
					),
					Size = UDim2.fromOffset(48, 48),
					Text = "💵",
					Parent = bills,
				})
				UI.tween(label, 0.6, { Position = UDim2.fromOffset(target.X, target.Y) })
				task.wait(0.6)
				label:Destroy()
				CityHUD.bumpCash()
			end)
		end
	end

	Remotes.get(Remotes.Names.CityEvent).OnClientEvent:Connect(function(e: any)
		if typeof(e) ~= "table" then
			return
		end
		if e.kind == "welcome" then
			lastWelcome = e
			if gui.Enabled and showing == "welcome" then
				showWelcome() -- refresh the open card
			elseif not welcomeQueued then
				welcomeQueued = true
				table.insert(queue, showWelcome)
			end
		elseif e.kind == "joined" and typeof(e.id) == "string" then
			local id = e.id
			table.insert(queue, function()
				showJoined(id)
			end)
		elseif e.kind == "collected" then
			Sound.play("Payout")
			Haptics.pulse("medium")
			shower()
		end
	end)
end

return CrewUI
