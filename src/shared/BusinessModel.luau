--!strict
-- Builds one business on your block (Roblox-only, used by Server/Services/City). The look grows
-- with the level (Config/City.LookLevels): tier 0 is a boarded-up shop with a FOR SALE sign,
-- tier 1..4 is a bigger building each time with more signs and more customers outside.
-- cf = bottom centre of the lot's front, LookVector towards the street.

local Decor = require(script.Parent.Decor)

local BusinessModel = {}

export type Style = {
	sign: string, -- shop sign text
	body: Color3,
	accent: Color3, -- awning, roof sign
	material: Enum.Material,
}

BusinessModel.Styles = {
	HotDog = {
		sign = "HOT DOGS",
		body = Color3.fromRGB(255, 222, 120),
		accent = Color3.fromRGB(245, 70, 60),
		material = Enum.Material.Brick,
	},
	Laundry = {
		sign = "LAUNDRY",
		body = Color3.fromRGB(140, 230, 205),
		accent = Color3.fromRGB(40, 140, 245),
		material = Enum.Material.Concrete,
	},
	Arcade = {
		sign = "ARCADE",
		body = Color3.fromRGB(125, 90, 225),
		accent = Color3.fromRGB(255, 90, 200),
		material = Enum.Material.Brick,
	},
} :: { [string]: Style }

local WIDTH = { 0.62, 0.78, 0.92, 1 }
local HEIGHT = { 9, 13, 18, 24 }
local DEPTH = { 12, 16, 20, 24 }

local CREAM = Color3.fromRGB(250, 240, 220)
local SHIRTS = {
	Color3.fromRGB(80, 150, 230),
	Color3.fromRGB(240, 200, 70),
	Color3.fromRGB(110, 200, 120),
	Color3.fromRGB(235, 110, 110),
}

-- A blocky customer: body (with legs) and head (2 parts).
local function person(parent: Instance, cf: CFrame, shirt: Color3)
	Decor.trim(parent, Vector3.new(1.8, 4, 1), cf * CFrame.new(0, 2, 0), shirt)
	Decor.trim(parent, Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 4.6, 0), Color3.fromRGB(245, 205, 160))
end

-- A floating name + level tag over the lot (readable from the sidewalk and the square).
local function badge(parent: Instance, at: Vector3, title: string, sub: string, color: Color3)
	local anchor = Decor.trim(parent, Vector3.new(1, 1, 1), CFrame.new(at), color)
	anchor.Transparency = 1
	anchor.Name = "Badge"
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(170, 52)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = anchor
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(25, 22, 35)
	back.BackgroundTransparency = 0.25
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = back
	local function line(text: string, y: number, h: number, c: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0.05, y)
		l.Size = UDim2.fromScale(0.9, h)
		l.Text = text
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = c
		l.Parent = back
	end
	line(title, 0.06, 0.52, Color3.new(1, 1, 1))
	line(sub, 0.56, 0.38, color)
end

-- Tier 0: an empty shop with boarded windows and a FOR SALE board on a post.
local function forSale(m: Model, cf: CFrame, w: number, style: Style, price: string, rep: number)
	local width = w * 0.85
	local grey = style.body:Lerp(Color3.fromRGB(130, 125, 120), 0.6)
	Decor.part(m, Vector3.new(width, 9, 12), cf * CFrame.new(0, 4.5, 6), grey, Enum.Material.Brick)
	Decor.trim(
		m,
		Vector3.new(width + 0.8, 0.8, 1),
		cf * CFrame.new(0, 9.2, 0.2),
		grey:Lerp(Color3.new(0, 0, 0), 0.25),
		Enum.Material.Concrete
	)
	-- boarded window and door
	local wood = Color3.fromRGB(160, 120, 75)
	Decor.trim(
		m,
		Vector3.new(width * 0.5, 4, 0.2),
		cf * CFrame.new(-width * 0.15, 4, -0.1),
		Color3.fromRGB(45, 40, 40)
	)
	for _, a in { 12, -12 } do
		Decor.trim(
			m,
			Vector3.new(width * 0.55, 0.7, 0.2),
			cf * CFrame.new(-width * 0.15, 4, -0.3) * CFrame.Angles(0, 0, math.rad(a)),
			wood,
			Enum.Material.WoodPlanks
		)
	end
	Decor.trim(
		m,
		Vector3.new(3.4, 6.6, 0.2),
		cf * CFrame.new(width * 0.3, 3.3, -0.1),
		wood,
		Enum.Material.WoodPlanks
	)
	-- FOR SALE board on a post by the sidewalk
	Decor.trim(
		m,
		Vector3.new(0.4, 5, 0.4),
		cf * CFrame.new(0, 2.5, -4),
		Color3.fromRGB(120, 90, 60),
		Enum.Material.Wood
	)
	local board =
		Decor.trim(m, Vector3.new(6, 3.4, 0.3), cf * CFrame.new(0, 5.6, -4), CREAM, Enum.Material.Wood)
	local text = "FOR SALE\n" .. price
	if rep > 0 then
		text ..= "\n" .. rep .. " Rep"
	end
	Decor.sign(board, Enum.NormalId.Front, text, style.accent, Enum.Font.FredokaOne)
end

-- Hot Dog tier 1: a cart with an umbrella.
local function cart(m: Model, cf: CFrame, style: Style)
	local c = cf * CFrame.new(0, 0, 3)
	Decor.part(m, Vector3.new(7, 3, 3.4), c * CFrame.new(0, 2.2, 0), CREAM, Enum.Material.SmoothPlastic)
	Decor.trim(m, Vector3.new(7.2, 0.8, 3.6), c * CFrame.new(0, 3.9, 0), style.accent)
	for _, x in { -2.4, 2.4 } do
		local wheel = Decor.trim(
			m,
			Vector3.new(0.5, 1.6, 1.6),
			c * CFrame.new(x, 0.8, -1.8),
			Color3.fromRGB(40, 40, 45)
		)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.CFrame = c * CFrame.new(x, 0.8, -1.8) * CFrame.Angles(0, math.pi / 2, 0)
	end
	Decor.trim(
		m,
		Vector3.new(0.3, 5, 0.3),
		c * CFrame.new(0, 6.5, 0),
		Color3.fromRGB(200, 200, 205),
		Enum.Material.Metal
	)
	local top =
		Decor.trim(m, Vector3.new(0.6, 8, 8), c * CFrame.new(0, 9, 0), style.accent, Enum.Material.Fabric)
	top.Shape = Enum.PartType.Cylinder
	top.CFrame = c * CFrame.new(0, 9, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local board = Decor.trim(m, Vector3.new(5.4, 1.2, 0.2), c * CFrame.new(0, 2.4, -1.82), style.accent)
	Decor.sign(board, Enum.NormalId.Front, style.sign, CREAM, Enum.Font.LuckiestGuy)
end

-- The big thing on the roof or next to the door at the top tier.
local function mascot(m: Model, id: string, cf: CFrame, style: Style)
	if id == "HotDog" then
		local bun = Decor.trim(m, Vector3.new(9, 2.4, 2.4), cf, Color3.fromRGB(225, 165, 85))
		bun.Shape = Enum.PartType.Cylinder
		local dog =
			Decor.trim(m, Vector3.new(11, 1.6, 1.6), cf * CFrame.new(0, 1, -0.4), Color3.fromRGB(200, 75, 55))
		dog.Shape = Enum.PartType.Cylinder
		Decor.trim(m, Vector3.new(8, 0.3, 0.4), cf * CFrame.new(0, 1.85, -0.6), Color3.fromRGB(250, 210, 50))
	elseif id == "Laundry" then
		Decor.trim(m, Vector3.new(5, 5, 4), cf, Color3.fromRGB(240, 244, 248))
		local door = Decor.trim(m, Vector3.new(0.3, 3.2, 3.2), cf * CFrame.new(0, -0.2, -2.05), style.accent)
		door.Shape = Enum.PartType.Cylinder
		door.CFrame = cf * CFrame.new(0, -0.2, -2.05) * CFrame.Angles(0, math.pi / 2, 0)
		door.Transparency = 0.2
		Decor.trim(m, Vector3.new(4, 0.5, 0.2), cf * CFrame.new(0, 2, -2.05), Color3.fromRGB(90, 95, 110))
	else
		Decor.trim(m, Vector3.new(4, 1.2, 4), cf * CFrame.new(0, -2, 0), Color3.fromRGB(40, 40, 50))
		Decor.trim(
			m,
			Vector3.new(0.7, 4, 0.7),
			cf * CFrame.new(0, 0.4, 0),
			Color3.fromRGB(60, 60, 70),
			Enum.Material.Metal
		)
		local ball = Decor.trim(m, Vector3.new(2.6, 2.6, 2.6), cf * CFrame.new(0, 2.8, 0), style.accent)
		ball.Shape = Enum.PartType.Ball
	end
end

export type Info = {
	id: string,
	name: string, -- "Hot Dog Stand"
	level: number,
	tier: number,
	width: number, -- the lot's width
	price: string, -- formatted price of the next level (for the FOR SALE board)
	rep: number, -- Rep needed to buy (tier 0 only)
}

function BusinessModel.build(parent: Instance, cf: CFrame, info: Info): Model
	local m = Instance.new("Model")
	m.Name = "Business_" .. info.id
	local style = BusinessModel.Styles[info.id]
	local tier = info.tier
	local rng = Random.new(info.level * 31 + #info.id)
	local top = 10
	if tier == 0 then
		forSale(m, cf, info.width, style, info.price, info.rep)
		top = 11
	elseif tier == 1 and info.id == "HotDog" then
		cart(m, cf, style)
	else
		local width = info.width * WIDTH[tier]
		local height = HEIGHT[tier]
		Decor.building(m, cf, width, height, DEPTH[tier], {
			color = style.body,
			material = style.material,
			lit = 0.6,
			shop = { name = style.sign, color = style.accent },
			firstRow = 11,
			simple = true,
			rng = rng,
		})
		top = height + 1
		if tier >= 3 then
			-- a sign on the roof, lit at the top tier
			for _, x in { -width * 0.3, width * 0.3 } do
				Decor.trim(
					m,
					Vector3.new(0.4, 3, 0.4),
					cf * CFrame.new(x, height + 1.5, 3),
					Color3.fromRGB(70, 70, 80),
					Enum.Material.Metal
				)
			end
			local board = Decor.trim(
				m,
				Vector3.new(width * 0.8, 3.6, 0.4),
				cf * CFrame.new(0, height + 4.6, 3),
				Color3.fromRGB(30, 28, 40)
			)
			Decor.sign(board, Enum.NormalId.Front, style.sign, style.accent, Enum.Font.LuckiestGuy, CREAM)
			if tier >= 4 then
				local glow = Instance.new("SpotLight")
				glow.Face = Enum.NormalId.Front
				glow.Range = 16
				glow.Angle = 110
				glow.Brightness = 2
				glow.Color = style.accent
				glow.Parent = board
				mascot(m, info.id, cf * CFrame.new(0, height + 9, 3), style)
			end
			top = height + 7
		end
	end
	-- customers outside: one per tier
	for k = 1, tier do
		local x = (k - (tier + 1) / 2) * 3.2
		person(
			m,
			cf * CFrame.new(x, 0.6, -5.5 - (k % 2) * 1.2) * CFrame.Angles(0, math.pi + (k - 2) * 0.3, 0),
			SHIRTS[(k - 1) % #SHIRTS + 1]
		)
	end
	badge(
		m,
		(cf * CFrame.new(0, top + 4, -1)).Position,
		info.name,
		if info.level > 0 then "Lv " .. info.level else "For sale",
		style.accent
	)
	m.Parent = parent
	return m
end

return BusinessModel
