--!strict
-- The district (DESIGN.md §3): a square with a fountain in the middle, a ring road around it and
-- eight blocks on the outside, two per side, all facing the square. Every player gets a block
-- when they join: their hideout, their getaway van at the curb and their three businesses,
-- which grow with the level (Shared/BusinessModel). Free blocks are fenced-off empty lots.
-- Built in code by the server (Shared/Decor) and shared by everyone.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local VanModel = require(Shared.VanModel)
local Decor = require(Shared.Decor)
local BusinessModel = require(Shared.BusinessModel)
local DistrictGeo = require(Shared.DistrictGeo)
local Economy = require(Shared.Economy)
local Format = require(Shared.Format)
local CrewConfig = require(Shared.Config.Crew)
local CrewModel = require(Shared.CrewModel)

local Data = require(script.Parent.Data)

local City = {}

local D = CityConfig.District
local vanTouched: ((player: Player) -> ())? = nil
local plazaSpawn = CFrame.new(0, 3.5, -20)
local world: Folder

type PlotState = {
	plot: DistrictGeo.Plot,
	owner: Player?,
	folder: Folder, -- everything on the block (rebuilt when the owner changes)
	models: { [string]: Model }, -- business id -> model
	levels: { [string]: number }, -- the levels the models show
	crew: Folder?, -- the crew standing on the block
	turf: Model?, -- Frank's sign on the corner, or your flag once you've beaten him
}
local plots: { PlotState } = {}
local plotOf: { [Player]: PlotState } = {}

local GRASS = Color3.fromRGB(105, 205, 95)
local PAVING = Color3.fromRGB(250, 228, 196)
local SIDEWALK = Color3.fromRGB(232, 226, 214)
local CURB = Color3.fromRGB(255, 255, 255)
local ASPHALT = Color3.fromRGB(72, 78, 98)
local LINE = Color3.fromRGB(255, 220, 60)

-- Plot coordinates (x across, z inwards from the front line) -> world.
local function at(p: DistrictGeo.Plot, lx: number, lz: number, y: number?): Vector3
	local x, z = DistrictGeo.toWorld(p, lx, lz)
	return Vector3.new(x, y or 0, z)
end

-- A CFrame at a plot point facing the street (what Decor.building expects).
local function facing(p: DistrictGeo.Plot, lx: number, lz: number, y: number?): CFrame
	local pos = at(p, lx, lz, y)
	return CFrame.lookAt(pos, pos - Vector3.new(p.bx, 0, p.bz))
end

local function rect(
	parent: Instance,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	y: number,
	h: number,
	color: Color3,
	material: Enum.Material
)
	return Decor.part(
		parent,
		Vector3.new(x2 - x1, h, z2 - z1),
		CFrame.new((x1 + x2) / 2, y + h / 2, (z1 + z2) / 2),
		color,
		material
	)
end

-- The square, the ring road and its sidewalks, corner parks.
local function buildCommons(rng: Random)
	local P = D.PlazaHalf
	local R = P + D.RoadWidth
	local F = R + D.SidewalkWidth
	rect(world, -400, 400, -400, 400, -1, 1, GRASS, Enum.Material.Grass)
	-- ring road: north/south full width, east/west in between
	rect(world, -R, R, P, R, 0, 0.2, ASPHALT, Enum.Material.Asphalt)
	rect(world, -R, R, -R, -P, 0, 0.2, ASPHALT, Enum.Material.Asphalt)
	rect(world, P, R, -P, P, 0, 0.2, ASPHALT, Enum.Material.Asphalt)
	rect(world, -R, -P, -P, P, 0, 0.2, ASPHALT, Enum.Material.Asphalt)
	-- dashed centre line around the ring
	local mid = P + D.RoadWidth / 2
	for t = -P + 4, P - 8, 12 do
		for _, s in { -1, 1 } do
			Decor.trim(world, Vector3.new(6, 0.05, 0.5), CFrame.new(t + 3, 0.22, s * mid), LINE)
			Decor.trim(world, Vector3.new(0.5, 0.05, 6), CFrame.new(s * mid, 0.22, t + 3), LINE)
		end
	end
	-- outer sidewalk (where the blocks start) with a curb
	rect(world, -F, F, R, F, 0, 0.6, SIDEWALK, Enum.Material.Concrete)
	rect(world, -F, F, -F, -R, 0, 0.6, SIDEWALK, Enum.Material.Concrete)
	rect(world, R, F, -R, R, 0, 0.6, SIDEWALK, Enum.Material.Concrete)
	rect(world, -F, -R, -R, R, 0, 0.6, SIDEWALK, Enum.Material.Concrete)
	rect(world, -R, R, R, R + 0.6, 0, 0.7, CURB, Enum.Material.Concrete)
	rect(world, -R, R, -R - 0.6, -R, 0, 0.7, CURB, Enum.Material.Concrete)
	rect(world, R, R + 0.6, -R, R, 0, 0.7, CURB, Enum.Material.Concrete)
	rect(world, -R - 0.6, -R, -R, R, 0, 0.7, CURB, Enum.Material.Concrete)

	-- the square: paving, a curb, grass beds, a fountain in the middle
	rect(world, -P, P, -P, P, 0, 0.6, PAVING, Enum.Material.Concrete)
	for _, s in { -1, 1 } do
		rect(world, -P - 0.6, P + 0.6, s * P - 0.3, s * P + 0.3, 0, 0.7, CURB, Enum.Material.Concrete)
		rect(world, s * P - 0.3, s * P + 0.3, -P, P, 0, 0.7, CURB, Enum.Material.Concrete)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local cx, cz = sx * 40, sz * 40
			rect(world, cx - 16, cx + 16, cz - 16, cz + 16, 0, 0.8, GRASS, Enum.Material.Grass)
			Decor.tree(world, Vector3.new(cx, 0.8, cz), 1.3, rng)
			Decor.bench(world, CFrame.lookAt(Vector3.new(cx - sx * 18, 0.6, cz), Vector3.new(0, 0.6, cz)))
			Decor.lamp(
				world,
				CFrame.lookAt(Vector3.new(sx * (P - 2), 0.6, sz * (P - 2)), Vector3.new(0, 0.6, 0)),
				0.8
			)
		end
	end
	local stone = Color3.fromRGB(150, 205, 255)
	local water = Color3.fromRGB(70, 200, 255)
	local basin = Decor.part(
		world,
		Vector3.new(1.6, 22, 22),
		CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.pi / 2),
		stone,
		Enum.Material.Concrete
	)
	basin.Shape = Enum.PartType.Cylinder
	local pool = Decor.trim(
		world,
		Vector3.new(0.4, 19, 19),
		CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
		water,
		Enum.Material.Glass
	)
	pool.Shape = Enum.PartType.Cylinder
	pool.Transparency = 0.2
	Decor.part(world, Vector3.new(2.4, 7, 2.4), CFrame.new(0, 5, 0), stone, Enum.Material.Concrete)
	local bowl = Decor.trim(
		world,
		Vector3.new(0.8, 8, 8),
		CFrame.new(0, 8.6, 0) * CFrame.Angles(0, 0, math.pi / 2),
		stone,
		Enum.Material.Concrete
	)
	bowl.Shape = Enum.PartType.Cylinder
	local spout = Decor.trim(world, Vector3.new(2, 2, 2), CFrame.new(0, 10, 0), water, Enum.Material.Glass)
	spout.Shape = Enum.PartType.Ball
	spout.Transparency = 0.3
	-- a big sign facing the start
	local board = Decor.part(
		world,
		Vector3.new(26, 5, 0.8),
		CFrame.new(0, 4.4, -P + 10),
		Color3.fromRGB(35, 30, 40),
		Enum.Material.Wood
	)
	Decor.sign(
		board,
		Enum.NormalId.Back,
		"CITY OF THIEVES",
		Color3.fromRGB(255, 190, 70),
		Enum.Font.LuckiestGuy
	)
	Decor.sign(
		board,
		Enum.NormalId.Front,
		"CITY OF THIEVES",
		Color3.fromRGB(255, 190, 70),
		Enum.Font.LuckiestGuy
	)
	for _, x in { -11, 11 } do
		Decor.trim(world, Vector3.new(0.8, 2.6, 0.8), CFrame.new(x, 1.6, -P + 10), Color3.fromRGB(60, 50, 45))
	end

	-- corner parks between the blocks
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local cx, cz = sx * (F + 22), sz * (F + 22)
			Decor.tree(world, Vector3.new(cx, 0, cz), 1.5, rng)
			Decor.tree(world, Vector3.new(cx + sx * 12, 0, cz - sz * 10), 1.1, rng)
			Decor.tree(world, Vector3.new(cx - sx * 10, 0, cz + sz * 12), 1.2, rng)
			Decor.bench(
				world,
				CFrame.lookAt(Vector3.new(sx * (F + 4), 0, sz * (F + 4)), Vector3.new(0, 0, 0))
			)
		end
	end
	-- a few parked cars on the ring (not in front of the blocks)
	local carColors = {
		Color3.fromRGB(80, 140, 220),
		Color3.fromRGB(235, 205, 80),
		Color3.fromRGB(120, 190, 150),
		Color3.fromRGB(220, 90, 90),
	}
	for i, c in { { 1, 1 }, { -1, -1 }, { 1, -1 } } do
		local x = c[1] * (R - 3.6)
		local z = c[2] * 6
		Decor.car(world, CFrame.lookAt(Vector3.new(x, 0.2, z), Vector3.new(x, 0.2, z + c[1])), carColors[i])
	end
	-- the skyline behind the blocks
	local far = F + D.PlotDepth + 24
	local colors = {
		Color3.fromRGB(160, 205, 250),
		Color3.fromRGB(255, 190, 175),
		Color3.fromRGB(190, 235, 175),
		Color3.fromRGB(255, 225, 150),
		Color3.fromRGB(215, 190, 250),
	}
	for side = 0, 3 do
		for k = -1, 1 do
			local along = k * 70
			local x, z
			if side == 0 then
				x, z = along, far
			elseif side == 1 then
				x, z = far, along
			elseif side == 2 then
				x, z = along, -far
			else
				x, z = -far, along
			end
			local pos = Vector3.new(x, 0, z)
			local h = 40 + rng:NextInteger(0, 4) * 8
			local body = Decor.part(
				world,
				Vector3.new(40, h, 30),
				CFrame.lookAt(pos, Vector3.zero) * CFrame.new(0, h / 2, 15),
				colors[rng:NextInteger(1, #colors)],
				Enum.Material.Concrete
			)
			body.CastShadow = false
		end
	end
end

-- The next area: a harbor behind the skyline, closed for now (the boss scene ends on it).
local function buildHarbor()
	local H = CityConfig.Harbor
	local hx, hz = H.x, H.z
	local folder = Instance.new("Folder")
	folder.Name = "Harbor"
	folder.Parent = world
	-- the sea and a wooden pier
	local sea =
		rect(folder, -400, 400, hz + 8, 400, -0.5, 0.6, Color3.fromRGB(60, 175, 255), Enum.Material.Glass)
	sea.Transparency = 0.1
	rect(
		folder,
		hx - 70,
		hx + 70,
		hz - 10,
		hz + 14,
		0,
		1,
		Color3.fromRGB(205, 150, 95),
		Enum.Material.WoodPlanks
	)
	-- containers in toy colours
	local boxes: { { x: number, color: Color3 } } = {
		{ x = -50, color = Color3.fromRGB(245, 80, 70) },
		{ x = -42, color = Color3.fromRGB(60, 150, 245) },
		{ x = 42, color = Color3.fromRGB(90, 210, 110) },
		{ x = 50, color = Color3.fromRGB(255, 200, 50) },
	}
	for _, b in boxes do
		Decor.part(folder, Vector3.new(7, 6, 14), CFrame.new(hx + b.x, 4, hz), b.color, Enum.Material.Metal)
	end
	-- two cranes leaning over the water
	for _, cx in { -22, 22 } do
		local orange = Color3.fromRGB(255, 150, 40)
		Decor.part(
			folder,
			Vector3.new(2.4, 34, 2.4),
			CFrame.new(hx + cx, 18, hz + 4),
			orange,
			Enum.Material.Metal
		)
		Decor.trim(
			folder,
			Vector3.new(2, 2, 30),
			CFrame.new(hx + cx, 34, hz + 14),
			orange,
			Enum.Material.Metal
		)
		Decor.trim(
			folder,
			Vector3.new(0.3, 12, 0.3),
			CFrame.new(hx + cx, 27, hz + 26),
			Color3.fromRGB(60, 60, 70)
		)
	end
	-- two boats
	for i, bx in { -60, 55 } do
		local cf = CFrame.new(hx + bx, 0.6, hz + 40 + i * 14)
		Decor.part(
			folder,
			Vector3.new(22, 4, 8),
			cf * CFrame.new(0, 1.5, 0),
			if i == 1 then Color3.fromRGB(240, 70, 70) else Color3.fromRGB(70, 120, 230),
			Enum.Material.SmoothPlastic
		)
		Decor.trim(folder, Vector3.new(7, 4, 6), cf * CFrame.new(-4, 5.5, 0), Color3.fromRGB(255, 255, 255))
		Decor.trim(folder, Vector3.new(2, 4, 2), cf * CFrame.new(-4, 9.5, 0), Color3.fromRGB(255, 200, 50))
	end
	-- the sign, facing the district
	local board = Decor.part(
		folder,
		Vector3.new(30, 6, 0.8),
		CFrame.new(hx, 8, hz - 8),
		Color3.fromRGB(35, 30, 40),
		Enum.Material.Wood
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		Decor.sign(
			board,
			face,
			"⚓ HARBOR – COMING SOON",
			Color3.fromRGB(120, 220, 255),
			Enum.Font.LuckiestGuy
		)
	end
	for _, x in { -13, 13 } do
		Decor.trim(
			folder,
			Vector3.new(0.8, 5, 0.8),
			CFrame.new(hx + x, 2.5, hz - 8),
			Color3.fromRGB(60, 50, 45)
		)
	end
end

-- A fenced empty lot with a sign: nobody has this block yet.
local function buildFree(state: PlotState)
	local p = state.plot
	local f = state.folder
	local w = D.PlotWidth / 2 - 2
	local wood = Color3.fromRGB(255, 255, 250) -- a white picket fence
	for x = -w, w, 15.6 do
		Decor.part(f, Vector3.new(0.5, 3.4, 0.5), CFrame.new(at(p, x, 1.5, 1.7)), wood, Enum.Material.Wood)
	end
	for _, y in { 1.2, 2.6 } do
		Decor.trim(f, Vector3.new(w * 2, 0.35, 0.25), facing(p, 0, 1.5, y), wood, Enum.Material.Wood)
	end
	local board = Decor.trim(
		f,
		Vector3.new(9, 3, 0.3),
		facing(p, 0, 1.2, 5),
		Color3.fromRGB(250, 240, 220),
		Enum.Material.Wood
	)
	Decor.sign(board, Enum.NormalId.Front, "FREE PLOT", Color3.fromRGB(60, 170, 80), Enum.Font.LuckiestGuy)
	Decor.trim(f, Vector3.new(0.4, 3.6, 0.4), facing(p, 0, 1.4, 1.8), wood, Enum.Material.Wood)
end

local function businessInfo(id: string, level: number): BusinessModel.Info
	local b = Economy.business(CityConfig, id)
	local offer = Economy.nextBusiness(CityConfig, id, 0, 0)
	return {
		id = id,
		name = if b then b.name else id,
		level = level,
		tier = Economy.tier(CityConfig, level),
		width = D.Lots[id].w,
		price = Format.cash(offer.price),
		rep = if b then b.rep else 0,
	}
end

local function buildBusiness(state: PlotState, id: string, level: number)
	local old = state.models[id]
	if old then
		old:Destroy()
	end
	local lot = D.Lots[id]
	state.models[id] =
		BusinessModel.build(state.folder, facing(state.plot, lot.x, 0), businessInfo(id, level))
	state.levels[id] = level
end

-- The corner of your block: Frank's sign until you beat him (DESIGN.md §5), then your flag.
-- 4 parts either way. Named "Turf" so the client's end scene can find and topple it.
local TURF_X = D.PlotWidth / 2 - 4
local function buildTurf(state: PlotState, player: Player, yours: boolean)
	local old = state.turf
	if old then
		old:Destroy()
	end
	local p = state.plot
	local model = Instance.new("Model")
	model.Name = "Turf"
	model:SetAttribute("Yours", yours)
	local base = facing(p, TURF_X, -D.SidewalkWidth + 3, 0.6)
	local pole = Decor.part(
		model,
		Vector3.new(0.6, 14, 0.6),
		base * CFrame.new(0, 7, 0),
		Color3.fromRGB(240, 240, 250),
		Enum.Material.Metal
	)
	pole.Name = "Pole"
	Decor.trim(model, Vector3.new(2.4, 0.6, 2.4), base * CFrame.new(0, 0.3, 0), Color3.fromRGB(70, 75, 95))
	if yours then
		-- your flag: orange like your van, with your name, and a gold ball on top
		local flag = Decor.trim(
			model,
			Vector3.new(6.5, 4, 0.2),
			base * CFrame.new(-3.5, 11.6, 0),
			Color3.fromRGB(255, 140, 40),
			Enum.Material.Fabric
		)
		flag.Name = "Flag"
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			Decor.sign(
				flag,
				face,
				"★ " .. player.DisplayName,
				Color3.fromRGB(255, 250, 220),
				nil,
				Color3.fromRGB(150, 60, 20)
			)
		end
		local ball = Decor.trim(
			model,
			Vector3.new(1.2, 1.2, 1.2),
			base * CFrame.new(0, 14.4, 0),
			Color3.fromRGB(255, 205, 50),
			Enum.Material.Metal
		)
		ball.Shape = Enum.PartType.Ball
	else
		-- Frank's sign: yellow with red letters, like his hot dog stand
		local board = Decor.trim(
			model,
			Vector3.new(9, 4.6, 0.5),
			base * CFrame.new(0, 11.5, 0),
			Color3.fromRGB(255, 220, 70),
			Enum.Material.Wood
		)
		board.Name = "Board"
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			Decor.sign(
				board,
				face,
				"🌭 FRANK'S TURF",
				Color3.fromRGB(230, 50, 40),
				nil,
				Color3.fromRGB(255, 255, 255)
			)
		end
	end
	model.PrimaryPart = pole
	model.Parent = state.folder
	state.turf = model
end

-- Your hideout, your van and your businesses.
local function buildOwned(state: PlotState, player: Player)
	local p = state.plot
	local f = state.folder
	local rng = Random.new(p.index * 97)
	local data = Data.get(player)
	-- a concrete forecourt and a back yard
	local lot = D.Lots.Hideout
	local hcf = facing(p, lot.x, 0)
	local hideout = Decor.building(f, hcf, lot.w, 24, 22, {
		color = Color3.fromRGB(135, 95, 215),
		trim = Color3.fromRGB(255, 240, 200),
		lit = 0.4,
		door = false,
		firstRow = 17,
		simple = true,
		rng = rng,
	})
	hideout.Name = "Hideout"
	-- orange garage door with ribs, a side door and the sign
	Decor.trim(f, Vector3.new(12, 9, 0.3), hcf * CFrame.new(-3.5, 4.5, -0.1), Color3.fromRGB(60, 45, 40))
	for k = 0, 7 do
		Decor.trim(
			f,
			Vector3.new(11, 0.9, 0.3),
			hcf * CFrame.new(-3.5, 0.6 + k * 1.05, -0.25),
			if k % 2 == 0 then Color3.fromRGB(245, 140, 45) else Color3.fromRGB(225, 120, 35),
			Enum.Material.Metal
		)
	end
	Decor.door(f, hcf * CFrame.new(6.5, 0, 0), Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 240, 200))
	local board = Decor.trim(
		f,
		Vector3.new(18, 3.4, 0.5),
		hcf * CFrame.new(0, 11.5, -0.35),
		Color3.fromRGB(35, 30, 38),
		Enum.Material.Wood
	)
	Decor.sign(board, Enum.NormalId.Front, "THE HIDEOUT", Color3.fromRGB(255, 170, 60), Enum.Font.LuckiestGuy)
	local glow = Instance.new("SpotLight")
	glow.Face = Enum.NormalId.Front
	glow.Range = 14
	glow.Angle = 100
	glow.Brightness = 1.5
	glow.Color = Color3.fromRGB(255, 190, 120)
	glow.Parent = board
	-- the owner's name over the roof
	local tag = Decor.trim(f, Vector3.new(1, 1, 1), CFrame.new(at(p, lot.x, 4, 30)), Color3.new(1, 1, 1))
	tag.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 44)
	gui.MaxDistance = 160
	gui.LightInfluence = 0
	gui.Parent = tag
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 1)
	name.Text = player.DisplayName
	name.TextScaled = true
	name.Font = Enum.Font.LuckiestGuy
	name.TextColor3 = Color3.fromRGB(255, 190, 70)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(40, 25, 20)
	stroke.Parent = name
	name.Parent = gui

	-- street furniture on the curb
	Decor.lamp(f, facing(p, -D.PlotWidth / 2 + 3, -D.SidewalkWidth + 1.2, 0.6), 0.6)
	buildTurf(state, player, if data then data.District.Owned else false)

	-- the getaway van at the curb, cab to the right; walk to its back doors to start a heist
	local v = D.VanSpot
	local vanPos = at(p, v.x, v.z, 0.2)
	local right = Vector3.new(p.rx, 0, p.rz)
	VanModel.build(CFrame.lookAt(vanPos, vanPos + right), Color3.fromRGB(240, 120, 40), f, "HEIST", false)
	local zoneSize = D.VanZone
	local back = at(p, v.x - VanModel.BackOffset - zoneSize[1] / 2, v.z, 0)
	local pad = Decor.trim(
		f,
		Vector3.new(0.1, 5, 5),
		CFrame.new(back + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(255, 200, 70),
		Enum.Material.Neon
	)
	pad.Shape = Enum.PartType.Cylinder
	pad.Transparency = 0.45
	local zone = Decor.part(
		f,
		Vector3.new(zoneSize[1], zoneSize[2], zoneSize[3]),
		CFrame.fromMatrix(back + Vector3.new(0, 2, 0), right, Vector3.yAxis), -- x along the van
		Color3.new(1, 1, 1),
		nil,
		{ Name = "VanZone", Transparency = 1, CanCollide = false, CanQuery = false }
	)
	zone.Touched:Connect(function(hit)
		local character = hit.Parent
		local who = character and Players:GetPlayerFromCharacter(character)
		if who and who == state.owner and vanTouched then
			vanTouched(who)
		end
	end)

	for id in BusinessModel.Styles do
		buildBusiness(state, id, if data then (data.Businesses :: any)[id] or 0 else 0)
	end
end

local function clear(state: PlotState)
	state.folder:ClearAllChildren()
	state.models = {}
	state.levels = {}
	state.crew = nil
	state.turf = nil
end

function City.build()
	world = Instance.new("Folder")
	world.Name = "City"
	world.Parent = workspace
	buildCommons(Random.new(2026))
	buildHarbor()
	for i = 1, D.Plots do
		local folder = Instance.new("Folder")
		folder.Name = "Plot" .. i
		folder.Parent = world
		local state: PlotState = {
			plot = DistrictGeo.plot(D, i),
			owner = nil,
			folder = folder,
			models = {},
			levels = {},
			crew = nil,
			turf = nil,
		}
		plots[i] = state
		buildFree(state)
	end

	-- Fallback spawn in the square (you're moved to your block as soon as it's yours)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.2, 6)
	spawn.CFrame = CFrame.new(plazaSpawn.Position.X, 0.7, plazaSpawn.Position.Z)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world

	-- Fallback light (each client applies its own look: Util/Look)
	Lighting.ClockTime = 16.2
	Lighting.Brightness = 2.4
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 145, 155)
	Lighting.Ambient = Color3.fromRGB(100, 95, 110)
end

-- Give a player the first free block (after their data loaded). Returns the plot number.
function City.assign(player: Player): number?
	local existing = plotOf[player]
	if existing then
		return existing.plot.index
	end
	for _, state in plots do
		if not state.owner then
			state.owner = player
			plotOf[player] = state
			clear(state)
			buildOwned(state, player)
			player:SetAttribute("Plot", state.plot.index)
			return state.plot.index
		end
	end
	return nil
end

function City.release(player: Player)
	local state = plotOf[player]
	if not state then
		return
	end
	plotOf[player] = nil
	state.owner = nil
	clear(state)
	buildFree(state)
end

-- Rebuild the businesses whose level changed (after buying or an admin skip).
function City.refresh(player: Player)
	local state = plotOf[player]
	local data = Data.get(player)
	if not state or not data then
		return
	end
	for id in BusinessModel.Styles do
		local level = (data.Businesses :: any)[id] or 0
		if state.levels[id] ~= level then
			buildBusiness(state, id, level)
		end
	end
end

-- After you beat Frank (and the client's end scene toppled his sign): raise your flag.
function City.refreshTurf(player: Player, yours: boolean)
	local state = plotOf[player]
	if state then
		buildTurf(state, player, yours)
	end
end

-- Your crew on your block: by the hideout door when free, in front of the place they run, gone
-- while on a job.
function City.refreshCrew(player: Player)
	local state = plotOf[player]
	local data = Data.get(player)
	if not state or not data then
		return
	end
	if state.crew then
		state.crew:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Crew"
	folder.Parent = state.folder
	state.crew = folder
	local p = state.plot
	local freeSpot = 0
	for _, m in CrewConfig.Members do
		local d = (data.Crew :: any)[m.id]
		if d and d.Owned and d.Task ~= "Job" then
			local x, z
			if d.Task == "Business" and D.Lots[d.Target] then
				x, z = D.Lots[d.Target].x + D.Lots[d.Target].w / 2 - 2.5, -2.2
			else
				x, z = D.Lots.Hideout.x + 2 + freeSpot * 3.2, -2.6
				freeSpot += 1
			end
			local pos = at(p, x, z, 0.6)
			local street = pos - Vector3.new(p.bx, 0, p.bz)
			CrewModel.build(folder, CFrame.lookAt(pos, street), m, true)
		end
	end
end

-- Where business `id` of this player stands (its front, at eye height), for effects.
function City.lotPosition(player: Player, id: string): Vector3?
	local state = plotOf[player]
	local lot = D.Lots[id]
	if not state or not lot then
		return nil
	end
	return at(state.plot, lot.x, 0, 6)
end

function City.onVanTouched(callback: (player: Player) -> ())
	vanTouched = callback
end

-- Where you stand in the city: on the sidewalk next to your van (or in the square).
function City.returnCFrame(player: Player): CFrame
	local state = plotOf[player]
	if not state then
		return plazaSpawn
	end
	local p = state.plot
	local s = D.Spawn
	local v = D.VanSpot
	local pos = at(p, s.x, s.z, 3.5)
	return CFrame.lookAt(pos, at(p, v.x, v.z, 3.5))
end

-- Move the player's character to their block.
function City.sendHome(player: Player)
	local character = player.Character
	if character and character.PrimaryPart then
		character:PivotTo(City.returnCFrame(player))
	end
end

function City.walkSpeed(): number
	return CityConfig.WalkSpeed
end

-- Normal movement in the city (heists turn jumping off: it's never needed and walls are low).
function City.applyMovement(h: Humanoid)
	h.WalkSpeed = CityConfig.WalkSpeed
	h.UseJumpPower = false
	h.JumpHeight = CityConfig.JumpHeight
end

return City
