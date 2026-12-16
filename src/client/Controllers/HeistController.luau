--!strict
-- The heist on the client (DESIGN.md §2, §6 "Under kuppen" / "Efter kuppen"):
-- builds the bank, follows you with a top-down camera, shows the siren, van value and stack,
-- and the two thumb buttons: the big action button (GRAB / LOAD VAN / DRIVE!) and THROW.
-- Every press is just an intent to the server; the server decides what happens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local HeistConfig = require(Shared.Config.Heist)
local Bank = require(Shared.Config.Bank)
local Loot = require(Shared.Config.Loot)
local BankGeo = require(Shared.BankGeo)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)
local BankRender = require(script.Parent.BankRender)
local GuardView = require(script.Parent.GuardView)
local CityHUD = require(script.Parent.CityHUD)

local HeistController = {}

local player = Players.LocalPlayer

type ItemInfo = { kind: string, value: number, x: number, z: number, state: string }

type Current = {
	id: number,
	origin: Vector3,
	built: BankRender.Built,
	guards: GuardView.Handle,
	items: { [number]: ItemInfo },
	capacity: number,
	first: boolean,
	alarm: number,
	alarmMax: number,
	police: number?,
	van: number,
	started: number,
}

local current: Current? = nil

-- UI handles (built in start)
local hud: ScreenGui
local pips: { Frame } = {}
local alarmLabel: TextLabel
local policeBar: Frame
local policeLabel: TextLabel
local vanLabel: TextLabel
local stackLabel: TextLabel
local hint: TextLabel
local actionButton: TextButton
local actionLabel: TextLabel
local actionSub: TextLabel
local throwButton: TextButton
local flash: Frame
local bigText: TextLabel
local loading: Frame
local resultGui: ScreenGui
local resultFrame: Frame
local highlight: SelectionBox

type Action = { kind: "grab" | "load" | "drive" | "none" | "heavy", itemId: number? }
local action: Action = { kind = "none" }

local GLASS = Color3.fromRGB(20, 22, 32)

-- Helpers ---------------------------------------------------------------

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function localPos(c: Current): (number?, number?)
	local root = rootPart()
	if not root then
		return nil
	end
	local p = root.Position - c.origin
	return p.X, p.Z
end

local function stackSlots(): number
	local n = player:GetAttribute("StackSlots")
	return if typeof(n) == "number" then n else 0
end

local bigToken = 0

local function showBig(text: string, color: Color3, seconds: number?)
	bigText.Text = text
	bigText.TextColor3 = color
	bigText.TextTransparency = 0
	local stroke = bigText:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0
	end
	UI.bump(bigText, 0.3)
	bigToken += 1
	local token = bigToken
	task.delay(seconds or 1.4, function()
		if bigToken == token then
			UI.tween(bigText, 0.35, { TextTransparency = 1 })
			if stroke then
				UI.tween(stroke, 0.35, { Transparency = 1 })
			end
		end
	end)
end

local function flashScreen(color: Color3)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 0.55
	UI.tween(flash, 0.5, { BackgroundTransparency = 1 })
end

local function noiseRing(c: Current, x: number, z: number, radius: number)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(140, 220, 255)
	ring.Transparency = 0.6
	ring.Size = Vector3.new(0.1, 1, 1)
	ring.CFrame = CFrame.new(c.origin + Vector3.new(x, 0.4, z)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = c.built.model
	UI.tween(ring, 0.6, { Size = Vector3.new(0.1, radius * 2, radius * 2) })
	UI.tween(ring, 1.2, { Transparency = 1 })
	task.delay(1.3, function()
		ring:Destroy()
	end)
end

-- HUD -------------------------------------------------------------------

local function refreshHud()
	local c = current
	if not c then
		return
	end
	for i, pip in pips do
		local on = i <= c.alarm
		local allowed = i <= c.alarmMax
		pip.BackgroundColor3 = if on
			then (if i >= 5
				then Color3.fromRGB(255, 50, 50)
				elseif i >= 3 then Color3.fromRGB(255, 140, 40)
				else Color3.fromRGB(255, 220, 60))
			else Color3.fromRGB(60, 60, 70)
		pip.BackgroundTransparency = if allowed then 0 else 0.7
	end
	local bonus = HeistConfig.AlarmBonus[c.alarm] or 0
	alarmLabel.Text = if bonus > 0
		then string.format("ALARM %d  +%d%% LOOT", c.alarm, bonus * 100)
		else "ALARM " .. c.alarm
	vanLabel.Text = Format.cash(c.van)
	stackLabel.Text = string.format("%d/%d", stackSlots(), c.capacity)
	local police = c.police
	policeBar.Visible = police ~= nil
	policeLabel.Visible = police ~= nil
	if police then
		policeBar.Size = UDim2.new(math.clamp(police / HeistConfig.PoliceSeconds, 0, 1), 0, 0, 16)
		policeLabel.Text = string.format("POLICE IN %d!", math.ceil(police))
	end
	throwButton.Visible = stackSlots() > 0
end

local function setAction(a: Action, c: Current)
	action = a
	local item = if a.itemId then c.items[a.itemId] else nil
	local color, dark, text, sub = Color3.fromRGB(90, 90, 100), Color3.fromRGB(30, 30, 40), "GRAB", ""
	if a.kind == "grab" and item then
		local info = Loot.Kinds[item.kind]
		color, dark, text = Color3.fromRGB(80, 200, 255), Color3.fromRGB(20, 70, 120), "GRAB"
		sub = string.format("%s %s", info.name, Format.cash(item.value))
	elseif a.kind == "heavy" and item then
		color, dark, text = Color3.fromRGB(150, 150, 160), Color3.fromRGB(50, 50, 60), "TOO HEAVY"
		sub = "Load the van first"
	elseif a.kind == "load" then
		color, dark, text = Color3.fromRGB(90, 220, 90), Color3.fromRGB(20, 90, 20), "LOAD VAN"
		sub = "Then it's safe"
	elseif a.kind == "drive" then
		color, dark, text = Color3.fromRGB(255, 80, 60), Color3.fromRGB(120, 20, 10), "DRIVE!"
		sub = "End the heist"
	end
	actionButton.BackgroundColor3 = color
	local stroke = actionButton:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = dark
	end
	local textStroke = actionLabel:FindFirstChildOfClass("UIStroke")
	if textStroke then
		textStroke.Color = dark
	end
	actionLabel.Text = text
	actionSub.Text = sub
	actionButton.AutoButtonColor = a.kind ~= "none" and a.kind ~= "heavy"
	-- highlight the item you'd grab
	if (a.kind == "grab" or a.kind == "heavy") and a.itemId then
		local m = c.built.items[a.itemId]
		highlight.Adornee = m
	else
		highlight.Adornee = nil
	end
end

local function evaluateAction(c: Current)
	local x, z = localPos(c)
	if not x or not z then
		setAction({ kind = "none" }, c)
		return
	end
	local vb = Bank.VanBack
	local nearVan = (x - vb.x) ^ 2 + (z - vb.z) ^ 2 <= HeistConfig.VanRange ^ 2
	local slots = stackSlots()
	if nearVan then
		setAction({ kind = if slots > 0 then "load" else "drive" }, c)
		return
	end
	local best, bestD = nil, HeistConfig.GrabRange ^ 2
	for id, item in c.items do
		if item.state == "floor" then
			local d = (item.x - x) ^ 2 + (item.z - z) ^ 2
			if d <= bestD and BankGeo.lineOfSight(c.built.geo, x, z, item.x, item.z) then
				best, bestD = id, d
			end
		end
	end
	if best then
		local item = c.items[best]
		local need = Loot.Sizes[Loot.Kinds[item.kind].size].slots
		setAction({ kind = if slots + need <= c.capacity then "grab" else "heavy", itemId = best }, c)
	else
		setAction({ kind = "none" }, c)
	end
end

-- Heist lifecycle ---------------------------------------------------------

local function teardown()
	local c = current
	current = nil
	if c then
		c.guards.destroy()
		c.built.destroy()
	end
	highlight.Adornee = nil
	hud.Enabled = false
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function onBegin(data: any)
	if current then
		teardown()
	end
	loading.Visible = true
	loading.BackgroundTransparency = 0
	local origin = Vector3.new(data.origin[1], data.origin[2], data.origin[3])
	local built = BankRender.build(origin)
	local items: { [number]: ItemInfo } = {}
	for _, it in data.items do
		items[it.id] = { kind = it.kind, value = it.value, x = it.x, z = it.z, state = "floor" }
		built.setItem(it.id, it.kind, it.value, it.x, it.z)
	end
	local guards = GuardView.create(data.guards, origin, built.geo, built.model)
	current = {
		id = data.id,
		origin = origin,
		built = built,
		guards = guards,
		items = items,
		capacity = data.capacity,
		first = data.first,
		alarm = 0,
		alarmMax = if data.first then HeistConfig.FirstHeistAlarmMax else HeistConfig.AlarmMax,
		police = nil,
		van = 0,
		started = os.clock(),
	}
	resultGui.Enabled = false
	CityHUD.setBlocked(false)
	refreshHud()
	Remotes.get(Remotes.Names.HeistReady):FireServer(data.id)
end

local function onInHeistChanged()
	local inHeist = player:GetAttribute("InHeist") == true
	local c = current
	if inHeist and c then
		hud.Enabled = true
		UI.tween(loading, 0.5, { BackgroundTransparency = 1 })
		task.delay(0.5, function()
			loading.Visible = false
		end)
		hint.Text = if c.first then "Grab something shiny!" else "Grab loot  →  load the van  →  DRIVE!"
		hint.TextTransparency = 0
		task.delay(7, function()
			UI.tween(hint, 0.6, { TextTransparency = 1 })
		end)
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
		end
	end
end

local function onEvent(e: any)
	local c = current
	if not c or typeof(e) ~= "table" then
		return
	end
	local kind = e.kind
	if kind == "item" then
		local item = c.items[e.id]
		if item then
			item.state = e.state
			if e.state == "floor" then
				item.x, item.z = e.x, e.z
				c.built.setItem(e.id, item.kind, item.value, e.x, e.z)
			else
				c.built.removeItem(e.id)
				if e.state == "stack" then
					Sound.combo("Grab")
				end
			end
		end
	elseif kind == "thrown" then
		local item = c.items[e.id]
		if item then
			item.state, item.x, item.z = "floor", e.x, e.z
			local m = c.built.setItem(e.id, item.kind, item.value, e.x, e.z)
			Sound.play("Throw")
			-- fly in an arc from your back to where it lands
			if m then
				local from = c.origin + Vector3.new(e.fromX, 6, e.fromZ)
				local to = c.origin + Vector3.new(e.x, 0.3, e.z)
				local t0 = os.clock()
				local conn: RBXScriptConnection
				conn = RunService.RenderStepped:Connect(function()
					local t = math.clamp((os.clock() - t0) / 0.4, 0, 1)
					if not m.Parent then
						conn:Disconnect()
						return
					end
					local p = from:Lerp(to, t) + Vector3.new(0, math.sin(t * math.pi) * 5, 0)
					m:PivotTo(CFrame.new(p) * CFrame.Angles(t * 6, t * 3, 0))
					if t >= 1 then
						m:PivotTo(CFrame.new(to))
						conn:Disconnect()
					end
				end)
			end
			noiseRing(c, e.x, e.z, e.radius)
		end
	elseif kind == "loaded" then
		for _, id in e.ids do
			local item = c.items[id]
			if item then
				item.state = "van"
			end
		end
		c.van = e.van
		Sound.play("Load")
		local bonus = if e.bonus > 0 then string.format("  +%d%%!", e.bonus * 100) else ""
		showBig("SAFE! " .. Format.cash(c.van) .. bonus, Color3.fromRGB(130, 255, 130))
		UI.bump(vanLabel.Parent :: GuiObject, 0.25)
	elseif kind == "caught" then
		for _, s in e.spilled do
			local item = c.items[s.id]
			if item then
				item.state, item.x, item.z = "floor", s.x, s.z
				c.built.setItem(s.id, item.kind, item.value, s.x, s.z)
			end
		end
		Sound.play("Caught")
		flashScreen(Color3.fromRGB(255, 60, 60))
		showBig("CAUGHT! You dropped it all", Color3.fromRGB(255, 120, 100), 2)
	elseif kind == "spotted" then
		Sound.play("Spotted")
		flashScreen(Color3.fromRGB(255, 40, 40))
		showBig("!", Color3.fromRGB(255, 60, 60), 0.8)
	elseif kind == "alarm" then
		c.alarm = e.alarm
		Sound.play("AlarmUp")
		UI.bump(alarmLabel.Parent :: GuiObject, 0.2)
	elseif kind == "police" then
		c.police = e.seconds
		Sound.play("Police")
		showBig("POLICE ARE COMING!", Color3.fromRGB(120, 170, 255), 2)
	end
	refreshHud()
end

local function onTick(t: any)
	local c = current
	if not c or typeof(t) ~= "table" then
		return
	end
	c.guards.update(t.guards)
	c.alarm = t.alarm
	c.alarmMax = t.alarmMax
	c.police = t.police
	c.van = t.van
	refreshHud()
end

-- Result card ---------------------------------------------------------------

local function showResult(r: any)
	teardown()
	if typeof(r) ~= "table" then
		loading.Visible = false
		return
	end
	CityHUD.setBlocked(true)
	resultGui.Enabled = true
	local body = resultFrame:FindFirstChild("Lines") :: ScrollingFrame
	for _, child in body:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local title = resultFrame:FindFirstChild("Title") :: TextLabel
	local total = resultFrame:FindFirstChild("Total") :: TextLabel
	local rep = resultFrame:FindFirstChild("Rep") :: TextLabel
	title.Text = if r.police
		then "THE COPS GOT YOU!"
		elseif #r.lines == 0 then "EMPTY VAN..."
		else "CLEAN GETAWAY!"
	total.Text = "$0"
	rep.Text = string.format("+%d Rep", r.rep)
	Sound.play("Drive")

	local rows: { { any } } = {}
	for _, line in r.lines do
		local bonus = if line.bonus > 0 then string.format("  +%d%%", line.bonus * 100) else ""
		table.insert(rows, {
			string.format("%s  %s%s", line.name, Format.cash(line.value), bonus),
			Color3.fromRGB(70, 50, 30),
		})
	end
	if r.policeTook > 0 then
		table.insert(
			rows,
			{ "Police took half: -" .. Format.cash(r.policeTook), Color3.fromRGB(200, 40, 40) }
		)
	end
	if r.capped > 0 then
		table.insert(rows, { "Max per heist: -" .. Format.cash(r.capped), Color3.fromRGB(150, 100, 40) })
	end
	if r.minimumAdded > 0 then
		table.insert(
			rows,
			{ "First heist bonus: +" .. Format.cash(r.minimumAdded), Color3.fromRGB(40, 140, 60) }
		)
	end
	if r.reason == "left" then
		table.insert(rows, { "You left the heist: the van still paid", Color3.fromRGB(120, 100, 80) })
	end
	-- count the loot up one by one
	task.spawn(function()
		local shown = 0
		for i, row in rows do
			if not resultGui.Enabled then
				return
			end
			UI.label({
				LayoutOrder = i,
				Size = UDim2.new(1, -10, 0, 26),
				Text = row[1],
				TextColor3 = row[2],
				Font = Enum.Font.FredokaOne,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = body,
			})
			body.CanvasPosition = Vector2.new(0, math.huge)
			Sound.play("Load", { speed = 1 + i * 0.04 })
			shown = math.min(r.total, shown + math.ceil(r.total / math.max(1, #rows)))
			total.Text = Format.cash(shown)
			task.wait(math.max(0.08, 0.3 - i * 0.02))
		end
		total.Text = Format.cash(r.total)
		UI.bump(total, 0.3)
		Sound.play("Payout")
	end)
end

-- Build UI ----------------------------------------------------------------

local function buildHud()
	local playerGui = player:WaitForChild("PlayerGui")
	hud = UI.new("ScreenGui", {
		Name = "HeistHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 3,
		Enabled = false,
		Parent = playerGui,
	})
	-- red flash and police bar sit outside the scaled layer (full screen)
	flash = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = hud,
	})
	policeBar = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundColor3 = Color3.fromRGB(60, 110, 255),
		BorderSizePixel = 0,
		Visible = false,
		Parent = hud,
	}, {
		UI.new("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(255, 60, 60), Color3.fromRGB(60, 110, 255)),
		}),
	})

	local layer = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	-- Siren 0..5, top center
	local siren = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 20),
		Size = UDim2.fromOffset(300, 64),
		BackgroundColor3 = GLASS,
		BackgroundTransparency = 0.2,
		Parent = layer,
	}, { UI.corner(18), UI.stroke(Color3.fromRGB(255, 90, 70), 2.5) })
	UI.scaleObject(siren)
	UI.label({
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.fromOffset(32, 32),
		Text = "🚨",
		Font = Enum.Font.GothamBold,
		Parent = siren,
	})
	for i = 1, 5 do
		local pip = UI.new("Frame", {
			Position = UDim2.fromOffset(46 + (i - 1) * 48, 10),
			Size = UDim2.fromOffset(40, 24),
			BackgroundColor3 = Color3.fromRGB(60, 60, 70),
			Parent = siren,
		}, { UI.corner(8), UI.stroke(Color3.fromRGB(20, 20, 25), 2) })
		table.insert(pips, pip)
	end
	alarmLabel = UI.bigText({
		Position = UDim2.fromOffset(10, 38),
		Size = UDim2.new(1, -20, 0, 22),
		Text = "ALARM 0",
		Parent = siren,
	})
	policeLabel = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 90),
		Size = UDim2.fromOffset(420, 52),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 90, 90),
		Visible = false,
		Parent = layer,
	}, Color3.fromRGB(20, 10, 40), 3.5)
	UI.scaleObject(policeLabel)
	hint = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(520, 36),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 240, 200),
		Parent = layer,
	})
	UI.scaleObject(hint)

	-- Van value and stack, top-left (same spot as Cash/Rep in the city)
	local function pill(y: number, icon: string, color: Color3): TextLabel
		local f = UI.new("Frame", {
			Position = UDim2.fromOffset(14, y),
			Size = UDim2.fromOffset(170, 40),
			BackgroundColor3 = GLASS,
			BackgroundTransparency = 0.25,
			Parent = layer,
		}, { UI.corner(20), UI.stroke(color, 2.5) })
		UI.scaleObject(f)
		UI.label({
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.fromOffset(32, 32),
			Text = icon,
			Font = Enum.Font.GothamBold,
			Parent = f,
		})
		return UI.bigText({
			Position = UDim2.fromOffset(42, 6),
			Size = UDim2.new(1, -52, 0, 28),
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = color,
			Parent = f,
		})
	end
	vanLabel = pill(56, "🚐", Color3.fromRGB(120, 235, 120))
	stackLabel = pill(102, "🎒", Color3.fromRGB(120, 200, 255))

	-- Big action button: right edge, above the jump button
	local holder = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -140),
		Size = UDim2.fromOffset(330, 130),
		BackgroundTransparency = 1,
		Parent = layer,
	})
	UI.scaleObject(holder)
	actionButton, actionLabel = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(180, 124),
		Parent = holder,
	}, Color3.fromRGB(90, 90, 100), Color3.fromRGB(30, 30, 40), "GRAB")
	actionLabel.Size = UDim2.new(1, -12, 0, 66)
	actionSub = UI.label({
		Position = UDim2.new(0, 8, 1, -46),
		Size = UDim2.new(1, -16, 0, 36),
		Text = "",
		Font = Enum.Font.FredokaOne,
		TextWrapped = true,
		Parent = actionButton,
	})
	UI.textStroke(Color3.fromRGB(20, 20, 25), 1.5).Parent = actionSub
	actionButton.Activated:Connect(function()
		local a = action
		if a.kind == "grab" and a.itemId then
			Remotes.get(Remotes.Names.HeistGrab):FireServer(a.itemId)
		elseif a.kind == "load" then
			Remotes.get(Remotes.Names.HeistLoad):FireServer()
		elseif a.kind == "drive" then
			Remotes.get(Remotes.Names.HeistDrive):FireServer()
		else
			Sound.play("Denied")
			return
		end
		Sound.play("Click")
		UI.bump(actionButton)
	end)
	throwButton = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -192, 1, -10),
		Size = UDim2.fromOffset(130, 84),
		Visible = false,
		Parent = holder,
	}, Color3.fromRGB(255, 170, 40), Color3.fromRGB(120, 60, 10), "THROW")
	throwButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.HeistThrow):FireServer()
		UI.bump(throwButton)
	end)

	bigText = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(560, 60),
		Text = "",
		TextTransparency = 1,
		Parent = layer,
	}, Color3.fromRGB(20, 15, 20), 3.5)
	UI.scaleObject(bigText)

	highlight = Instance.new("SelectionBox")
	highlight.LineThickness = 0.12
	highlight.Color3 = Color3.fromRGB(255, 240, 120)
	highlight.SurfaceTransparency = 1
	highlight.Parent = hud

	-- Loading cover while the bank is built
	local cover = UI.new("ScreenGui", {
		Name = "HeistLoading",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 8,
		Parent = playerGui,
	})
	loading = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(15, 12, 20),
		Visible = false,
		Parent = cover,
	})
	local loadText = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 56),
		Text = "🚐 Off to the Pawn Shop...",
		TextColor3 = Color3.fromRGB(255, 200, 90),
		Parent = loading,
	})
	UI.scaleObject(loadText)
end

local function buildResult()
	resultGui = UI.new("ScreenGui", {
		Name = "HeistResult",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 6,
		Enabled = false,
		Parent = player:WaitForChild("PlayerGui"),
	})
	resultFrame = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 360),
		BackgroundColor3 = Color3.fromRGB(255, 248, 230),
		Parent = resultGui,
	}, { UI.corner(22), UI.stroke(Color3.fromRGB(120, 60, 20), 4) })
	UI.scaleObject(resultFrame, UI.PANEL_SCALE * 1.1)
	UI.bigText({
		Name = "Title",
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 44),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 190, 60),
		Parent = resultFrame,
	}, Color3.fromRGB(90, 40, 10), 3.5)
	UI.new("ScrollingFrame", {
		Name = "Lines",
		Position = UDim2.fromOffset(20, 60),
		Size = UDim2.new(1, -40, 0, 150),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = resultFrame,
	}, { UI.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }) })
	UI.bigText({
		Name = "Total",
		Position = UDim2.fromOffset(20, 214),
		Size = UDim2.new(0.6, -20, 0, 52),
		Text = "$0",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(110, 230, 110),
		Parent = resultFrame,
	}, Color3.fromRGB(20, 70, 20), 3)
	UI.bigText({
		Name = "Rep",
		Position = UDim2.new(0.6, 0, 0, 222),
		Size = UDim2.new(0.4, -20, 0, 36),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(255, 215, 80),
		Parent = resultFrame,
	}, Color3.fromRGB(90, 60, 10), 2.5)
	local again = Panel.button({
		Position = UDim2.new(0.5, 6, 1, -86),
		Size = UDim2.new(0.5, -22, 0, 72),
		Parent = resultFrame,
	}, Color3.fromRGB(90, 220, 90), Color3.fromRGB(20, 90, 20), "AGAIN!")
	local home = Panel.button({
		Position = UDim2.new(0, 16, 1, -86),
		Size = UDim2.new(0.5, -22, 0, 72),
		Parent = resultFrame,
	}, Color3.fromRGB(120, 170, 255), Color3.fromRGB(30, 60, 130), "HOME")
	again.Activated:Connect(function()
		Sound.play("Click")
		resultGui.Enabled = false
		CityHUD.setBlocked(false)
		Remotes.get(Remotes.Names.HeistStart):FireServer()
	end)
	home.Activated:Connect(function()
		Sound.play("Click")
		resultGui.Enabled = false
		CityHUD.setBlocked(false)
	end)
end

function HeistController.start()
	buildHud()
	buildResult()
	Remotes.get(Remotes.Names.HeistBegin).OnClientEvent:Connect(onBegin)
	Remotes.get(Remotes.Names.HeistTick).OnClientEvent:Connect(onTick)
	Remotes.get(Remotes.Names.HeistEvent).OnClientEvent:Connect(onEvent)
	Remotes.get(Remotes.Names.HeistResult).OnClientEvent:Connect(showResult)
	player:GetAttributeChangedSignal("InHeist"):Connect(onInHeistChanged)
	player:GetAttributeChangedSignal("StackSlots"):Connect(refreshHud)

	local camPos: Vector3? = nil
	RunService.RenderStepped:Connect(function(dt)
		local c = current
		if not c or player:GetAttribute("InHeist") ~= true then
			camPos = nil
			return
		end
		c.guards.render()
		evaluateAction(c)
		local root = rootPart()
		local camera = workspace.CurrentCamera
		if root and camera then
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			local focus = root.Position
			local want = focus + Vector3.new(0, HeistConfig.CameraHeight, -HeistConfig.CameraBack)
			local prev = camPos
			camPos = if prev and (prev - want).Magnitude < 40
				then prev:Lerp(want, math.min(1, dt * 8))
				else want
			camera.CFrame = CFrame.lookAt(camPos :: Vector3, focus + Vector3.new(0, 0, 4))
		end
	end)
end

return HeistController
