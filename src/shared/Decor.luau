--!strict
-- Street decor built from blocks: building facades, street lamps, trees, benches, hydrants and
-- parked cars. Used by the server (the city) and the client (the street around the pawn shop).
-- Roblox-only (not used by Lune tests). Everything is anchored; `cf` puts a thing on the ground
-- with its front facing cf.LookVector.

local Decor = {}

export type PartProps = { [string]: any }

function Decor.rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

function Decor.part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: PartProps?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Decoration that never gets in the way (no collisions, no raycasts, no shadow).
function Decor.trim(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return Decor.part(
		parent,
		size,
		cf,
		color,
		material,
		{ CanCollide = false, CanQuery = false, CastShadow = false }
	)
end

-- Text painted on one face of a part.
function Decor.sign(
	target: BasePart,
	face: Enum.NormalId,
	text: string,
	color: Color3,
	font: Enum.Font?,
	stroke: Color3?
): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0.2
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.LuckiestGuy
	label.TextColor3 = color
	if stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = 3
		s.Color = stroke
		s.Parent = label
	end
	label.Parent = gui
	return label
end

local LIT = Color3.fromRGB(255, 208, 142) -- a lamp-lit room behind the glass (no glow)
local DARK_GLASS = Color3.fromRGB(56, 76, 102)

-- A window on a facade: frame, pane, cross bars, sill and lintel. `cf` is the window's centre on
-- the wall face, looking out of the wall (cf.LookVector).
function Decor.window(parent: Instance, cf: CFrame, w: number, h: number, lit: boolean, frame: Color3)
	Decor.trim(parent, Vector3.new(w + 0.7, h + 0.7, 0.25), cf * CFrame.new(0, 0, -0.12), frame)
	local pane = Decor.trim(
		parent,
		Vector3.new(w, h, 0.1),
		cf * CFrame.new(0, 0, -0.26),
		if lit then LIT else DARK_GLASS
	)
	pane.Reflectance = if lit then 0 else 0.12
	Decor.trim(parent, Vector3.new(0.22, h, 0.12), cf * CFrame.new(0, 0, -0.33), frame)
	Decor.trim(parent, Vector3.new(w, 0.22, 0.12), cf * CFrame.new(0, h * 0.18, -0.33), frame)
	Decor.trim(parent, Vector3.new(w + 1, 0.3, 0.7), cf * CFrame.new(0, -h / 2 - 0.45, -0.4), frame)
	Decor.trim(
		parent,
		Vector3.new(w + 1, 0.45, 0.35),
		cf * CFrame.new(0, h / 2 + 0.55, -0.2),
		frame:Lerp(Color3.new(0, 0, 0), 0.15)
	)
end

-- A cheaper window: frame, pane and sill.
function Decor.simpleWindow(parent: Instance, cf: CFrame, w: number, h: number, lit: boolean, frame: Color3)
	Decor.trim(parent, Vector3.new(w + 0.7, h + 0.7, 0.25), cf * CFrame.new(0, 0, -0.12), frame)
	local pane = Decor.trim(
		parent,
		Vector3.new(w, h, 0.1),
		cf * CFrame.new(0, 0, -0.26),
		if lit then LIT else DARK_GLASS
	)
	pane.Reflectance = if lit then 0 else 0.12
	Decor.trim(parent, Vector3.new(w + 1, 0.3, 0.7), cf * CFrame.new(0, -h / 2 - 0.45, -0.4), frame)
end

-- A shop window: a wide lit pane behind glass with mullions, in a dark frame.
function Decor.shopfront(parent: Instance, cf: CFrame, w: number, h: number, lit: boolean, frame: Color3)
	Decor.trim(parent, Vector3.new(w + 0.6, h + 0.6, 0.25), cf * CFrame.new(0, 0, -0.12), frame)
	Decor.trim(parent, Vector3.new(w, h, 0.1), cf * CFrame.new(0, 0, -0.26), if lit then LIT else DARK_GLASS)
	Decor.trim(
		parent,
		Vector3.new(w, h, 0.08),
		cf * CFrame.new(0, 0, -0.34),
		Color3.fromRGB(175, 210, 230),
		Enum.Material.Glass
	).Transparency =
		0.65
	local n = math.max(1, math.floor(w / 4))
	for k = 1, n - 1 do
		Decor.trim(parent, Vector3.new(0.25, h, 0.14), cf * CFrame.new(-w / 2 + w * k / n, 0, -0.4), frame)
	end
end

-- A front door with a frame, panels and a knob.
function Decor.door(parent: Instance, cf: CFrame, color: Color3, frame: Color3)
	Decor.trim(parent, Vector3.new(4.8, 7.6, 0.3), cf * CFrame.new(0, 3.8, -0.1), frame)
	Decor.trim(parent, Vector3.new(3.8, 6.9, 0.3), cf * CFrame.new(0, 3.45, -0.22), color, Enum.Material.Wood)
	for _, y in { 2, 5 } do
		Decor.trim(
			parent,
			Vector3.new(2.8, 2.2, 0.15),
			cf * CFrame.new(0, y, -0.4),
			color:Lerp(Color3.new(0, 0, 0), 0.18),
			Enum.Material.Wood
		)
	end
	local knob = Decor.trim(
		parent,
		Vector3.new(0.4, 0.4, 0.4),
		cf * CFrame.new(1.4, 3.4, -0.5),
		Color3.fromRGB(230, 190, 70),
		Enum.Material.Metal
	)
	knob.Shape = Enum.PartType.Ball
	Decor.trim(
		parent,
		Vector3.new(5.2, 0.4, 1.2),
		cf * CFrame.new(0, 0.2, -0.6),
		Color3.fromRGB(175, 170, 160),
		Enum.Material.Concrete
	)
end

export type BuildingOpts = {
	color: Color3,
	trim: Color3?,
	material: Enum.Material?,
	lit: number?, -- share of windows with the lights on (0..1)
	shop: { name: string, color: Color3 }?, -- storefront with an awning and a sign
	door: boolean?,
	firstRow: number?, -- height of the lowest row of upper windows (default 10)
	simple: boolean?, -- cheaper upper windows (3 parts instead of 6) to stay inside the part budget
	rng: Random?,
}

-- A building whose front face sits on cf (bottom centre of the facade), body behind it.
function Decor.building(
	parent: Instance,
	cf: CFrame,
	width: number,
	height: number,
	depth: number,
	o: BuildingOpts
): Model
	local m = Instance.new("Model")
	m.Name = "Building"
	local rng = o.rng or Random.new(7)
	local trim = o.trim or o.color:Lerp(Color3.new(1, 1, 1), 0.45)
	local dark = o.color:Lerp(Color3.new(0, 0, 0), 0.35)
	-- body (front face at local z = 0, body towards +z)
	Decor.part(
		m,
		Vector3.new(width, height, depth),
		cf * CFrame.new(0, height / 2, depth / 2),
		o.color,
		o.material or Enum.Material.Brick
	)
	-- plinth, cornice and a roof ledge
	Decor.trim(
		m,
		Vector3.new(width + 0.4, 1.2, 0.5),
		cf * CFrame.new(0, 0.6, -0.2),
		dark,
		Enum.Material.Concrete
	)
	Decor.trim(
		m,
		Vector3.new(width + 1.2, 1, 1.4),
		cf * CFrame.new(0, height + 0.1, 0.2),
		trim,
		Enum.Material.Concrete
	)
	Decor.trim(
		m,
		Vector3.new(width - 0.6, 0.3, depth - 1.4),
		cf * CFrame.new(0, height + 0.05, depth / 2 + 0.3),
		dark:Lerp(Color3.new(0.2, 0.2, 0.22), 0.5),
		Enum.Material.Slate
	)
	-- a box or two on the roof
	for _ = 1, rng:NextInteger(1, 2) do
		local bx = rng:NextNumber(-width / 2 + 3, width / 2 - 3)
		local bz = rng:NextNumber(3, depth - 3)
		Decor.trim(
			m,
			Vector3.new(3, 1.8, 2.4),
			cf * CFrame.new(bx, height + 1, bz),
			Color3.fromRGB(170, 175, 180),
			Enum.Material.Metal
		)
	end
	-- upper windows, some of them lit
	local lit = o.lit or 0.4
	local cols = math.max(1, math.floor((width - 2) / 7))
	local span = width / cols
	local y = o.firstRow or 10
	while y + 2.6 < height - 0.5 do
		for i = 1, cols do
			local x = -width / 2 + span * (i - 0.5)
			if o.simple then
				Decor.simpleWindow(m, cf * CFrame.new(x, y, 0), 2.6, 3.4, rng:NextNumber() < lit, trim)
			else
				Decor.window(m, cf * CFrame.new(x, y, 0), 2.6, 3.4, rng:NextNumber() < lit, trim)
			end
		end
		y += 7
	end
	-- ground floor: a shop front or a door
	local shop = o.shop
	if shop then
		Decor.shopfront(m, cf * CFrame.new(0, 3.4, 0), width - 4, 4.6, true, dark)
		-- striped awning
		local stripes = math.max(2, math.floor((width - 2) / 2))
		local w = (width - 2) / stripes
		for i = 1, stripes do
			Decor.trim(
				m,
				Vector3.new(w, 0.25, 2.6),
				cf
					* CFrame.new(-width / 2 + 1 + w * (i - 0.5), 6.8, -1.2)
					* CFrame.Angles(math.rad(-18), 0, 0),
				if i % 2 == 0 then Color3.fromRGB(250, 245, 235) else shop.color,
				Enum.Material.Fabric
			)
		end
		local board =
			Decor.trim(m, Vector3.new(math.min(width - 4, 16), 1.8, 0.3), cf * CFrame.new(0, 8.4, -0.2), dark)
		Decor.sign(board, Enum.NormalId.Front, shop.name, Color3.fromRGB(255, 240, 210), Enum.Font.FredokaOne)
	elseif o.door ~= false then
		Decor.door(m, cf, dark, trim)
		for _, x in { -width / 2 + 4, width / 2 - 4 } do
			if math.abs(x) > 5 then
				Decor.window(m, cf * CFrame.new(x, 4.2, 0), 2.6, 3, rng:NextNumber() < lit, trim)
			end
		end
	end
	m.Parent = parent
	return m
end

-- Street lamp on the curb; the arm reaches over the street (cf.LookVector).
function Decor.lamp(parent: Instance, cf: CFrame, bright: number?): PointLight
	local m = Instance.new("Model")
	m.Name = "Lamp"
	local metal = Color3.fromRGB(40, 110, 180)
	Decor.part(m, Vector3.new(0.9, 0.6, 0.9), cf * CFrame.new(0, 0.3, 0), metal, Enum.Material.Metal)
	Decor.part(m, Vector3.new(0.45, 12, 0.45), cf * CFrame.new(0, 6, 0), metal, Enum.Material.Metal)
	Decor.trim(m, Vector3.new(0.3, 0.3, 2.6), cf * CFrame.new(0, 11.9, -1.2), metal, Enum.Material.Metal)
	local head =
		Decor.trim(m, Vector3.new(1.4, 0.5, 1.2), cf * CFrame.new(0, 11.7, -2.4), metal, Enum.Material.Metal)
	local bulb = Decor.trim(
		m,
		Vector3.new(1, 0.25, 0.8),
		cf * CFrame.new(0, 11.4, -2.4),
		Color3.fromRGB(255, 225, 170),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = bright or 1.4
	light.Color = Color3.fromRGB(255, 205, 140)
	light.Shadows = false
	light.Parent = bulb
	local _ = head
	m.Parent = parent
	return light
end

function Decor.tree(parent: Instance, pos: Vector3, scale: number?, rng: Random?)
	local s = scale or 1
	local r = rng or Random.new(3)
	local m = Instance.new("Model")
	m.Name = "Tree"
	Decor.part(
		m,
		Vector3.new(3, 0.6, 3),
		CFrame.new(pos + Vector3.new(0, 0.3, 0)),
		Color3.fromRGB(120, 110, 100),
		Enum.Material.Concrete
	)
	Decor.trim(
		m,
		Vector3.new(2.6, 0.2, 2.6),
		CFrame.new(pos + Vector3.new(0, 0.62, 0)),
		Color3.fromRGB(90, 65, 45),
		Enum.Material.Ground
	)
	Decor.part(
		m,
		Vector3.new(0.8, 6 * s, 0.8),
		CFrame.new(pos + Vector3.new(0, 3 * s, 0)),
		Color3.fromRGB(105, 75, 50),
		Enum.Material.Wood
	)
	local greens = { Color3.fromRGB(90, 200, 80), Color3.fromRGB(70, 185, 95), Color3.fromRGB(140, 215, 70) }
	for i, o in { Vector3.new(0, 7.2, 0), Vector3.new(1.4, 6.3, 0.6), Vector3.new(-1.2, 6.5, -0.8) } do
		local d = (if i == 1 then 5.2 else 3.6) * s * r:NextNumber(0.9, 1.1)
		Decor.trim(
			m,
			Vector3.new(d, d, d),
			CFrame.new(pos + o * s),
			greens[r:NextInteger(1, #greens)],
			Enum.Material.Grass
		).Shape =
			Enum.PartType.Ball
	end
	m.Parent = parent
end

function Decor.bench(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Bench"
	local wood = Color3.fromRGB(240, 90, 80)
	local metal = Color3.fromRGB(40, 110, 180)
	for _, x in { -2, 2 } do
		Decor.part(m, Vector3.new(0.3, 1.6, 1.6), cf * CFrame.new(x, 0.8, 0), metal, Enum.Material.Metal)
	end
	Decor.part(m, Vector3.new(5, 0.3, 1.6), cf * CFrame.new(0, 1.6, 0), wood, Enum.Material.WoodPlanks)
	Decor.trim(m, Vector3.new(5, 1.2, 0.25), cf * CFrame.new(0, 2.5, 0.75), wood, Enum.Material.WoodPlanks)
	m.Parent = parent
end

function Decor.hydrant(parent: Instance, pos: Vector3)
	local red = Color3.fromRGB(220, 60, 50)
	Decor.part(
		parent,
		Vector3.new(0.9, 1.6, 0.9),
		CFrame.new(pos + Vector3.new(0, 0.8, 0)),
		red,
		Enum.Material.Metal
	)
	Decor.trim(
		parent,
		Vector3.new(1.1, 0.4, 1.1),
		CFrame.new(pos + Vector3.new(0, 1.75, 0)),
		red,
		Enum.Material.Metal
	)
	Decor.trim(
		parent,
		Vector3.new(1.6, 0.4, 0.4),
		CFrame.new(pos + Vector3.new(0, 1.1, 0)),
		Color3.fromRGB(230, 200, 60),
		Enum.Material.Metal
	)
end

-- A small parked car; its nose points along cf.LookVector.
function Decor.car(parent: Instance, cf: CFrame, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Car"
	local dark = Color3.fromRGB(35, 38, 45)
	local glass = Color3.fromRGB(120, 160, 190)
	Decor.part(m, Vector3.new(5.4, 2, 10), cf * CFrame.new(0, 1.7, 0), color)
	Decor.part(m, Vector3.new(4.8, 1.8, 5), cf * CFrame.new(0, 3.6, 0.6), color)
	Decor.trim(m, Vector3.new(4.9, 1.3, 5.1), cf * CFrame.new(0, 3.65, 0.6), glass, Enum.Material.Glass).Transparency =
		0.15
	Decor.trim(
		m,
		Vector3.new(5.5, 0.5, 0.4),
		cf * CFrame.new(0, 1.1, -5.05),
		Color3.fromRGB(200, 200, 205),
		Enum.Material.Metal
	)
	Decor.trim(
		m,
		Vector3.new(5.5, 0.5, 0.4),
		cf * CFrame.new(0, 1.1, 5.05),
		Color3.fromRGB(200, 200, 205),
		Enum.Material.Metal
	)
	for _, x in { -1.9, 1.9 } do
		Decor.trim(
			m,
			Vector3.new(0.9, 0.5, 0.2),
			cf * CFrame.new(x, 2, -5.05),
			Color3.fromRGB(255, 245, 210),
			Enum.Material.Neon
		)
		Decor.trim(
			m,
			Vector3.new(0.9, 0.5, 0.2),
			cf * CFrame.new(x, 2, 5.05),
			Color3.fromRGB(220, 40, 40),
			Enum.Material.Neon
		)
		for _, z in { -3.2, 3.2 } do
			Decor.trim(
				m,
				Vector3.new(0.8, 2, 2),
				cf * CFrame.new(x * 1.32, 1, z) * CFrame.Angles(0, 0, 0),
				dark
			).Shape =
				Enum.PartType.Cylinder
		end
	end
	m.Parent = parent
end

-- Road with curbs and dashed centre line, running along x. `z` is the road's centre line.
function Decor.road(
	parent: Instance,
	x1: number,
	x2: number,
	z: number,
	width: number,
	sidewalk: number,
	y: number?
)
	local base = y or 0
	local len = x2 - x1
	local cx = (x1 + x2) / 2
	Decor.part(
		parent,
		Vector3.new(len, 0.2, width),
		CFrame.new(cx, base + 0.1, z),
		Color3.fromRGB(72, 78, 98),
		Enum.Material.Asphalt
	)
	local dash = 6
	local x = x1 + 3
	while x < x2 - 3 do
		Decor.trim(
			parent,
			Vector3.new(dash, 0.05, 0.5),
			CFrame.new(x + dash / 2, base + 0.22, z),
			Color3.fromRGB(245, 210, 80)
		)
		x += dash * 2
	end
	for _, side in { -1, 1 } do
		local edge = z + side * width / 2
		Decor.part(
			parent,
			Vector3.new(len, 0.7, 0.6),
			CFrame.new(cx, base + 0.35, edge + side * 0.3),
			Color3.fromRGB(255, 255, 255),
			Enum.Material.Concrete
		)
		Decor.part(
			parent,
			Vector3.new(len, 0.6, sidewalk - 0.6),
			CFrame.new(cx, base + 0.3, edge + side * (0.6 + (sidewalk - 0.6) / 2)),
			Color3.fromRGB(232, 226, 214),
			Enum.Material.Concrete
		)
		-- paving seams every 5 studs
		local sx = x1 + 5
		while sx < x2 do
			Decor.trim(
				parent,
				Vector3.new(0.15, 0.05, sidewalk - 0.6),
				CFrame.new(sx, base + 0.62, edge + side * (0.6 + (sidewalk - 0.6) / 2)),
				Color3.fromRGB(175, 168, 158)
			)
			sx += 5
		end
	end
end

return Decor
