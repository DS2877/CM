--!strict
-- The heist on the client (DESIGN.md §2, §6 "Under kuppen" / "Efter kuppen"):
-- builds the bank, follows you with a top-down camera, shows the siren, van value and stack,
-- and the thumb buttons: the big action button (GRAB / PICK LOCK / HIDE / LOAD VAN / DRIVE!),
-- THROW and the gadget. Every press is just an intent to the server; the server decides.
-- M2: the pre-heist card, locks, the keycard, hiding, gadgets, the five nights and the feel in
-- DESIGN.md §6 (hops, van loading, hit-stop, the dumpster flight, police lights, CLOSE CALL).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local HeistConfig = require(Shared.Config.Heist)
local Bank = require(Shared.Config.Bank)
local Loot = require(Shared.Config.Loot)
local Gadgets = require(Shared.Config.Gadgets)
local Nights = require(Shared.Config.Nights)
local BankGeo = require(Shared.BankGeo)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)
local Haptics = require(script.Parent.Parent.Util.Haptics)
local HeistFX = require(script.Parent.Parent.Util.HeistFX)
local Look = require(script.Parent.Parent.Util.Look)
local VanModel = require(Shared.VanModel)
local CrewModel = require(Shared.CrewModel)
local CrewConfig = require(Shared.Config.Crew)
local CrewRules = require(Shared.CrewRules)
local BankRender = require(script.Parent.BankRender)
local GuardView = require(script.Parent.GuardView)
local HeistUI = require(script.Parent.HeistUI)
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
	vanShown: number, -- what the van label shows (counts up while loot flies in)
	started: number,
	night: Nights.Night,
	locks: { [string]: number }, -- still locked: door id -> hits needed
	keycard: string, -- "desk" | "carried" | "none"
	picking: string?, -- door being picked
	gadget: string?,
	gadgetUsed: boolean,
	camFocus: Vector3?, -- the camera follows this instead of you (dumpster flight)
	freezeUntil: number, -- hit-stop: the camera holds still until then
	flying: boolean, -- caught: you're flying into the dumpster (your character is hidden)
	introStart: number?, -- the van is rolling up (os.clock() it started)
	inVan: boolean, -- you're still inside the van (your character is hidden)
	coach: string?, -- first heist only: the tutorial step (DESIGN.md §5)
	coachAt: number, -- os.clock() the step started
	coachThrow: boolean, -- the THROW tip was shown
	frankTip: boolean, -- the "throw hot dogs at Frank" tip was shown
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
local gadgetButton: TextButton
local gadgetLabel: TextLabel
local flash: Frame
local edges: { [string]: Frame } = {}
local lockBar: HeistUI.LockBar
local card: HeistUI.Card
local bigText: TextLabel
local loading: Frame
local resultGui: ScreenGui
local resultFrame: Frame
local highlight: SelectionBox

type Action = {
	kind: "grab"
		| "load"
		| "drive"
		| "none"
		| "heavy"
		| "keycard"
		| "lock"
		| "tap"
		| "open"
		| "hide"
		| "leave",
	itemId: number?,
	door: string?,
}
local action: Action = { kind = "none" }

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

local function noiseRing(c: Current, x: number, z: number, radius: number, color: Color3?)
	HeistFX.ring(
		c.built.model,
		c.origin + Vector3.new(x, 0, z),
		radius,
		color or Color3.fromRGB(140, 220, 255)
	)
end

-- A big bouncing arrow over a spot in the bank (the first heist's coach)
local arrowPart: Part? = nil
local function pointAt(pos: Vector3?)
	if not pos then
		if arrowPart then
			arrowPart.Parent = nil
		end
		return
	end
	local a = arrowPart
	if not a then
		local p = Instance.new("Part")
		p.Name = "CoachArrow"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(5, 5)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Parent = p
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Text = "▼"
		l.TextScaled = true
		l.Font = Enum.Font.GothamBlack
		l.TextColor3 = Color3.fromRGB(255, 220, 50)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = Color3.fromRGB(120, 60, 0)
		stroke.Parent = l
		l.Parent = gui
		arrowPart = p
		a = p
	end
	if a then
		a.Position = pos + Vector3.new(0, 7 + math.sin(os.clock() * 6) * 0.8, 0)
		a.Parent = workspace
	end
end

local function setHint(text: string, seconds: number?)
	hint.Text = text
	hint.TextTransparency = 0
	local stroke = hint:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 0
	end
	local token = text
	task.delay(seconds or 4, function()
		if hint.Text == token then
			UI.tween(hint, 0.6, { TextTransparency = 1 })
			if stroke then
				UI.tween(stroke, 0.6, { Transparency = 1 })
			end
		end
	end)
end

-- The stack's top, for loot hopping onto it
local function stackTop(): Vector3?
	local root = rootPart()
	if not root then
		return nil
	end
	local height = 0
	local kinds = player:GetAttribute("Stack")
	if typeof(kinds) == "string" then
		for kind in string.gmatch(kinds, "[^,]+") do
			local info = Loot.Kinds[kind]
			if info then
				height += Loot.Sizes[info.size].slots * Loot.StackHeightPerSlot
			end
		end
	end
	return (root.CFrame * CFrame.new(0, 1 + height, 1.1)).Position
end

local function doorCenter(id: string): Vector3?
	for _, door in Bank.Doors do
		if door.id == id then
			return Vector3.new(door.x, 0, door.z)
		end
	end
	return nil
end

-- Hide or show your own character (hiding spots, the dumpster flight)
local charVisible = true
local function setCharacterVisible(visible: boolean)
	local character = player.Character
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if visible then 0 else 1
		elseif d:IsA("Decal") then
			d.Transparency = if visible then 0 else 1
		end
	end
end

-- The look: dusk for a heist, moonlight in the Blackout (plus a small glow around you)
local function applyNightLighting(c: Current)
	Look.apply(if c.night.id == "Blackout" then "Blackout" else "Heist")
	local root = rootPart()
	if c.night.id == "Blackout" and root and not root:FindFirstChild("ThiefGlow") then
		local glow = Instance.new("PointLight")
		glow.Name = "ThiefGlow"
		glow.Range = 16
		glow.Brightness = 1.4
		glow.Color = Color3.fromRGB(255, 230, 190)
		glow.Parent = root
	end
end

local function restoreLighting(_c: Current)
	Look.apply("City")
	local root = rootPart()
	local glow = root and root:FindFirstChild("ThiefGlow")
	if glow then
		glow:Destroy()
	end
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
	if c.vanShown > c.van then
		c.vanShown = c.van
	end
	vanLabel.Text = Format.cash(c.vanShown)
	stackLabel.Text = string.format("%d/%d", stackSlots(), c.capacity)
	local police = c.police
	policeBar.Visible = police ~= nil
	policeLabel.Visible = police ~= nil
	if police then
		policeBar.Size = UDim2.new(math.clamp(police / HeistConfig.PoliceSeconds, 0, 1), 0, 0, 16)
		policeLabel.Text = string.format("POLICE IN %d!", math.ceil(police))
	end
	throwButton.Visible = stackSlots() > 0 and player:GetAttribute("Hidden") ~= true
	local g = if c.gadget then Gadgets.get(c.gadget) else nil
	gadgetButton.Visible = g ~= nil
	if g then
		gadgetLabel.Text = if c.gadgetUsed then "✓" else g.icon
		gadgetButton.BackgroundColor3 = if c.gadgetUsed
			then Color3.fromRGB(90, 90, 100)
			else Color3.fromRGB(170, 120, 255)
	end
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
		sub = "Load the van"
	elseif a.kind == "load" then
		color, dark, text = Color3.fromRGB(90, 220, 90), Color3.fromRGB(20, 90, 20), "LOAD VAN"
		sub = "Safe in the van"
	elseif a.kind == "drive" then
		color, dark, text = Color3.fromRGB(255, 80, 60), Color3.fromRGB(120, 20, 10), "DRIVE!"
		sub = "End heist"
	elseif a.kind == "keycard" then
		color, dark, text = Color3.fromRGB(80, 220, 255), Color3.fromRGB(20, 80, 120), "GRAB"
		sub = "Keycard"
	elseif a.kind == "lock" then
		color, dark, text = Color3.fromRGB(255, 200, 60), Color3.fromRGB(120, 80, 10), "PICK LOCK"
		sub = string.format("%d taps", c.locks[a.door or ""] or 0)
	elseif a.kind == "tap" then
		color, dark, text = Color3.fromRGB(90, 230, 100), Color3.fromRGB(20, 90, 20), "TAP!"
		sub = "On green"
	elseif a.kind == "open" then
		color, dark, text = Color3.fromRGB(80, 220, 255), Color3.fromRGB(20, 80, 120), "OPEN"
		sub = "Keycard"
	elseif a.kind == "hide" then
		color, dark, text = Color3.fromRGB(120, 200, 120), Color3.fromRGB(30, 80, 30), "HIDE"
		sub = ""
	elseif a.kind == "leave" then
		color, dark, text = Color3.fromRGB(120, 200, 120), Color3.fromRGB(30, 80, 30), "COME OUT"
		sub = "Hiding..."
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
	actionButton.Visible = a.kind ~= "none"
	-- highlight the item you'd grab
	if (a.kind == "grab" or a.kind == "heavy") and a.itemId then
		local m = c.built.items[a.itemId]
		highlight.Adornee = m
	else
		highlight.Adornee = nil
	end
end

-- What the big button does here, most important first: come out of hiding, tap the lock you're
-- picking, the van, a locked door, the keycard, loot, a hiding spot.
-- The first heist's coach (DESIGN.md §5): one short line at a time and an arrow.
-- grab -> cone -> load -> more (the Golden Toilet) -> drive. THROW is taught when Gary spots you.
local function isDream(kind: string): boolean
	local def = Loot.Kinds[kind]
	return def ~= nil and def.size == "Dream"
end

local function coachStep(c: Current)
	local step = c.coach
	if not step or c.introStart or c.flying then
		pointAt(nil)
		return
	end
	local now = os.clock()
	local slots = stackSlots()
	local vanBack = c.origin + Vector3.new(Bank.VanBack.x, 0, Bank.VanBack.z)
	local function next(name: string, text: string)
		c.coach = name
		c.coachAt = now
		setHint(text, 8)
	end
	if step == "grab" then
		local root = rootPart()
		local best, bestD = nil, math.huge
		for _, it in c.items do
			if it.state == "floor" and not isDream(it.kind) and root then
				local pos = c.origin + Vector3.new(it.x, 0, it.z)
				local d = (pos - root.Position).Magnitude
				if d < bestD then
					best, bestD = pos, d
				end
			end
		end
		pointAt(best)
		if slots > 0 then
			next("cone", "See Gary's cone on the floor? Stay out of it!")
		end
	elseif step == "cone" then
		pointAt(nil)
		if slots >= 3 or now - c.coachAt > 18 then
			next("load", "Load the van! Only the van is safe.")
		end
	elseif step == "load" then
		pointAt(if slots > 0 then vanBack else nil)
		if c.van > 0 then
			next("more", "One more? A Golden Toilet glows in the storage!")
		end
	elseif step == "more" then
		local target = nil
		local done = true
		for _, it in c.items do
			if isDream(it.kind) then
				if it.state == "floor" then
					target = c.origin + Vector3.new(it.x, 0, it.z)
					done = false
				elseif it.state ~= "van" then
					target = vanBack -- it's on your back: bring it to the van
					done = false
				end
			end
		end
		pointAt(target)
		if done or now - c.coachAt > 75 then
			next("drive", "Happy with the loot? DRIVE home!")
		end
	elseif step == "drive" then
		pointAt(if slots == 0 then vanBack else nil)
	end
end

local function evaluateAction(c: Current)
	local x, z = localPos(c)
	if not x or not z then
		setAction({ kind = "none" }, c)
		return
	end
	if player:GetAttribute("Hidden") == true then
		setAction({ kind = "leave" }, c)
		return
	end
	local geo = c.built.geo
	local picking = c.picking
	if picking and c.locks[picking] then
		setAction({ kind = "tap", door = picking }, c)
		return
	end
	-- a locked door in reach
	local bestDoor, bestDoorD = nil, HeistConfig.LockRange ^ 2
	for id in c.locks do
		local p = doorCenter(id)
		if p then
			local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
			if d <= bestDoorD then
				bestDoor, bestDoorD = id, d
			end
		end
	end
	-- the van, unless you're standing closer to a locked door (the front door is near the van)
	local vb = Bank.VanBack
	local vanD = (x - vb.x) ^ 2 + (z - vb.z) ^ 2
	local slots = stackSlots()
	if vanD <= HeistConfig.VanRange ^ 2 and (not bestDoor or vanD < bestDoorD) then
		setAction({ kind = if slots > 0 then "load" else "drive" }, c)
		return
	end
	if bestDoor then
		local open = bestDoor == Bank.VaultDoor and c.keycard == "carried"
		setAction({ kind = if open then "open" else "lock", door = bestDoor }, c)
		return
	end
	-- the keycard on Steve's desk
	local keycard = Bank.Keycard
	if
		c.keycard == "desk"
		and (keycard.x - x) ^ 2 + (keycard.z - z) ^ 2 <= HeistConfig.KeycardRange ^ 2
		and BankGeo.lineOfSight(geo, x, z, keycard.x, keycard.z)
	then
		setAction({ kind = "keycard" }, c)
		return
	end
	local best, bestD = nil, HeistConfig.GrabRange ^ 2
	for id, item in c.items do
		if item.state == "floor" then
			local d = (item.x - x) ^ 2 + (item.z - z) ^ 2
			if d <= bestD and BankGeo.lineOfSight(geo, x, z, item.x, item.z) then
				best, bestD = id, d
			end
		end
	end
	if best then
		local item = c.items[best]
		local need = Loot.Sizes[Loot.Kinds[item.kind].size].slots
		setAction({ kind = if slots + need <= c.capacity then "grab" else "heavy", itemId = best }, c)
		return
	end
	for _, h in Bank.HideSpots do
		if (h.x - x) ^ 2 + (h.z - z) ^ 2 <= HeistConfig.HideRange ^ 2 then
			setAction({ kind = "hide" }, c)
			return
		end
	end
	setAction({ kind = "none" }, c)
end

-- Heist lifecycle ---------------------------------------------------------

local function teardown()
	local c = current
	current = nil
	pointAt(nil)
	if c then
		restoreLighting(c)
		c.guards.destroy()
		c.built.destroy()
	end
	lockBar.hide()
	card.close()
	charVisible = true
	setCharacterVisible(true)
	highlight.Adornee = nil
	hud.Enabled = false
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
	end
end

local function onBegin(data: any)
	if current then
		teardown()
	end
	loading.Visible = true
	loading.BackgroundTransparency = 0
	local origin = Vector3.new(data.origin[1], data.origin[2], data.origin[3])
	local night = Nights.get(data.night.id) or (Nights.get(Nights.Default) :: Nights.Night)
	local built = BankRender.build(origin, {
		locks = data.locks or {},
		keycard = data.keycard == true,
		pizza = data.pizza == true,
		waxRoom = night.waxRoom,
		dark = night.id == "Blackout",
	})
	local items: { [number]: ItemInfo } = {}
	for _, it in data.items do
		items[it.id] = { kind = it.kind, value = it.value, x = it.x, z = it.z, state = "floor" }
		built.setItem(it.id, it.kind, it.value, it.x, it.z)
	end
	local guards = GuardView.create(data.guards, data.cams or {}, origin, function()
		return built.geo
	end, built.model, { viewMul = night.viewMul or 1, dark = night.id == "Blackout" })
	local c: Current = {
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
		vanShown = 0,
		started = os.clock(),
		night = night,
		locks = table.clone(data.locks or {}),
		keycard = if data.keycard then "desk" else "none",
		picking = nil,
		gadget = nil,
		gadgetUsed = false,
		camFocus = nil,
		freezeUntil = 0,
		flying = false,
		introStart = nil,
		inVan = false,
		coach = nil,
		coachAt = 0,
		coachThrow = false,
		frankTip = false,
	}
	current = c
	resultGui.Enabled = false
	CityHUD.setBlocked(false)
	refreshHud()
	if data.card then
		-- Pre-heist card over the loading screen: tonight's night, pick a gadget, GO!
		card.open({
			night = data.night,
			gadgets = data.gadgets,
			gadget = data.gadget,
			helpers = data.helpers or {},
			helper = data.helper or "",
			stars = data.stars or 0,
		}, function(gadget, helper)
			if current == c then
				Remotes.get(Remotes.Names.HeistReady):FireServer(data.id, gadget, helper)
			end
		end)
	else
		Remotes.get(Remotes.Names.HeistReady):FireServer(data.id)
	end
end

-- The arrival: the van rolls down the street, stops with a bounce, the back doors swing open and
-- you hop out. The server keeps you still and unseen meanwhile (Config/Heist IntroSeconds).
local INTRO_DRIVE = 0.55 -- share of the intro the van is driving
local function playIntro(c: Current)
	local van = c.built.van
	local home = van:GetPivot()
	local road = home - Vector3.new(80, 0, 0)
	VanModel.setDoors(van, false)
	-- the van drives past the spot where you wait to get out: it mustn't shove you while it moves
	local solid: { BasePart } = {}
	for _, p in van:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			p.CanCollide = false
			table.insert(solid, p)
		end
	end
	van:PivotTo(road)
	c.introStart = os.clock()
	c.inVan = true
	Sound.play("Drive")
	hud.Enabled = false
	UI.tween(loading, 0.4, { BackgroundTransparency = 1 })
	task.delay(0.4, function()
		loading.Visible = false
	end)
	local total = HeistConfig.IntroSeconds
	local drive = total * INTRO_DRIVE
	task.spawn(function()
		local t0 = os.clock()
		local stopped = false
		while current == c do
			local t = os.clock() - t0
			if t < drive then
				local k = t / drive
				van:PivotTo(road:Lerp(home, 1 - (1 - k) ^ 3))
			elseif not stopped then
				stopped = true
				van:PivotTo(home)
				VanModel.setDoors(van, true)
				for _, p in solid do
					p.CanCollide = true
				end
				HeistFX.vanSink(van, 0.3)
				task.delay(0.25, function()
					if current == c then
						c.inVan = false
						Sound.play("Open")
					end
				end)
			end
			if t >= total then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if current ~= c then
			return
		end
		c.introStart = nil
		c.inVan = false
		hud.Enabled = true
		if c.first then
			c.coach = "grab"
			c.coachAt = os.clock()
			setHint("Grab something shiny!", 9)
		else
			showBig(c.night.name, Color3.fromRGB(255, 210, 70), 1.6)
			setHint(c.night.text, 5)
		end
		refreshHud()
	end)
end

-- The intro camera: from across the street watching the van arrive, then it glides to the
-- usual heist view. Returns the camera CFrame, or nil when the intro is over.
local function introCamera(c: Current, gameplay: CFrame): CFrame?
	local start = c.introStart
	if not start then
		return nil
	end
	local t = os.clock() - start
	local total = HeistConfig.IntroSeconds
	local vanPos = c.built.van:GetPivot().Position
	local home = c.origin + Vector3.new(Bank.Van.x, 0, Bank.Van.z)
	local street =
		CFrame.lookAt(home + Vector3.new(-10, 7, -24), vanPos:Lerp(home, 0.5) + Vector3.new(0, 2.5, 6))
	local blendFrom = total * INTRO_DRIVE + 0.35
	if t < blendFrom then
		return street
	end
	local k = math.clamp((t - blendFrom) / (total - blendFrom), 0, 1)
	k = k * k * (3 - 2 * k)
	return street:Lerp(gameplay, k)
end

local function onInHeistChanged()
	local inHeist = player:GetAttribute("InHeist") == true
	local c = current
	if inHeist and c then
		card.close()
		local g = player:GetAttribute("HeistGadget")
		c.gadget = if typeof(g) == "string" and g ~= "" then g else nil
		applyNightLighting(c)
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.FieldOfView = HeistConfig.CameraFov
		end
		playIntro(c)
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
				local m = c.built.items[e.id]
				if e.state == "eaten" and m then
					-- Frank gobbles the thrown hot dog: a little pop, then it's gone
					c.built.items[e.id] = nil
					local pivot = m:GetPivot()
					HeistFX.animate(0.35, function(t)
						if m.Parent then
							m:ScaleTo(math.max(0.05, 1 - t))
							m:PivotTo(pivot + Vector3.new(0, t * 2, 0))
						end
					end)
					task.delay(0.4, function()
						m:Destroy()
					end)
					Sound.play("Grab")
				elseif e.state == "stack" and m then
					-- hop onto the stack instead of vanishing
					c.built.items[e.id] = nil
					local tagGui = m:FindFirstChild("Tag", true)
					if tagGui then
						tagGui:Destroy()
					end
					HeistFX.hopToStack(m, stackTop)
				else
					c.built.removeItem(e.id)
				end
				if e.state == "stack" then
					Sound.combo("Grab")
					Haptics.pulse("light")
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
		local kinds = {}
		local before = c.vanShown
		for _, id in e.ids do
			local item = c.items[id]
			if item then
				item.state = "van"
				table.insert(kinds, item.kind)
			end
		end
		c.van = e.van
		local root = rootPart()
		local from = if root then root.Position else c.origin + Vector3.new(Bank.VanBack.x, 0, Bank.VanBack.z)
		local vanBack = c.origin + Vector3.new(Bank.VanBack.x + 3, 3, Bank.VanBack.z)
		local count = #kinds
		-- loot flies in one by one, the value ticks up with each, the pitch climbs
		HeistFX.loadVan(c.built.model, kinds, from, vanBack, c.built.van, function(i)
			if current ~= c then
				return
			end
			Sound.play("Load", { speed = 1 + i * 0.06 })
			c.vanShown = math.floor(before + (e.van - before) * i / math.max(1, count) + 0.5)
			vanLabel.Text = Format.cash(c.vanShown)
			UI.bump(vanLabel.Parent :: GuiObject, 0.12)
			if i == count then
				c.vanShown = e.van
				local bonus = if e.bonus > 0 then string.format("  +%d%%!", e.bonus * 100) else ""
				showBig("SAFE! " .. Format.cash(c.van) .. bonus, Color3.fromRGB(130, 255, 130))
			end
		end)
		Haptics.pulse("medium")
	elseif kind == "caught" then
		for _, s in e.spilled do
			local item = c.items[s.id]
			if item then
				item.state, item.x, item.z = "floor", s.x, s.z
				c.built.setItem(s.id, item.kind, item.value, s.x, s.z)
			end
		end
		c.picking = nil
		lockBar.hide()
		Sound.play("Caught")
		Haptics.pulse("heavy")
		flashScreen(Color3.fromRGB(255, 60, 60))
		showBig(
			if e.fromHide then "FOUND YOU! Out you go" else "CAUGHT! You dropped it all",
			Color3.fromRGB(255, 120, 100),
			2.2
		)
		-- slow-motion flight out of the door into the dumpster
		local from = c.origin + Vector3.new(e.fromX or Bank.Start.x, 3, e.fromZ or Bank.Start.z)
		local to = c.origin + Vector3.new(Bank.Dumpster.x, 2, Bank.Dumpster.z)
		local lid = c.built.dumpster:FindFirstChild("Lid") :: BasePart?
		c.flying = true
		task.spawn(function()
			HeistFX.caughtFlight(c.built.model, from, to, lid, function(pos)
				if current == c then
					c.camFocus = pos
				end
			end)
			c.flying = false
		end)
	elseif kind == "spotted" then
		Sound.play("Spotted")
		Haptics.pulse("heavy")
		if c.coach and not c.coachThrow and stackSlots() > 0 then
			c.coachThrow = true
			task.delay(0.4, function()
				if current == c then
					setHint("THROW something! Gary always saves the loot first.", 6)
					UI.bump(throwButton, 0.2)
				end
			end)
		end
		-- hit-stop: the camera freezes for a beat, the edge flashes where he's coming from
		c.freezeUntil = os.clock() + 0.15
		showBig("!", Color3.fromRGB(255, 60, 60), 0.8)
		local camera = workspace.CurrentCamera
		local root = rootPart()
		if camera and root and e.x and e.z then
			local gp = camera:WorldToViewportPoint(c.origin + Vector3.new(e.x, 3, e.z))
			local me = camera:WorldToViewportPoint(root.Position)
			local dir = Vector2.new(gp.X - me.X, gp.Y - me.Y)
			HeistFX.edgeFlash(
				edges,
				if dir.Magnitude > 1 then dir.Unit else Vector2.zero,
				Color3.fromRGB(255, 40, 40)
			)
		else
			flashScreen(Color3.fromRGB(255, 40, 40))
		end
	elseif kind == "alarm" then
		c.alarm = e.alarm
		Sound.play("AlarmUp")
		UI.bump(alarmLabel.Parent :: GuiObject, 0.2)
	elseif kind == "police" then
		c.police = e.seconds
		Sound.play("Police")
		Haptics.pulse("heavy")
		c.built.setPolice(true)
		showBig("POLICE ARE COMING!", Color3.fromRGB(120, 170, 255), 2)
	elseif kind == "wake" then
		if e.guard == "Ron" then
			setHint("Big Ron got up! He's patrolling now.", 4)
		end
	elseif kind == "camera" then
		Sound.play("Spotted")
		Haptics.pulse("medium")
		flashScreen(Color3.fromRGB(255, 80, 80))
		showBig("📷 CAMERA SAW YOU!", Color3.fromRGB(255, 120, 120), 1.6)
	elseif kind == "door" then
		c.locks[e.door] = nil
		c.picking = nil
		lockBar.hide()
		c.built.openDoor(e.door)
		Sound.play("Payout", { speed = 1.4 })
		Haptics.pulse("medium")
		if e.door == Bank.VaultDoor then
			showBig("VAULT OPEN!", Color3.fromRGB(255, 220, 90), 1.6)
		else
			showBig("OPEN!", Color3.fromRGB(150, 255, 150), 1.2)
		end
	elseif kind == "lock" then
		c.picking = e.door
		lockBar.show({
			door = e.door,
			start = e.start,
			center = e.center,
			width = e.width,
			hits = e.hits,
			need = e.need,
		})
		if e.hit then
			Sound.combo("Grab")
			Haptics.pulse("light")
		end
	elseif kind == "lockMiss" then
		lockBar.shake()
		Sound.play("Denied")
		Haptics.pulse("medium")
		noiseRing(c, e.x, e.z, e.radius, Color3.fromRGB(255, 160, 80))
		setHint("Clank! Guards nearby heard that.", 2.5)
	elseif kind == "lockCancel" then
		c.picking = nil
		lockBar.hide()
	elseif kind == "keycard" then
		c.keycard = "carried"
		c.built.setKeycard(false)
		Sound.combo("Grab")
		showBig("🔑 KEYCARD!", Color3.fromRGB(120, 230, 255), 1.4)
		setHint("The keycard opens the vault door at once.", 4)
	elseif kind == "hide" then
		c.picking = nil
		lockBar.hide()
		Sound.play("Open")
	elseif kind == "gadget" then
		c.gadgetUsed = true
		local def = Gadgets.get(e.gadget)
		if e.gadget == "SmokeBomb" then
			HeistFX.smoke(c.built.model, c.origin + Vector3.new(e.x, 0, e.z), e.radius or 12, e.seconds)
			Sound.play("Throw", { speed = 0.6 })
			showBig("💨 POOF!", Color3.fromRGB(220, 220, 230), 1.2)
		elseif def then
			showBig(def.icon .. " " .. string.upper(def.name) .. "!", Color3.fromRGB(210, 170, 255), 1.4)
			Sound.play("Open")
		end
	elseif kind == "gadgetOver" then
		if e.gadget == "Mustache" then
			setHint("Your mustache fell off!", 2.5)
		end
	elseif kind == "helper" then
		-- your crew member waits by the van's back doors (and helps: more slots / x-ray)
		local m = CrewRules.member(CrewConfig, e.id)
		if m then
			c.capacity = e.capacity or c.capacity
			local pos = c.origin + Vector3.new(Bank.VanBack.x + 1, 0, Bank.SidewalkZ / 2)
			CrewModel.build(c.built.model, CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)), m, true)
			if e.xray then
				c.guards.setXray(true)
			end
			setHint(m.icon .. " " .. m.name .. ": " .. m.heistText, 3.5)
		end
	elseif kind == "frank" then
		-- Frank shouts (DESIGN.md §5): he's coming for his Golden Hot Dog, or eating
		c.guards.say("Frank", e.text, 2.2)
		if e.hunt then
			Sound.play("Spotted")
			Haptics.pulse("heavy")
			c.freezeUntil = os.clock() + 0.15
			flashScreen(Color3.fromRGB(255, 200, 40))
			if not c.frankTip then
				c.frankTip = true
				setHint("Frank always knows where you are! THROW hot dogs to stop him.", 6)
				UI.bump(throwButton, 0.2)
			end
		end
	elseif kind == "pizzaOver" then
		c.built.setPizza(false)
		setHint("Pizza's over! Gary is back on patrol.", 3.5)
	end
	refreshHud()
end

local function onTick(t: any)
	local c = current
	if not c or typeof(t) ~= "table" then
		return
	end
	c.guards.update(t.guards, t.cams)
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
		elseif (r.closeCall or 0) > 0 then "CLOSE CALL!"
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
	if (r.closeCall or 0) > 0 then
		table.insert(rows, { "CLOSE CALL! +" .. Format.cash(r.closeCall), Color3.fromRGB(200, 60, 160) })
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
	for _, kind in (r.trophies or {}) :: { string } do
		local def = Loot.Kinds[kind]
		table.insert(
			rows,
			{ "🏆 NEW TROPHY: " .. (if def then def.name else kind) .. "!", Color3.fromRGB(210, 130, 0) }
		)
	end
	if r.bossWon then
		table.insert(rows, { "🌭 THE GOLDEN HOT DOG IS YOURS!", Color3.fromRGB(220, 120, 0) })
	end
	if r.reason == "left" then
		table.insert(rows, { "You left the heist: the van still paid", Color3.fromRGB(120, 100, 80) })
	end
	-- count the loot up one by one (after a slow-motion CLOSE CALL! if you made it just in time)
	local closeCall = (r.closeCall or 0) > 0
	if closeCall then
		resultFrame.Visible = false
		local big = UI.bigText({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(700, 110),
			Text = "CLOSE CALL!",
			TextColor3 = Color3.fromRGB(255, 120, 200),
			Parent = resultGui,
		}, Color3.fromRGB(70, 10, 50), 4)
		UI.scaleObject(big)
		local grow = UI.new("UIScale", { Scale = 0.4, Parent = big })
		UI.tween(grow, 1.4, { Scale = 1.15 }, Enum.EasingStyle.Sine)
		Haptics.pulse("heavy")
		task.delay(1.6, function()
			big:Destroy()
			resultFrame.Visible = true
			UI.bump(resultFrame, 0.1)
		end)
	else
		resultFrame.Visible = true
	end
	task.spawn(function()
		if closeCall then
			task.wait(1.6)
		end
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
	-- Screen edges that flash towards a guard who just spotted you (and pulse with the police)
	local edgeSpecs: { [string]: { any } } = {
		Left = { UDim2.fromScale(0, 0), UDim2.new(0.12, 0, 1, 0), 0 },
		Right = { UDim2.fromScale(0.88, 0), UDim2.new(0.12, 0, 1, 0), 180 },
		Top = { UDim2.fromScale(0, 0), UDim2.new(1, 0, 0.16, 0), 90 },
		Bottom = { UDim2.fromScale(0, 0.84), UDim2.new(1, 0, 0.16, 0), 270 },
	}
	for name, spec in edgeSpecs do
		edges[name] = UI.new("Frame", {
			Name = "Edge" .. name,
			Position = spec[1],
			Size = spec[2],
			BackgroundColor3 = Color3.fromRGB(255, 40, 40),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = hud,
		}, {
			UI.new("UIGradient", {
				Rotation = spec[3],
				Transparency = NumberSequence.new(0, 1),
			}),
		})
	end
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
	-- Siren 0..5, top centre: a slim glass bar
	-- (it sits in the top bar row next to the van value and the stack, built below)
	local siren = UI.new("Frame", {
		Size = UDim2.fromOffset(200, 40),
		BackgroundColor3 = UI.Glass,
		BackgroundTransparency = UI.GlassTransparency,
		LayoutOrder = 3,
	}, { UI.corner(20), UI.stroke(Color3.new(1, 1, 1), 1.5, 0.82) })
	UI.label({
		Position = UDim2.fromOffset(10, 9),
		Size = UDim2.fromOffset(22, 22),
		Text = "🚨",
		Font = Enum.Font.GothamBold,
		Parent = siren,
	})
	for i = 1, 5 do
		local pip = UI.new("Frame", {
			Position = UDim2.fromOffset(40 + (i - 1) * 31, 7),
			Size = UDim2.fromOffset(26, 11),
			BackgroundColor3 = Color3.fromRGB(60, 60, 70),
			Parent = siren,
		}, { UI.corner(6) })
		table.insert(pips, pip)
	end
	alarmLabel = UI.label({
		Position = UDim2.fromOffset(40, 21),
		Size = UDim2.new(1, -50, 0, 13),
		Text = "ALARM 0",
		TextColor3 = Color3.fromRGB(230, 230, 240),
		Parent = siren,
	})
	policeLabel = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(320, 40),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 90, 90),
		Visible = false,
		Parent = layer,
	}, Color3.fromRGB(20, 10, 40), 3)
	UI.scaleObject(policeLabel)
	-- hints sit low in the middle, out of the way of the action
	hint = UI.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(440, 28),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 244, 220),
		Parent = layer,
	})
	UI.textStroke(Color3.fromRGB(15, 12, 20), 2).Parent = hint
	UI.scaleObject(hint)

	-- Van value and stack in the top bar (same row as Cash/Rep in the city)
	local top = UI.topRow(layer)
	local _vanPill, van = UI.pill(top, "🚐", Color3.fromRGB(130, 240, 130), 140, 1)
	local _stackPill, stack = UI.pill(top, "🎒", Color3.fromRGB(130, 205, 255), 110, 2)
	vanLabel, stackLabel = van, stack
	siren.Parent = top

	-- Thumb buttons, bottom right: the big round action button, THROW to its left, the gadget
	-- above it.
	local holder = UI.new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.fromOffset(250, 230),
		BackgroundTransparency = 1,
		Parent = layer,
	})
	UI.scaleObject(holder)
	local function round(b: GuiObject)
		local corner = b:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
	end
	actionButton, actionLabel = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(132, 132),
		Visible = false,
		Parent = holder,
	}, Color3.fromRGB(90, 90, 100), Color3.fromRGB(30, 30, 40), "GRAB")
	round(actionButton)
	actionLabel.Position = UDim2.fromOffset(12, 34)
	actionLabel.Size = UDim2.new(1, -24, 0, 40)
	actionSub = UI.label({
		Position = UDim2.new(0, 20, 0, 78),
		Size = UDim2.new(1, -40, 0, 22),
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
		elseif a.kind == "keycard" then
			Remotes.get(Remotes.Names.HeistGrab):FireServer("keycard")
		elseif a.kind == "load" then
			Remotes.get(Remotes.Names.HeistLoad):FireServer()
		elseif a.kind == "drive" then
			Remotes.get(Remotes.Names.HeistDrive):FireServer()
		elseif (a.kind == "lock" or a.kind == "tap" or a.kind == "open") and a.door then
			Remotes.get(Remotes.Names.HeistLock):FireServer(a.door)
		elseif a.kind == "hide" or a.kind == "leave" then
			Remotes.get(Remotes.Names.HeistHide):FireServer()
		else
			Sound.play("Denied")
			return
		end
		if a.kind ~= "tap" then
			Sound.play("Click")
		end
		UI.bump(actionButton)
	end)
	throwButton = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -146, 1, -2),
		Size = UDim2.fromOffset(92, 92),
		Visible = false,
		Parent = holder,
	}, Color3.fromRGB(255, 170, 40), Color3.fromRGB(120, 60, 10), "THROW")
	round(throwButton)
	local throwLabel = throwButton:FindFirstChildWhichIsA("TextLabel")
	if throwLabel then
		throwLabel.Position = UDim2.fromOffset(12, 30)
		throwLabel.Size = UDim2.new(1, -24, 0, 32)
	end
	throwButton.Activated:Connect(function()
		Remotes.get(Remotes.Names.HeistThrow):FireServer()
		UI.bump(throwButton)
	end)
	gadgetButton, gadgetLabel = Panel.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -28, 1, -144),
		Size = UDim2.fromOffset(76, 76),
		Visible = false,
		Parent = holder,
	}, Color3.fromRGB(170, 120, 255), Color3.fromRGB(60, 30, 120), "💨")
	round(gadgetButton)
	gadgetLabel.Position = UDim2.fromOffset(16, 16)
	gadgetLabel.Size = UDim2.new(1, -32, 1, -32)
	gadgetButton.Activated:Connect(function()
		local c = current
		if not c or c.gadgetUsed then
			Sound.play("Denied")
			return
		end
		Remotes.get(Remotes.Names.HeistGadget):FireServer()
		UI.bump(gadgetButton)
	end)

	-- The lock bar: tapping it works as well as the big button
	lockBar = HeistUI.lockBar(layer, function()
		local c = current
		if c and c.picking then
			Remotes.get(Remotes.Names.HeistLock):FireServer(c.picking)
		end
	end)

	bigText = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(480, 50),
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
		Remotes.get(Remotes.Names.HeistStart):FireServer(true)
	end)
	home.Activated:Connect(function()
		Sound.play("Click")
		resultGui.Enabled = false
		CityHUD.setBlocked(false)
	end)
end

-- Fresh Floor Wax: in the waxed room your movement eases in and out (you slide). The default
-- controls set your direction every frame; right after them we blend towards it slowly.
local slide = Vector3.zero
local function waxSlide(dt: number)
	local c = current
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	if not c or not h or not c.night.waxRoom or player:GetAttribute("InHeist") ~= true then
		slide = Vector3.zero
		return
	end
	local x, z = localPos(c)
	if not x or not z or BankGeo.roomAt(c.built.geo, x, z) ~= c.night.waxRoom then
		slide = h.MoveDirection
		return
	end
	local want = h.MoveDirection
	slide = slide:Lerp(want, math.min(1, dt * 1.6))
	if slide.Magnitude > 0.05 then
		h:Move(slide, false)
	end
end

function HeistController.start()
	buildHud()
	buildResult()
	card = HeistUI.card()
	RunService:BindToRenderStep("CityOfThievesWax", Enum.RenderPriority.Input.Value + 1, waxSlide)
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
		coachStep(c)
		-- police: the screen edges pulse red and blue
		if c.police then
			local blue = math.floor(os.clock() * 4) % 2 == 0
			local a = 0.55 + 0.25 * math.sin(os.clock() * 12)
			edges.Left.BackgroundColor3 = if blue
				then Color3.fromRGB(50, 90, 255)
				else Color3.fromRGB(255, 40, 40)
			edges.Right.BackgroundColor3 = if blue
				then Color3.fromRGB(255, 40, 40)
				else Color3.fromRGB(50, 90, 255)
			edges.Left.BackgroundTransparency = a
			edges.Right.BackgroundTransparency = a
		end
		-- you vanish while hiding (inside the locker/box/plant) and during the dumpster flight
		local wantVisible = player:GetAttribute("Hidden") ~= true and not c.flying and not c.inVan
		if wantVisible ~= charVisible then
			charVisible = wantVisible
			setCharacterVisible(wantVisible)
		end
		local root = rootPart()
		local camera = workspace.CurrentCamera
		if os.clock() < c.freezeUntil then
			return -- hit-stop
		end
		if root and camera then
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				camera.CameraType = Enum.CameraType.Scriptable
			end
			local focus = c.camFocus or root.Position
			local want = focus + Vector3.new(0, HeistConfig.CameraHeight, -HeistConfig.CameraBack)
			local intro = introCamera(c, CFrame.lookAt(want, focus + Vector3.new(0, 0, 4)))
			if intro then
				camPos = want
				camera.CFrame = intro
				return
			end
			local prev = camPos
			camPos = if prev and (prev - want).Magnitude < 40
				then prev:Lerp(want, math.min(1, dt * 8))
				else want
			camera.CFrame = CFrame.lookAt(camPos :: Vector3, focus + Vector3.new(0, 0, 4))
		end
	end)
end

return HeistController
