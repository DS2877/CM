--!strict
-- The city (M0/M1): an empty street with your hideout and the getaway van. Built in code by the
-- server and shared by everyone. Businesses, levels and the district come in M3.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local VanModel = require(Shared.VanModel)

local City = {}

local vanTouched: ((player: Player) -> ())? = nil
local spawnCFrame = CFrame.new()

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function sign(target: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0.3
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.LuckiestGuy
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(30, 25, 30)
	stroke.Parent = label
	label.Parent = gui
end

-- A building block with a row of windows facing the street (`facing` = +1 north side faces -z).
local function building(
	parent: Instance,
	x: number,
	width: number,
	height: number,
	north: boolean,
	color: Color3
)
	local s = CityConfig.Street
	local depth = s.BuildingDepth
	local edge = s.RoadWidth / 2 + s.SidewalkWidth
	local zc = if north then edge + depth / 2 else -(edge + depth / 2)
	local front = if north then edge else -edge
	local dir = if north then -1 else 1
	part(
		parent,
		"Building",
		Vector3.new(width, height, depth),
		Vector3.new(x, height / 2, zc),
		color,
		Enum.Material.Brick
	)
	for row = 1, math.floor((height - 4) / 7) do
		part(
			parent,
			"Windows",
			Vector3.new(width - 4, 3, 0.4),
			Vector3.new(x, 3 + row * 7, front + dir * 0.1),
			Color3.fromRGB(255, 225, 150),
			Enum.Material.Glass
		)
	end
end

function City.build()
	local s = CityConfig.Street
	local world = Instance.new("Folder")
	world.Name = "City"
	world.Parent = workspace

	local halfRoad = s.RoadWidth / 2
	local sidewalk = s.SidewalkWidth
	part(
		world,
		"Ground",
		Vector3.new(s.Length + 120, 1, 260),
		Vector3.new(0, -0.5, 0),
		Color3.fromRGB(95, 150, 80),
		Enum.Material.Grass
	)
	part(
		world,
		"Road",
		Vector3.new(s.Length, 0.2, s.RoadWidth),
		Vector3.new(0, 0.1, 0),
		Color3.fromRGB(60, 62, 70),
		Enum.Material.Asphalt
	)
	for i = -5, 5 do
		part(
			world,
			"Line",
			Vector3.new(6, 0.05, 0.6),
			Vector3.new(i * 18, 0.22, 0),
			Color3.fromRGB(240, 210, 80)
		)
	end
	for _, side in { 1, -1 } do
		part(
			world,
			"Sidewalk",
			Vector3.new(s.Length, 0.6, sidewalk),
			Vector3.new(0, 0.3, side * (halfRoad + sidewalk / 2)),
			Color3.fromRGB(200, 190, 175),
			Enum.Material.Concrete
		)
	end

	-- Your hideout (identity color orange) in the middle of the north side
	local edge = halfRoad + sidewalk
	local hideout = part(
		world,
		"Hideout",
		Vector3.new(30, 16, s.BuildingDepth),
		Vector3.new(0, 8, edge + s.BuildingDepth / 2),
		Color3.fromRGB(150, 95, 70),
		Enum.Material.Brick
	)
	local board = part(
		world,
		"HideoutSign",
		Vector3.new(22, 4, 0.6),
		Vector3.new(0, 12, edge - 0.4),
		Color3.fromRGB(245, 150, 50),
		Enum.Material.Wood
	)
	sign(board, Enum.NormalId.Front, "THE HIDEOUT", Color3.fromRGB(255, 245, 225))
	part(
		world,
		"Door",
		Vector3.new(6, 8, 0.4),
		Vector3.new(0, 4, edge - 0.1),
		Color3.fromRGB(70, 45, 35),
		Enum.Material.Wood
	)
	local _ = hideout

	-- Rundown neighbours (they become your businesses in M3)
	local colors = {
		Color3.fromRGB(120, 120, 135),
		Color3.fromRGB(140, 110, 100),
		Color3.fromRGB(105, 125, 120),
		Color3.fromRGB(130, 115, 140),
	}
	local i = 0
	for _, x in { -84, -54, -26, 26, 54, 84 } do
		i += 1
		building(world, x, 24, 14 + (i % 3) * 6, true, colors[i % #colors + 1])
		building(world, x + 6, 26, 12 + ((i + 1) % 3) * 7, false, colors[(i + 1) % #colors + 1])
	end
	building(world, 0, 36, 22, false, Color3.fromRGB(115, 105, 125))

	-- Street lamps
	for _, x in { -70, -35, 35, 70 } do
		part(
			world,
			"LampPost",
			Vector3.new(0.6, 12, 0.6),
			Vector3.new(x, 6, edge - 1),
			Color3.fromRGB(50, 50, 60),
			Enum.Material.Metal
		)
		local bulb = part(
			world,
			"Lamp",
			Vector3.new(1.6, 1, 1.6),
			Vector3.new(x, 12.4, edge - 1),
			Color3.fromRGB(255, 230, 170),
			Enum.Material.Neon
		)
		local light = Instance.new("PointLight")
		light.Range = 22
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(255, 220, 160)
		light.Parent = bulb
	end

	-- Your getaway van (back doors towards the hideout)
	local van = CityConfig.VanSpot
	local vanCf = CFrame.new(van.x, 0.2, van.z)
	VanModel.build(vanCf, Color3.fromRGB(240, 120, 40), world, "HEIST")
	local zoneSize = CityConfig.VanZone
	local zone = part(
		world,
		"VanZone",
		Vector3.new(zoneSize[1], zoneSize[2], zoneSize[3]),
		Vector3.new(van.x, 2, van.z + 7.5),
		Color3.fromRGB(255, 220, 80),
		Enum.Material.Neon
	)
	zone.Transparency = 0.75
	zone.CanCollide = false
	zone.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and vanTouched then
			vanTouched(player)
		end
	end)

	-- Spawn on the sidewalk, looking at the van
	local sp = CityConfig.Spawn
	spawnCFrame = CFrame.lookAt(Vector3.new(sp.x, 3.5, sp.z), Vector3.new(van.x, 3.5, van.z))
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.2, 6)
	spawn.CFrame = CFrame.new(sp.x, 0.7, sp.z)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world

	-- Late afternoon light: warm and bright, child friendly
	Lighting.ClockTime = 16.5
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 140, 150)
	Lighting.Ambient = Color3.fromRGB(90, 85, 95)
end

function City.onVanTouched(callback: (player: Player) -> ())
	vanTouched = callback
end

-- Where you come back to after a heist.
function City.returnCFrame(): CFrame
	return spawnCFrame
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
