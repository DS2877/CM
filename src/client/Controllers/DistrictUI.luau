--!strict
-- Your block in the city (DESIGN.md §3 "Ditt kvarter", §6 "Staden"): walk up to one of your
-- businesses and a card shows its level, what it earns and the BUY / UPGRADE button; at your
-- hideout the card sells gear. Bills fly from your businesses to your cash, and buying a level
-- pops a ring. Only intents go to the server (BuyBusiness / BuyGear): it decides the price.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local CrewConfig = require(Shared.Config.Crew)
local HeistConfig = require(Shared.Config.Heist)
local DistrictGeo = require(Shared.DistrictGeo)
local Economy = require(Shared.Economy)
local HeistRules = require(Shared.HeistRules)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)
local HeistFX = require(script.Parent.Parent.Util.HeistFX)
local Haptics = require(script.Parent.Parent.Util.Haptics)
local CityHUD = require(script.Parent.CityHUD)

local DistrictUI = {}

local player = Players.LocalPlayer
local D = CityConfig.District
local BUSINESSES = { "HotDog", "Laundry", "Arcade" }
local ACCENT: { [string]: Color3 } = {
	HotDog = Color3.fromRGB(255, 110, 80),
	Laundry = Color3.fromRGB(90, 180, 255),
	Arcade = Color3.fromRGB(250, 110, 210),
	Hideout = Color3.fromRGB(255, 170, 60),
}
local GREEN = Color3.fromRGB(110, 215, 110)
local GREY = Color3.fromRGB(150, 150, 160)

local function num(name: string): number
	local v = player:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

local function myPlot(): DistrictGeo.Plot?
	local index = player:GetAttribute("Plot")
	if typeof(index) ~= "number" then
		return nil
	end
	return DistrictGeo.plot(D, index)
end

-- World position of a lot's front on your block (y = height).
local function lotPos(id: string, y: number): Vector3?
	local p = myPlot()
	local lot = D.Lots[id]
	if not p or not lot then
		return nil
	end
	local x, z = DistrictGeo.toWorld(p, lot.x, 0)
	return Vector3.new(x, y, z)
end

-- The lot whose front you stand closest to (within ShopRange), or nil.
local function nearestLot(): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local best, bestDist = nil, D.ShopRange
	for id in D.Lots do
		local pos = lotPos(id, 0)
		if pos then
			local d = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z).Magnitude
			if d < bestDist then
				best, bestDist = id, d
			end
		end
	end
	return best
end

function DistrictUI.start()
	local gui = UI.new("ScreenGui", {
		Name = "DistrictUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 3,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local card: Frame = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -128),
		Size = UDim2.fromOffset(400, 150),
		BackgroundColor3 = UI.Glass,
		BackgroundTransparency = UI.GlassTransparency,
		Visible = false,
		Parent = gui,
	}, { UI.corner(18), UI.stroke(Color3.new(1, 1, 1), 1.5, 0.8) })
	UI.scaleObject(card)
	local title = UI.bigText({
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.new(1, -32, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = card,
	})
	local info = UI.label({
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.fromRGB(230, 230, 235),
		Text = "",
		Parent = card,
	})
	-- one big button for a business, two for gear
	local function makeButton(pos: UDim2, size: UDim2): (TextButton, TextLabel)
		local b, l = Panel.button(
			{ Position = pos, Size = size, Parent = card },
			GREEN,
			Color3.fromRGB(20, 60, 20),
			""
		)
		return b, l
	end
	local buy, buyLabel = makeButton(UDim2.fromOffset(16, 74), UDim2.new(1, -32, 0, 62))
	local gearA, gearALabel = makeButton(UDim2.fromOffset(16, 74), UDim2.new(0.5, -22, 0, 62))
	local gearB, gearBLabel = makeButton(UDim2.new(0.5, 6, 0, 74), UDim2.new(0.5, -22, 0, 62))

	local current: string? = nil
	local actions: { [TextButton]: () -> () } = {}

	local function style(b: TextButton, l: TextLabel, text: string, enabled: boolean)
		l.Text = text
		b.BackgroundColor3 = if enabled then GREEN else GREY
	end

	-- Try to buy: check cash and Rep locally first (the server checks again).
	local function attempt(b: TextButton, price: number, ok: boolean, send: () -> ())
		if not ok or num("Cash") < price then
			Sound.play("Denied")
			UI.bump(b, 0.06)
			if ok then
				CityHUD.notice("Need " .. Format.cash(price - num("Cash")) .. " more. Pull off a heist!")
			end
			return
		end
		Sound.play("Click")
		send()
	end

	local function refresh()
		local id = current
		if not id then
			return
		end
		if id == "Hideout" then
			title.Text = "🧰 GEAR SHOP"
			title.TextColor3 = ACCENT.Hideout
			info.Text = "Carry more and run faster with a full stack"
			buy.Visible = false
			gearA.Visible, gearB.Visible = true, true
			local function gear(
				b: TextButton,
				l: TextLabel,
				kind: string,
				icon: string,
				describe: (step: number) -> string
			)
				local step = num("Gear_" .. kind)
				local offer = Economy.nextGear(HeistConfig, step)
				if offer.reason == "max" then
					style(b, l, icon .. " MAX\n" .. describe(step), false)
					actions[b] = function()
						Sound.play("Denied")
					end
					return
				end
				style(
					b,
					l,
					icon
						.. " "
						.. Format.cash(offer.price)
						.. "\n"
						.. describe(step)
						.. " → "
						.. describe(offer.level),
					num("Cash") >= offer.price
				)
				actions[b] = function()
					attempt(b, offer.price, true, function()
						Remotes.get(Remotes.Names.BuyGear):FireServer(kind)
					end)
				end
			end
			gear(gearA, gearALabel, "Backpack", "🎒", function(step)
				return HeistRules.capacity(HeistConfig, step) .. " slots"
			end)
			gear(gearB, gearBLabel, "Sneakers", "👟", function(step)
				return "Lv " .. step
			end)
			return
		end
		buy.Visible = true
		gearA.Visible, gearB.Visible = false, false
		local b = Economy.business(CityConfig, id)
		local level = num("Biz_" .. id)
		local offer = Economy.nextBusiness(CityConfig, id, level, num("Rep"))
		title.Text = (if b then b.name else id) .. (if level > 0 then "  ·  Lv " .. level else "")
		title.TextColor3 = ACCENT[id] or Color3.new(1, 1, 1)
		-- a crew member running the place adds 50 %
		local mul, runner = 1, ""
		for _, m in CrewConfig.Members do
			if player:GetAttribute("Crew_" .. m.id) == "Business:" .. id then
				mul, runner = 1 + CrewConfig.BusinessBonus, "  " .. m.icon .. " +50 %"
			end
		end
		local now = Economy.businessIncome(CityConfig, id, level) * mul
		if offer.reason == "max" then
			info.Text = "+" .. Format.cash(now) .. "/min  ·  top level!" .. runner
			style(buy, buyLabel, "MAX", false)
			actions[buy] = function()
				Sound.play("Denied")
			end
			return
		end
		local after = Economy.businessIncome(CityConfig, id, offer.level) * mul
		info.Text = (if level > 0 then "+" .. Format.cash(now) .. "/min → " else "Earns ")
			.. "+"
			.. Format.cash(after)
			.. "/min"
			.. runner
		local verb = if level == 0 then "BUY " else "UPGRADE "
		if offer.reason == "rep" then
			style(buy, buyLabel, "Needs " .. (if b then b.rep else 0) .. " ⭐ Rep", false)
			actions[buy] = function()
				attempt(buy, offer.price, false, function() end)
				CityHUD.notice("Earn Rep with heists (and time) to buy this.")
			end
			return
		end
		style(buy, buyLabel, verb .. Format.cash(offer.price), num("Cash") >= offer.price)
		actions[buy] = function()
			attempt(buy, offer.price, true, function()
				Remotes.get(Remotes.Names.BuyBusiness):FireServer(id)
			end)
		end
	end

	for _, b in { buy, gearA, gearB } do
		b.Activated:Connect(function()
			local fn = actions[b]
			if fn then
				fn()
			end
		end)
	end
	for _, attr in
		{
			"Cash",
			"Rep",
			"Biz_HotDog",
			"Biz_Laundry",
			"Biz_Arcade",
			"Gear_Backpack",
			"Gear_Sneakers",
			"Crew_Bosse",
			"Crew_Mimmi",
		}
	do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end

	-- Show the card for the lot you stand at (checked a few times a second)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		local id = if player:GetAttribute("InHeist") == true then nil else nearestLot()
		if id ~= current then
			current = id
			if id then
				refresh()
				if not card.Visible then
					card.Visible = true
					UI.bump(card, 0.05)
					Sound.play("Open")
				end
			else
				card.Visible = false
			end
		end
	end)

	-- Flying bills: from a business on screen to the cash pill
	local function bill(from: Vector3, amount: number)
		local camera = workspace.CurrentCamera
		local target = CityHUD.cashTarget()
		if not camera or not target then
			return
		end
		local screen, onScreen = camera:WorldToViewportPoint(from)
		if not onScreen then
			return
		end
		local label = UI.bigText({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(screen.X, screen.Y),
			Size = UDim2.fromOffset(110, 34),
			Text = "💵 +" .. Format.cash(amount),
			TextColor3 = Color3.fromRGB(150, 255, 150),
			Parent = gui,
		})
		local rise = UDim2.fromOffset(screen.X, screen.Y - 40)
		UI.tween(label, 0.35, { Position = rise })
		task.delay(0.45, function()
			UI.tween(label, 0.55, { Position = UDim2.fromOffset(target.X, target.Y), TextTransparency = 0.3 })
			task.wait(0.55)
			label:Destroy()
			CityHUD.bumpCash()
		end)
	end

	Remotes.get(Remotes.Names.CityEvent).OnClientEvent:Connect(function(e: any)
		if typeof(e) ~= "table" then
			return
		end
		if e.kind == "income" and typeof(e.amounts) == "table" then
			for _, id in BUSINESSES do
				local amount = e.amounts[id]
				local pos = lotPos(id, 9)
				if typeof(amount) == "number" and amount > 0 and pos then
					bill(pos, amount)
				end
			end
		elseif e.kind == "level" and typeof(e.id) == "string" then
			local b = Economy.business(CityConfig, e.id)
			local pos = lotPos(e.id, 0)
			if pos then
				HeistFX.ring(workspace, pos + Vector3.new(0, 0.4, -0), 14, ACCENT[e.id] or GREEN)
			end
			Sound.play("Payout")
			Haptics.pulse(if e.tierUp then "heavy" else "light")
			local name = if b then b.name else e.id
			if e.level == 1 then
				CityHUD.notice("You bought the " .. name .. "!")
			elseif e.tierUp then
				CityHUD.notice(name .. " grew bigger! Lv " .. tostring(e.level))
			else
				CityHUD.notice(name .. " Lv " .. tostring(e.level))
			end
		elseif e.kind == "gear" then
			local pos = lotPos("Hideout", 0)
			if pos then
				HeistFX.ring(workspace, pos, 10, ACCENT.Hideout)
			end
			Sound.play("Payout")
			Haptics.pulse("light")
		end
	end)
end

return DistrictUI
