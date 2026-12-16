--!strict
-- The city: a street with your hideout, its neighbours and the getaway van parked at the curb.
-- Built in code by the server (Shared/Decor) and shared by everyone. Businesses come in M3.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local VanModel = require(Shared.VanModel)

local City = {}

local vanTouched: ((player: Player) -> ())? = nil
local spawnCFrame = CFrame.new()

local Decor = require(Shared.Decor)

local SHOPS = {
	{ name = "DONUTS", color = Color3.fromRGB(240, 120, 160) },
	{ name = "BOOKS", color = Color3.fromRGB(70, 140, 200) },
	{ name = "PHONE FIX", color = Color3.fromRGB(90, 190, 120) },
	{ name = "FLOWERS", color = Color3.fromRGB(250, 180, 60) },
}
local COLORS = {
	Color3.fromRGB(176, 112, 92),
	Color3.fromRGB(120, 140, 165),
	Color3.fromRGB(205, 175, 125),
	Color3.fromRGB(140, 120, 160),
	Color3.fromRGB(110, 150, 130),
	Color3.fromRGB(190, 135, 110),
}

-- Buildings with their fronts on the sidewalk, filling x1..x2 on one side of the street.
local shopCount = 0
local function row(world: Instance, north: boolean, x1: number, x2: number, rng: Random)
	local s = CityConfig.Street
	local edge = s.RoadWidth / 2 + s.SidewalkWidth
	local z = if north then edge else -edge
	local x = x1
	while x2 - x >= 16 do
		local width = math.min(rng:NextInteger(4, 6) * 4, x2 - x)
		if x2 - x - width < 16 then
			width = x2 - x
		end
		local cx = x + width / 2
		shopCount += 1
		local cf = CFrame.lookAt(Vector3.new(cx, 0, z), Vector3.new(cx, 0, 0))
		Decor.building(world, cf, width - 0.4, rng:NextInteger(3, 5) * 7 + 2, s.BuildingDepth, {
			color = COLORS[rng:NextInteger(1, #COLORS)],
			lit = 0.25,
			shop = if shopCount % 3 == 1 then SHOPS[(shopCount // 3) % #SHOPS + 1] else nil,
			rng = rng,
		})
		x += width
	end
end

function City.build()
	local s = CityConfig.Street
	local world = Instance.new("Folder")
	world.Name = "City"
	world.Parent = workspace
	local rng = Random.new(2026)

	local halfRoad = s.RoadWidth / 2
	local sidewalk = s.SidewalkWidth
	local edge = halfRoad + sidewalk
	Decor.part(
		world,
		Vector3.new(s.Length + 400, 1, 400),
		CFrame.new(0, -0.5, 0),
		Color3.fromRGB(110, 160, 90),
		Enum.Material.Grass
	)
	Decor.road(world, -s.Length / 2, s.Length / 2, 0, s.RoadWidth, sidewalk)
	-- crossings at both ends
	for _, x in { -s.Length / 2 + 14, s.Length / 2 - 14 } do
		for k = -5, 5 do
			Decor.trim(
				world,
				Vector3.new(5, 0.05, 1.2),
				CFrame.new(x, 0.23, k * 2.1),
				Color3.fromRGB(240, 240, 235)
			)
		end
	end

	-- Your hideout (identity colour orange) in the middle of the north side
	local hcf = CFrame.lookAt(Vector3.new(0, 0, edge), Vector3.new(0, 0, 0))
	local hideout = Decor.building(world, hcf, 30, 18, s.BuildingDepth, {
		color = Color3.fromRGB(150, 92, 68),
		trim = Color3.fromRGB(240, 220, 190),
		lit = 0.6,
		door = false,
		rng = rng,
	})
	hideout.Name = "Hideout"
	-- big orange garage door with ribs, a side door and the sign
	Decor.trim(world, Vector3.new(15, 9, 0.3), hcf * CFrame.new(-4, 4.5, -0.1), Color3.fromRGB(60, 45, 40))
	for k = 0, 7 do
		Decor.trim(
			world,
			Vector3.new(14, 0.9, 0.3),
			hcf * CFrame.new(-4, 0.6 + k * 1.05, -0.25),
			if k % 2 == 0 then Color3.fromRGB(245, 140, 45) else Color3.fromRGB(225, 120, 35),
			Enum.Material.Metal
		)
	end
	Decor.trim(
		world,
		Vector3.new(4.6, 7.4, 0.3),
		hcf * CFrame.new(9, 3.7, -0.1),
		Color3.fromRGB(240, 220, 190)
	)
	Decor.trim(
		world,
		Vector3.new(3.8, 6.8, 0.3),
		hcf * CFrame.new(9, 3.4, -0.2),
		Color3.fromRGB(70, 45, 35),
		Enum.Material.Wood
	)
	local board = Decor.trim(
		world,
		Vector3.new(20, 3.4, 0.5),
		hcf * CFrame.new(-1, 11.5, -0.35),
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

	-- Neighbours on both sides (they become your businesses in M3)
	local half = s.Length / 2
	row(world, true, -half, -15, rng)
	row(world, true, 15, half, rng)
	row(world, false, -half, half, rng)

	-- Street life: lamps, trees, benches, a hydrant and parked cars
	for _, x in { -90, -54, -18, 18, 54, 90 } do
		Decor.lamp(world, CFrame.lookAt(Vector3.new(x, 0.6, halfRoad + 1.2), Vector3.new(x, 0.6, 0)))
		Decor.lamp(
			world,
			CFrame.lookAt(Vector3.new(x + 18, 0.6, -halfRoad - 1.2), Vector3.new(x + 18, 0.6, 0))
		)
	end
	for _, x in { -72, -36, 36, 72, 100 } do
		Decor.tree(world, Vector3.new(x, 0.6, halfRoad + 3), 1, rng)
		Decor.tree(world, Vector3.new(x - 10, 0.6, -halfRoad - 3), 1, rng)
	end
	Decor.bench(world, CFrame.lookAt(Vector3.new(-26, 0.6, edge - 2), Vector3.new(-26, 0.6, 0)))
	Decor.bench(world, CFrame.lookAt(Vector3.new(30, 0.6, -edge + 2), Vector3.new(30, 0.6, 0)))
	Decor.hydrant(world, Vector3.new(16, 0.6, halfRoad + 1.5))
	local carColors = {
		Color3.fromRGB(80, 140, 220),
		Color3.fromRGB(235, 205, 80),
		Color3.fromRGB(120, 190, 150),
		Color3.fromRGB(220, 90, 90),
	}
	for i, x in { -60, 40, 80 } do
		Decor.car(
			world,
			CFrame.lookAt(Vector3.new(x, 0.2, halfRoad - 3.6), Vector3.new(x + 1, 0.2, halfRoad - 3.6)),
			carColors[i]
		)
	end
	for i, x in { -80, -30, 60 } do
		Decor.car(
			world,
			CFrame.lookAt(Vector3.new(x, 0.2, -halfRoad + 3.6), Vector3.new(x - 1, 0.2, -halfRoad + 3.6)),
			carColors[i % #carColors + 1]
		)
	end

	-- Your getaway van, parked at the curb in front of the hideout (cab towards +x)
	local van = CityConfig.VanSpot
	local vanCf = CFrame.lookAt(Vector3.new(van.x, 0.2, van.z), Vector3.new(van.x + 1, 0.2, van.z))
	VanModel.build(vanCf, Color3.fromRGB(240, 120, 40), world, "HEIST", false)
	-- Walk to its back doors to start a heist (the HEIST! button does the same)
	local zoneSize = CityConfig.VanZone
	local backX = van.x - VanModel.BackOffset - zoneSize[1] / 2
	local pad = Decor.trim(
		world,
		Vector3.new(0.1, 5, 5),
		CFrame.new(backX, 0.25, van.z) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(255, 200, 70),
		Enum.Material.Neon
	)
	pad.Shape = Enum.PartType.Cylinder
	pad.Transparency = 0.45
	local zone = Decor.part(
		world,
		Vector3.new(zoneSize[1], zoneSize[2], zoneSize[3]),
		CFrame.new(backX, 2, van.z),
		Color3.new(1, 1, 1),
		nil,
		{ Name = "VanZone", Transparency = 1, CanCollide = false, CanQuery = false }
	)
	zone.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and vanTouched then
			vanTouched(player)
		end
	end)

	-- Spawn on the sidewalk in front of the hideout, looking at the van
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

	-- Fallback light (each client applies its own look: Util/Look)
	Lighting.ClockTime = 16.2
	Lighting.Brightness = 2.4
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 145, 155)
	Lighting.Ambient = Color3.fromRGB(100, 95, 110)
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
