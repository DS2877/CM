--!strict
-- Builds the pawn shop locally from Config/Bank (DESIGN.md §7: the server only has it as data).
-- Blocks only: the street around it (Shared/Decor), tiled floors, brick and plaster walls,
-- furniture, room lights and the van.
-- M2: locked doors (they collide until opened), the keycard on Steve's desk, hiding spots, the
-- dumpster you land in, pizza on the counter, a waxed hallway and police lights.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bank = require(Shared.Config.Bank)
local Loot = require(Shared.Config.Loot)
local BankGeo = require(Shared.BankGeo)
local VanModel = require(Shared.VanModel)
local Format = require(Shared.Format)

local Decor = require(Shared.Decor)
local ItemModel = require(script.Parent.Parent.Util.ItemModel)

local BankRender = {}

export type Options = {
	locks: { [string]: number }, -- locked door id -> hits needed
	keycard: boolean,
	pizza: boolean,
	waxRoom: string?,
	dark: boolean, -- Blackout
}

export type Built = {
	model: Model,
	origin: Vector3,
	geo: any, -- current geometry: closed doors included (replaced when a door opens)
	items: { [number]: Model },
	doors: { [string]: Model },
	hideSpots: { Model },
	van: Model,
	dumpster: Model,
	keycard: Model?,
	pizza: Model?,
	setItem: (id: number, kind: string, value: number, x: number?, z: number?) -> Model?,
	removeItem: (id: number) -> (),
	openDoor: (id: string) -> (),
	setKeycard: (visible: boolean) -> (),
	setPizza: (visible: boolean) -> (),
	setPolice: (on: boolean) -> (),
	destroy: () -> (),
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local baseGeo = BankGeo.new(Bank)

local function closedList(locks: { [string]: number }): { string }
	local out = {}
	for id in locks do
		table.insert(out, id)
	end
	return out
end

-- A small world tag that only shows up close (sized in studs, so it shrinks with distance).
local function tag(
	parent: BasePart,
	text: string,
	offsetY: number,
	color: Color3,
	studs: Vector2,
	maxDistance: number?
): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(studs.X, studs.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = maxDistance or 24
	gui.LightInfluence = 0
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(20, 15, 20)
	stroke.Parent = label
	label.Parent = gui
	return label
end

type FloorLook = { material: Enum.Material, a: Color3, b: Color3? }
local FLOORS: { [string]: FloorLook } = {
	Shop = {
		material = Enum.Material.Marble,
		a = Color3.fromRGB(236, 226, 205),
		b = Color3.fromRGB(90, 200, 185),
	},
	Office = { material = Enum.Material.Fabric, a = Color3.fromRGB(110, 150, 235) },
	Hallway = { material = Enum.Material.SmoothPlastic, a = Color3.fromRGB(250, 228, 195) },
	Storage = { material = Enum.Material.Concrete, a = Color3.fromRGB(205, 195, 175) },
	Vault = { material = Enum.Material.DiamondPlate, a = Color3.fromRGB(160, 180, 215) },
}

local function isOuter(w: any): boolean
	return w.x1 <= 0.6 or w.z1 <= 0.6 or w.x2 >= Bank.Width - 0.6 or w.z2 >= Bank.Depth - 0.6
end

function BankRender.build(origin: Vector3, opts: Options): Built
	local model = Instance.new("Model")
	model.Name = "PawnShop"
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(origin + Vector3.new(x, y, z))
	end
	local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		return Decor.part(model, size, cf, color, material)
	end
	local function trim(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		return Decor.trim(model, size, cf, color, material)
	end
	local geo = BankGeo.withClosedDoors(baseGeo, closedList(opts.locks))
	local dark = opts.dark
	local rng = Random.new(11)
	local W, D, H = Bank.Width, Bank.Depth, Bank.WallHeight
	local function door(id: string): Bank.Door
		for _, d in Bank.Doors do
			if d.id == id then
				return d
			end
		end
		error("no door " .. id)
	end
	local function room(id: string): Bank.Room
		for _, r in Bank.Rooms do
			if r.id == id then
				return r
			end
		end
		error("no room " .. id)
	end
	local function prop(kind: string): any
		for _, p in Bank.Props do
			if p.kind == kind then
				return p
			end
		end
		error("no prop " .. kind)
	end
	local front, backDoor = door("Front"), door("Back")
	local shopRoom, officeRoom = room("Shop"), room("Office")
	local counter = prop("Counter")
	local counterX, counterZ = (counter.x1 + counter.x2) / 2, (counter.z1 + counter.z2) / 2

	-- The neighbourhood -------------------------------------------------
	part(
		Vector3.new(W + 360, 0.1, D + 300),
		at(W / 2, -0.05, D / 2),
		Color3.fromRGB(105, 205, 95),
		Enum.Material.Grass
	)
	local roadZ = Bank.SidewalkZ - Bank.RoadWidth / 2
	Decor.road(
		model,
		origin.X - 120,
		origin.X + W + 120,
		origin.Z + roadZ,
		Bank.RoadWidth,
		-Bank.SidewalkZ,
		origin.Y
	)
	-- the alley on the left (back door) and the side lot on the right (office window)
	part(
		Vector3.new(14, 0.2, D + 8),
		at(-7, 0.1, D / 2 + 2),
		Color3.fromRGB(72, 78, 98),
		Enum.Material.Asphalt
	)
	part(
		Vector3.new(14, 0.2, D + 8),
		at(W + 7, 0.1, D / 2 + 2),
		Color3.fromRGB(72, 78, 98),
		Enum.Material.Asphalt
	)
	for i = 0, 3 do
		trim(Vector3.new(0.3, 0.05, 5), at(W + 4, 0.22, D * 0.3 + i * 9), Color3.fromRGB(235, 235, 230))
	end
	-- a low brick wall behind the bank
	part(Vector3.new(W + 40, 4, 1), at(W / 2, 2, D + 5), Color3.fromRGB(150, 85, 70), Enum.Material.Brick)
	local buildingColors = {
		Color3.fromRGB(150, 195, 250),
		Color3.fromRGB(255, 170, 140),
		Color3.fromRGB(205, 170, 250),
		Color3.fromRGB(150, 225, 165),
	}
	local function house(
		x: number,
		z: number,
		width: number,
		height: number,
		facing: Vector3,
		i: number,
		shop: { name: string, color: Color3 }?
	)
		local pos = origin + Vector3.new(x, 0, z)
		Decor.building(model, CFrame.lookAt(pos, pos + facing), width, height, 26, {
			color = buildingColors[(i - 1) % #buildingColors + 1],
			lit = if dark then 0.08 else 0.35,
			shop = shop,
			rng = rng,
		})
	end
	local south = Vector3.new(0, 0, -1)
	-- the neighbours right next to the bank stay low so they don't hide it from the camera
	house(-30, 0, 32, 13, south, 1, { name = "LAUNDROMAT", color = Color3.fromRGB(80, 170, 220) })
	house(-66, 0, 36, 23, south, 2)
	house(W + 30, 0, 32, 13, south, 3, { name = "DINER", color = Color3.fromRGB(230, 80, 80) })
	house(W + 64, 0, 30, 23, south, 4)
	for i, x in { -40, -6, 28, 62, 96, 130, 164 } do
		house(
			x,
			roadZ - Bank.RoadWidth / 2 + Bank.SidewalkZ,
			32,
			16 + (i % 3) * 7,
			Vector3.new(0, 0, 1),
			i + 1
		)
	end
	for i, x in { 6, 40, 74, 108 } do
		house(x, D + 34, 32, 22 + (i % 2) * 8, south, i + 2)
	end
	-- lamps on the curb, a tree, a hydrant, a parked car
	local lampY = 0.6
	local lamps = {}
	for _, x in { -14, W * 0.3, W + 18 } do
		table.insert(
			lamps,
			Decor.lamp(
				model,
				CFrame.lookAt(
					origin + Vector3.new(x, lampY, Bank.SidewalkZ + 0.9),
					origin + Vector3.new(x, lampY, -50)
				),
				if dark then 0 else 1.6
			)
		)
	end
	Decor.tree(model, origin + Vector3.new(W - 10, 0.6, -2.6), 0.9, rng)
	Decor.hydrant(model, origin + Vector3.new(-3, 0.6, -3.2))
	Decor.car(
		model,
		CFrame.lookAt(
			origin + Vector3.new(W + 12, 0.2, roadZ + 4.5),
			origin + Vector3.new(W + 13, 0.2, roadZ + 4.5)
		),
		Color3.fromRGB(90, 150, 220)
	)
	Decor.car(
		model,
		CFrame.lookAt(
			origin + Vector3.new(-30, 0.2, roadZ - 4.5),
			origin + Vector3.new(-31, 0.2, roadZ - 4.5)
		),
		Color3.fromRGB(235, 205, 90)
	)

	-- Floors ------------------------------------------------------------
	for _, room in Bank.Rooms do
		local w, d = room.x2 - room.x1, room.z2 - room.z1
		local f: FloorLook = FLOORS[room.id]
			or { material = Enum.Material.WoodPlanks, a = rgb(room.color), b = nil }
		local floor =
			part(Vector3.new(w, 0.3, d), at(room.x1 + w / 2, 0.15, room.z1 + d / 2), f.a, f.material)
		local b = f.b
		if b then
			-- checkerboard tiles on top
			local tile = 4
			for tx = 0, math.floor(w / tile) - 1 do
				for tz = 0, math.floor(d / tile) - 1 do
					if (tx + tz) % 2 == 0 then
						trim(
							Vector3.new(tile, 0.04, tile),
							at(room.x1 + tile * (tx + 0.5), 0.31, room.z1 + tile * (tz + 0.5)),
							b,
							f.material
						)
					end
				end
			end
		end
		if room.id == "Hallway" then
			for _, z in { room.z1 + 1.2, room.z2 - 1.2 } do
				trim(
					Vector3.new(w - 2, 0.04, 0.4),
					at(room.x1 + w / 2, 0.31, z),
					Color3.fromRGB(150, 140, 125)
				)
			end
		elseif room.id == "Storage" then
			trim(
				Vector3.new(0.5, 0.04, d - 4),
				at(prop("Rack").x2 + 2, 0.31, room.z1 + d / 2),
				Color3.fromRGB(240, 200, 50)
			)
		elseif room.id == "Office" then
			trim(
				Vector3.new(10, 0.04, 6),
				at(Bank.Keycard.x, 0.31, Bank.Keycard.z + 8),
				Color3.fromRGB(170, 70, 60),
				Enum.Material.Fabric
			)
		end
		if room.id == opts.waxRoom then
			floor.Material = Enum.Material.SmoothPlastic
			floor.Reflectance = 0.3
			floor.Color = f.a:Lerp(Color3.fromRGB(200, 230, 255), 0.35)
			-- a yellow A-frame sign
			local sx, sz = room.x1 + 12, room.z1 + 1.6
			for k = -1, 1, 2 do
				local panel = trim(
					Vector3.new(1.6, 2.6, 0.12),
					at(sx, 1.4, sz) * CFrame.Angles(math.rad(14 * k), 0, 0) * CFrame.new(0, 0, 0.35 * k),
					Color3.fromRGB(255, 210, 40)
				)
				if k < 0 then
					Decor.sign(
						panel,
						Enum.NormalId.Front,
						"WET\nFLOOR",
						Color3.fromRGB(30, 30, 30),
						Enum.Font.FredokaOne
					)
				end
			end
		end
		-- room light: warm lamps inside (off in the Blackout; the vault is cold white)
		if not dark then
			local holder = trim(
				Vector3.new(0.2, 0.2, 0.2),
				at(room.x1 + w / 2, H - 1, room.z1 + d / 2),
				Color3.new(1, 1, 1)
			)
			holder.Transparency = 1
			local light = Instance.new("PointLight")
			light.Range = math.max(w, d) * 0.75 + 6
			light.Brightness = 0.9
			light.Shadows = false
			light.Color = if room.id == "Vault"
				then Color3.fromRGB(200, 220, 255)
				else Color3.fromRGB(255, 215, 160)
			light.Parent = holder
		end
	end

	-- Walls (the same rectangles the server uses for sight lines; closed doors are drawn apart)
	local brick = Color3.fromRGB(225, 105, 85)
	local plaster = Color3.fromRGB(255, 245, 222)
	local wainscot = Color3.fromRGB(60, 175, 170)
	local cap = Color3.fromRGB(255, 205, 70)
	for _, w in baseGeo.walls do
		local sx, sz = w.x2 - w.x1, w.z2 - w.z1
		local cx, cz = w.x1 + sx / 2, w.z1 + sz / 2
		if isOuter(w) then
			part(Vector3.new(sx, H, sz), at(cx, H / 2, cz), brick, Enum.Material.Brick)
		else
			part(Vector3.new(sx, 2.6, sz), at(cx, 1.3, cz), wainscot, Enum.Material.Wood)
			part(
				Vector3.new(sx, H - 2.6, sz),
				at(cx, 2.6 + (H - 2.6) / 2, cz),
				plaster,
				Enum.Material.Plaster
			)
		end
		trim(Vector3.new(sx + 0.3, 0.35, sz + 0.3), at(cx, H + 0.17, cz), cap, Enum.Material.Concrete)
	end
	-- Door frames (a beam over each gap)
	for _, door in Bank.Doors do
		local along = if door.axis == "x"
			then Vector3.new(door.width + 1, 1, 1.3)
			else Vector3.new(1.3, 1, door.width + 1)
		trim(along, at(door.x, H - 0.5, door.z), Color3.fromRGB(90, 62, 45), Enum.Material.Wood)
		if door.kind == "Window" then
			trim(
				Vector3.new(1.4, 1.6, door.width + 0.6),
				at(door.x, 0.8, door.z),
				Color3.fromRGB(235, 230, 220)
			)
		end
	end

	-- The shop front: display windows, the sign and a little lamp over the door
	local cream = Color3.fromRGB(240, 232, 214)
	local function shopWindow(x1: number, x2: number, y: number, h: number, lit: boolean)
		local cx = (x1 + x2) / 2
		local face = origin + Vector3.new(cx, y, -0.5) -- the front wall's outer face
		Decor.shopfront(model, CFrame.lookAt(face, face - Vector3.new(0, 0, 1)), x2 - x1, h, lit, cream)
		trim(Vector3.new(x2 - x1 + 1.2, 0.35, 0.8), at(cx, y - h / 2 - 0.45, -0.95), cream)
	end
	shopWindow(3, front.x - 5, 3.9, 4, not dark)
	shopWindow(front.x + 5, shopRoom.x2 - 3, 3.9, 4, not dark)
	local ow = (officeRoom.x2 - officeRoom.x1) / 2
	for k = 0, 1 do
		local x1 = officeRoom.x1 + ow * k + 4
		shopWindow(x1, x1 + ow - 8, 4.4, 3, false)
	end
	local board = trim(
		Vector3.new(14, 1.7, 0.4),
		at(front.x, H - 0.2, -0.85),
		Color3.fromRGB(40, 150, 125),
		Enum.Material.Wood
	)
	Decor.sign(board, Enum.NormalId.Front, "PAWN SHOP", Color3.fromRGB(255, 225, 120), Enum.Font.LuckiestGuy)
	local doorLamp = trim(
		Vector3.new(1, 0.5, 1),
		at(front.x, H - 1.6, -1.2),
		Color3.fromRGB(255, 225, 170),
		Enum.Material.Neon
	)
	if not dark then
		local l = Instance.new("PointLight")
		l.Range = 14
		l.Brightness = 1.2
		l.Color = Color3.fromRGB(255, 210, 150)
		l.Parent = doorLamp
	end
	-- green EXIT signs glow by the doors (the only light in the Blackout)
	for _, e in { { front.x, 0.9 }, { 0.9, backDoor.z } } do
		local exit = trim(
			Vector3.new(1.8, 0.7, 0.3),
			at(e[1], H - 1.4, e[2]),
			Color3.fromRGB(60, 230, 110),
			Enum.Material.Neon
		)
		if e[1] < 2 then
			exit.CFrame = exit.CFrame * CFrame.Angles(0, math.pi / 2, 0)
		end
		local l = Instance.new("PointLight")
		l.Range = 10
		l.Brightness = if dark then 1.2 else 0.3
		l.Color = Color3.fromRGB(80, 255, 130)
		l.Parent = exit
	end

	-- Furniture: an invisible box collides, the looks don't --------------
	for _, prop in Bank.Props do
		local w, d = prop.x2 - prop.x1, prop.z2 - prop.z1
		local cx, cz = prop.x1 + w / 2, prop.z1 + d / 2
		local box = part(Vector3.new(w, prop.height, d), at(cx, prop.height / 2, cz), rgb(prop.color))
		box.Transparency = 1
		local wood = rgb(prop.color)
		local long = if w >= d then "x" else "z"
		local len = math.max(w, d)
		local function along(a: number, y: number, b: number): CFrame
			-- a = position along the long side (-len/2..len/2), b = across
			return if long == "x" then at(cx + a, y, cz + b) else at(cx + b, y, cz + a)
		end
		local function sized(l: number, h: number, t: number): Vector3
			return if long == "x" then Vector3.new(l, h, t) else Vector3.new(t, h, l)
		end
		local across = math.min(w, d)
		if prop.kind == "Counter" then
			trim(
				sized(len - 0.4, prop.height - 0.4, across - 0.4),
				along(0, (prop.height - 0.4) / 2, 0),
				wood:Lerp(Color3.new(0, 0, 0), 0.25),
				Enum.Material.Wood
			)
			trim(
				sized(len, 0.35, across),
				along(0, prop.height - 0.2, 0),
				Color3.fromRGB(170, 215, 225),
				Enum.Material.Glass
			).Transparency =
				0.3
			trim(
				sized(len + 0.2, 0.2, across + 0.2),
				along(0, prop.height - 0.45, 0),
				wood,
				Enum.Material.Wood
			)
			-- cash register
			trim(
				Vector3.new(1.6, 1, 1.2),
				along(len / 2 - 1.4, prop.height + 0.5, 0),
				Color3.fromRGB(60, 62, 70),
				Enum.Material.Metal
			)
			trim(
				Vector3.new(1.2, 0.5, 0.15),
				along(len / 2 - 1.4, prop.height + 1.1, -0.4),
				Color3.fromRGB(110, 255, 150),
				Enum.Material.Neon
			)
		elseif prop.kind == "Shelf" or prop.kind == "Rack" then
			local metal = prop.kind == "Rack"
			local mat = if metal then Enum.Material.Metal else Enum.Material.Wood
			local post = if metal then Color3.fromRGB(70, 75, 85) else wood:Lerp(Color3.new(0, 0, 0), 0.3)
			local n = math.floor(len / 5)
			for k = 0, n do
				trim(
					sized(0.3, prop.height, across),
					along(-len / 2 + 0.15 + (len - 0.3) * k / n, prop.height / 2, 0),
					post,
					mat
				)
			end
			local tiers = 3
			for t = 1, tiers do
				local y = prop.height * (t - 0.6) / tiers
				trim(sized(len, 0.2, across), along(0, y, 0), wood, mat)
				-- things on the shelf
				local a = -len / 2 + 0.8
				while a < len / 2 - 0.8 do
					local sz = rng:NextNumber(0.5, 1) * (if metal then 1.5 else 0.8)
					if rng:NextNumber() < 0.75 then
						trim(
							Vector3.new(math.min(sz, across - 0.1), sz, math.min(sz, across - 0.1)),
							along(a, y + 0.1 + sz / 2, 0),
							if metal
								then Color3.fromRGB(200, 160, 100)
									:Lerp(Color3.fromRGB(170, 130, 80), rng:NextNumber())
								else Color3.fromHSV(rng:NextNumber(), 0.55, 0.9),
							if metal then Enum.Material.Cardboard else Enum.Material.SmoothPlastic
						)
					end
					a += sz + 0.4
				end
			end
		elseif prop.kind == "Desk" then
			trim(Vector3.new(w, 0.3, d), at(cx, prop.height - 0.15, cz), wood, Enum.Material.Wood)
			for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				trim(
					Vector3.new(0.4, prop.height - 0.3, 0.4),
					at(cx + o[1] * (w / 2 - 0.4), (prop.height - 0.3) / 2, cz + o[2] * (d / 2 - 0.4)),
					wood:Lerp(Color3.new(0, 0, 0), 0.3),
					Enum.Material.Wood
				)
			end
			-- monitor facing Steve's chair (+z) and a desk lamp
			trim(
				Vector3.new(3, 2, 0.3),
				at(cx - 1.5, prop.height + 1.3, prop.z1 + 0.8),
				Color3.fromRGB(40, 42, 50)
			)
			trim(
				Vector3.new(2.6, 1.6, 0.1),
				at(cx - 1.5, prop.height + 1.3, prop.z1 + 0.98),
				Color3.fromRGB(90, 170, 255),
				Enum.Material.Neon
			)
			local lampHead = trim(
				Vector3.new(0.8, 0.5, 0.8),
				at(prop.x2 - 0.8, prop.height + 1.4, prop.z1 + 0.8),
				Color3.fromRGB(230, 90, 60)
			)
			trim(
				Vector3.new(0.2, 1.2, 0.2),
				at(prop.x2 - 0.8, prop.height + 0.6, prop.z1 + 0.8),
				Color3.fromRGB(60, 60, 65)
			)
			local l = Instance.new("PointLight")
			l.Range = 9
			l.Brightness = 1
			l.Color = Color3.fromRGB(255, 210, 150)
			l.Parent = lampHead
		elseif prop.kind == "Boxes" then
			-- the wall of deposit boxes
			trim(
				Vector3.new(w, prop.height, d),
				at(cx, prop.height / 2, cz),
				Color3.fromRGB(95, 100, 112),
				Enum.Material.Metal
			)
			local rows, cols = 4, math.floor(len / 2)
			for r = 1, rows do
				for k = 1, cols do
					trim(
						Vector3.new(0.15, prop.height / rows - 0.3, len / cols - 0.3),
						at(prop.x1 - 0.05, prop.height * (r - 0.5) / rows, prop.z1 + len * (k - 0.5) / cols),
						wood,
						Enum.Material.Metal
					)
				end
			end
		else
			box.Transparency = 0
		end
	end
	-- a plant in the office corner and a rug in the shop
	Decor.tree(model, origin + Vector3.new(W - 2.5, 0.1, 2.5), 0.35, rng)
	trim(Vector3.new(14, 0.05, 4), at(front.x, 0.33, 4.5), Color3.fromRGB(170, 60, 60), Enum.Material.Fabric)

	-- Locked doors: a slab in the gap that you bump into until it's picked open
	local doors: { [string]: Model } = {}
	for _, door in Bank.Doors do
		local hits = opts.locks[door.id]
		if hits then
			local d = Instance.new("Model")
			d.Name = "Door_" .. door.id
			local vault = door.id == Bank.VaultDoor
			local size = if door.axis == "x"
				then Vector3.new(door.width, H - 1, if vault then 1.2 else 0.6)
				else Vector3.new(if vault then 1.2 else 0.6, H - 1, door.width)
			local slab = Decor.part(
				d,
				size,
				at(door.x, (H - 1) / 2, door.z),
				if vault then Color3.fromRGB(160, 165, 178) else Color3.fromRGB(130, 85, 50),
				if vault then Enum.Material.DiamondPlate else Enum.Material.Wood
			)
			slab.Name = "Slab"
			slab.CanCollide = true
			local turn = CFrame.Angles(0, if door.axis == "x" then math.pi / 2 else 0, 0)
			if vault then
				local wheel = Decor.trim(
					d,
					Vector3.new(1.6, 3.4, 3.4),
					at(door.x, 3.6, door.z) * turn,
					Color3.fromRGB(235, 195, 70),
					Enum.Material.Metal
				)
				wheel.Shape = Enum.PartType.Cylinder
				for k = 0, 2 do
					Decor.trim(
						d,
						Vector3.new(1.7, 3.6, 0.3),
						at(door.x, 3.6, door.z) * turn * CFrame.Angles(k * math.pi / 3, 0, 0),
						Color3.fromRGB(200, 160, 50),
						Enum.Material.Metal
					)
				end
			else
				-- panels and a brass handle on both sides
				for _, side in { -1, 1 } do
					local off = if door.axis == "x"
						then Vector3.new(1.6, 0, side * 0.35)
						else Vector3.new(side * 0.35, 0, 1.6)
					local knob = Decor.trim(
						d,
						Vector3.new(0.4, 0.4, 0.4),
						CFrame.new(origin + Vector3.new(door.x, 3.4, door.z) + off),
						Color3.fromRGB(230, 190, 70),
						Enum.Material.Metal
					)
					knob.Shape = Enum.PartType.Ball
				end
			end
			tag(
				slab,
				string.format("🔒 %d", hits),
				H / 2 + 0.8,
				Color3.fromRGB(255, 225, 110),
				Vector2.new(3.2, 1.6),
				30
			)
			d.PrimaryPart = slab
			d.Parent = model
			doors[door.id] = d
		end
	end

	-- The keycard on Steve's desk
	local keycard: Model? = nil
	if opts.keycard then
		local k = Instance.new("Model")
		k.Name = "Keycard"
		local card = Decor.part(
			k,
			Vector3.new(1.2, 0.15, 0.8),
			at(Bank.Keycard.x, 2.95, Bank.Keycard.z),
			Color3.fromRGB(80, 220, 255),
			Enum.Material.Neon
		)
		card.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = 6
		light.Color = card.Color
		light.Parent = card
		tag(card, "🔑", 1.8, Color3.fromRGB(140, 235, 255), Vector2.new(1.6, 1.6), 30)
		k.PrimaryPart = card
		k.Parent = model
		keycard = k
	end

	-- Hiding spots: lockers, a big plant, cardboard boxes
	local hideSpots: { Model } = {}
	for i, h in Bank.HideSpots do
		local m = Instance.new("Model")
		m.Name = "Hide" .. i
		local base = at(h.x, 0, h.z) * CFrame.Angles(0, h.yaw, 0)
		local main: Part
		if h.kind == "Locker" then
			main = Decor.part(
				m,
				Vector3.new(3, 6.5, 2.4),
				base * CFrame.new(0, 3.25, 0),
				Color3.fromRGB(85, 125, 160),
				Enum.Material.Metal
			)
			for j = 0, 2 do
				Decor.trim(
					m,
					Vector3.new(2, 0.15, 0.1),
					base * CFrame.new(0, 5.4 - j * 0.35, 1.25),
					Color3.fromRGB(40, 50, 60)
				)
			end
			Decor.trim(
				m,
				Vector3.new(0.2, 1, 0.2),
				base * CFrame.new(1, 3.4, 1.25),
				Color3.fromRGB(220, 220, 225),
				Enum.Material.Metal
			)
		elseif h.kind == "Plant" then
			main = Decor.part(
				m,
				Vector3.new(2.4, 2, 2.4),
				base * CFrame.new(0, 1, 0),
				Color3.fromRGB(200, 100, 60),
				Enum.Material.SmoothPlastic
			)
			for j, o in { Vector3.new(0, 4, 0), Vector3.new(0.9, 3.2, 0.5), Vector3.new(-0.8, 3.4, -0.6) } do
				local leaf = Decor.trim(
					m,
					Vector3.one * (if j == 1 then 4.4 else 3),
					base * CFrame.new(o),
					Color3.fromRGB(70 + j * 12, 160, 70),
					Enum.Material.Grass
				)
				leaf.Shape = Enum.PartType.Ball
			end
		else
			main = Decor.part(
				m,
				Vector3.new(3.4, 3.4, 3.4),
				base * CFrame.new(0, 1.7, 0),
				Color3.fromRGB(205, 165, 105),
				Enum.Material.Cardboard
			)
			Decor.trim(
				m,
				Vector3.new(3.5, 0.2, 0.6),
				base * CFrame.new(0, 3.45, 0),
				Color3.fromRGB(175, 135, 85)
			)
			Decor.trim(
				m,
				Vector3.new(2.6, 2.6, 2.6),
				base * CFrame.new(0.6, 1.3, 2.6) * CFrame.Angles(0, 0.3, 0),
				Color3.fromRGB(195, 155, 95),
				Enum.Material.Cardboard
			)
		end
		main.Name = "Main"
		main.CanCollide = false
		tag(main, "HIDE", 4.4, Color3.fromRGB(200, 255, 200), Vector2.new(2.6, 1.1), 14).TextTransparency =
			0.2
		m.PrimaryPart = main
		m.Parent = model
		hideSpots[i] = m
	end

	-- The dumpster you land in when you're caught
	local dumpster = Instance.new("Model")
	dumpster.Name = "Dumpster"
	local bin = Decor.part(
		dumpster,
		Vector3.new(5, 3.6, 3.4),
		at(Bank.Dumpster.x, 2.1, Bank.Dumpster.z),
		Color3.fromRGB(55, 125, 80),
		Enum.Material.Metal
	)
	bin.Name = "Bin"
	bin.CanCollide = false
	local lid = Decor.trim(
		dumpster,
		Vector3.new(5.2, 0.4, 3.6),
		at(Bank.Dumpster.x, 4.1, Bank.Dumpster.z),
		Color3.fromRGB(35, 85, 55),
		Enum.Material.Metal
	)
	lid.Name = "Lid"
	for _, o in { -2, 2 } do
		local wheel = Decor.trim(
			dumpster,
			Vector3.new(0.4, 0.6, 0.6),
			at(Bank.Dumpster.x + o, 0.3, Bank.Dumpster.z - 1.2),
			Color3.fromRGB(30, 30, 35)
		)
		wheel.Shape = Enum.PartType.Cylinder
	end
	dumpster.PrimaryPart = bin
	dumpster.Parent = model

	-- Pizza on the shop counter (Pizza Night)
	local pizza: Model? = nil
	local function setPizza(visible: boolean)
		if pizza then
			pizza:Destroy()
			pizza = nil
		end
		if not visible then
			return
		end
		local pm = Instance.new("Model")
		pm.Name = "Pizza"
		Decor.trim(
			pm,
			Vector3.new(4, 0.3, 4),
			at(counterX, 3.35, counterZ),
			Color3.fromRGB(230, 200, 150),
			Enum.Material.Cardboard
		)
		local pie = Decor.trim(
			pm,
			Vector3.new(0.3, 3.4, 3.4),
			at(counterX, 3.6, counterZ) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(240, 170, 60)
		)
		pie.Shape = Enum.PartType.Cylinder
		for _, o in { { -0.7, -0.5 }, { 0.6, 0.4 }, { -0.2, 0.9 }, { 0.8, -0.8 } } do
			local pep = Decor.trim(
				pm,
				Vector3.new(0.35, 0.6, 0.6),
				at(counterX + o[1], 3.78, counterZ + o[2]) * CFrame.Angles(0, 0, math.pi / 2),
				Color3.fromRGB(200, 50, 40)
			)
			pep.Shape = Enum.PartType.Cylinder
		end
		pm.Parent = model
		pizza = pm
	end
	setPizza(opts.pizza)

	-- Police lights on the street (off until the police are coming)
	local sirens: { PointLight } = {}
	for i, x in { W * 0.1, W * 0.5, W * 0.9 } do
		local holder = trim(Vector3.new(0.4, 0.4, 0.4), at(x, 6, roadZ), Color3.new(0, 0, 0))
		holder.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range = 34
		light.Brightness = 0
		light.Shadows = false
		light.Color = if i % 2 == 0 then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(40, 90, 255)
		light.Parent = holder
		table.insert(sirens, light)
	end
	local policeOn = false

	-- The getaway van along the curb, cab towards +x, back doors open towards the start spot
	local van = VanModel.build(
		CFrame.lookAt(
			origin + Vector3.new(Bank.Van.x, 0.2, Bank.Van.z),
			origin + Vector3.new(Bank.Van.x + 1, 0.2, Bank.Van.z)
		),
		Color3.fromRGB(240, 120, 40),
		model,
		"HEIST",
		true
	)
	-- Loading spot marker behind the van
	local mark = trim(
		Vector3.new(0.1, 6, 6),
		at(Bank.VanBack.x - 1.5, 0.27, Bank.VanBack.z) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(255, 210, 60),
		Enum.Material.Neon
	)
	mark.Shape = Enum.PartType.Cylinder
	mark.Transparency = 0.6
	local _ = lamps

	model.Parent = workspace

	local items: { [number]: Model } = {}
	local locks = table.clone(opts.locks)
	local built: Built
	built = {
		model = model,
		origin = origin,
		geo = geo,
		items = items,
		doors = doors,
		hideSpots = hideSpots,
		van = van,
		dumpster = dumpster,
		keycard = keycard,
		pizza = pizza,
		openDoor = function(id: string)
			locks[id] = nil
			built.geo = BankGeo.withClosedDoors(baseGeo, closedList(locks))
			local d = doors[id]
			doors[id] = nil
			if d then
				-- swing up and away, then gone
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") then
						p.CanCollide = false
						local TweenService = game:GetService("TweenService")
						TweenService:Create(
							p,
							TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In),
							{ CFrame = p.CFrame + Vector3.new(0, Bank.WallHeight, 0), Transparency = 1 }
						):Play()
					end
				end
				task.delay(0.5, function()
					d:Destroy()
				end)
			end
		end,
		setKeycard = function(visible: boolean)
			local k = built.keycard
			if k and not visible then
				k:Destroy()
				built.keycard = nil
			end
		end,
		setPizza = function(visible: boolean)
			setPizza(visible)
			built.pizza = pizza
		end,
		setPolice = function(on: boolean)
			if on == policeOn then
				return
			end
			policeOn = on
			if not on then
				for _, l in sirens do
					l.Brightness = 0
				end
				return
			end
			task.spawn(function()
				local t = 0
				while policeOn and model.Parent do
					t += 1
					for i, l in sirens do
						l.Brightness = if (i + t) % 2 == 0 then 6 else 0.5
					end
					task.wait(0.25)
				end
			end)
		end,
		setItem = function(id: number, kind: string, value: number, x: number?, z: number?): Model?
			local existing = items[id]
			if existing then
				existing:Destroy()
			end
			if not x or not z then
				items[id] = nil
				return nil
			end
			local m = ItemModel.build(kind)
			m:PivotTo(at(x, 0.3, z))
			-- small tag: name, value and weight (only up close)
			local info = Loot.Kinds[kind]
			local tag = Instance.new("BillboardGui")
			tag.Name = "Tag"
			tag.Size = UDim2.fromScale(5.5, 1.6)
			tag.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
			tag.MaxDistance = Loot.ShowTagDistance
			tag.LightInfluence = 0
			tag.Parent = m.PrimaryPart
			local text = Instance.new("TextLabel")
			text.BackgroundTransparency = 1
			text.Size = UDim2.fromScale(1, 1)
			text.TextScaled = true
			text.Font = Enum.Font.FredokaOne
			text.TextColor3 = if info.glow then Color3.fromRGB(255, 225, 90) else Color3.new(1, 1, 1)
			text.Text =
				string.format("%s\n%s · %d🎒", info.name, Format.cash(value), Loot.Sizes[info.size].slots)
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 2
			stroke.Color = Color3.fromRGB(20, 20, 25)
			stroke.Parent = text
			text.Parent = tag
			m.Parent = model
			items[id] = m
			return m
		end,
		removeItem = function(id: number)
			local existing = items[id]
			if existing then
				existing:Destroy()
				items[id] = nil
			end
		end,
		destroy = function()
			policeOn = false
			model:Destroy()
		end,
	}
	return built
end

return BankRender
