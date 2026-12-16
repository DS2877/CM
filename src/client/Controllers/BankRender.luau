--!strict
-- Builds the pawn shop locally from Config/Bank (DESIGN.md §7: the server only has it as data).
-- Simple blocks: floors per room, low walls with door gaps, shelves, the street and the van.
-- M2: locked doors (they collide until opened), the keycard on Steve's desk, hiding spots, the
-- dumpster you land in, pizza on the counter, a waxed hallway and police lights.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bank = require(Shared.Config.Bank)
local Loot = require(Shared.Config.Loot)
local BankGeo = require(Shared.BankGeo)
local VanModel = require(Shared.VanModel)
local Format = require(Shared.Format)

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

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local baseGeo = BankGeo.new(Bank)

local function closedList(locks: { [string]: number }): { string }
	local out = {}
	for id in locks do
		table.insert(out, id)
	end
	return out
end

local function tag(parent: BasePart, text: string, offsetY: number, color: Color3, size: Vector2): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.LuckiestGuy
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(20, 15, 20)
	stroke.Parent = label
	label.Parent = gui
	return label
end

function BankRender.build(origin: Vector3, opts: Options): Built
	local model = Instance.new("Model")
	model.Name = "PawnShop"
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(origin + Vector3.new(x, y, z))
	end
	local geo = BankGeo.withClosedDoors(baseGeo, closedList(opts.locks))

	-- Street in front: road, sidewalk and a strip of grass around
	part(
		model,
		Vector3.new(130, 0.2, 18),
		at(36, 0.1, -12),
		Color3.fromRGB(60, 62, 70),
		Enum.Material.Asphalt
	)
	part(
		model,
		Vector3.new(130, 0.4, 3),
		at(36, 0.2, -1.5),
		Color3.fromRGB(200, 190, 175),
		Enum.Material.Concrete
	)
	part(
		model,
		Vector3.new(140, 0.1, 130),
		at(36, -0.05, 25),
		Color3.fromRGB(85, 130, 75),
		Enum.Material.Grass
	)

	-- Floors, one color per room, with a floating room name
	for _, room in Bank.Rooms do
		local w, d = room.x2 - room.x1, room.z2 - room.z1
		local floor = part(
			model,
			Vector3.new(w, 0.3, d),
			at(room.x1 + w / 2, 0.15, room.z1 + d / 2),
			rgb(room.color),
			if room.id == opts.waxRoom then Enum.Material.Glass else Enum.Material.WoodPlanks
		)
		floor.CanCollide = true
		if room.id == opts.waxRoom then
			floor.Reflectance = 0.35
			floor.Color = rgb(room.color):Lerp(Color3.fromRGB(200, 230, 255), 0.35)
			local sign = part(
				model,
				Vector3.new(1.2, 2.4, 0.3),
				at(room.x1 + 12, 1.2, room.z1 + 1.2),
				Color3.fromRGB(255, 220, 40)
			)
			sign.CanCollide = false
			tag(sign, "⚠️ WET FLOOR", 2.6, Color3.fromRGB(255, 225, 60), Vector2.new(120, 30))
		end
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.fromOffset(160, 36)
		tag.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
		tag.MaxDistance = 140
		tag.LightInfluence = 0
		tag.Parent = floor
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = room.label
		label.TextScaled = true
		label.Font = Enum.Font.LuckiestGuy
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextTransparency = 0.35
		label.Parent = tag
	end

	-- Walls (same rectangles the server uses for sight lines)
	local wallColor = Color3.fromRGB(225, 215, 195)
	for _, w in geo.walls do
		local sx, sz = w.x2 - w.x1, w.z2 - w.z1
		part(
			model,
			Vector3.new(sx, Bank.WallHeight, sz),
			at(w.x1 + sx / 2, Bank.WallHeight / 2, w.z1 + sz / 2),
			wallColor,
			Enum.Material.Plaster
		)
	end
	-- Door frames (a beam over each gap) and the office window frame
	for _, door in Bank.Doors do
		local along = if door.axis == "x"
			then Vector3.new(door.width + 1, 1, 1.4)
			else Vector3.new(1.4, 1, door.width + 1)
		local color = if door.kind == "Window"
			then Color3.fromRGB(150, 200, 230)
			else Color3.fromRGB(110, 75, 50)
		part(model, along, at(door.x, Bank.WallHeight - 0.5, door.z), color, Enum.Material.Wood)
	end

	-- Shelves, counter, desk
	for _, prop in Bank.Props do
		local w, d = prop.x2 - prop.x1, prop.z2 - prop.z1
		local p = part(
			model,
			Vector3.new(w, prop.height, d),
			at(prop.x1 + w / 2, prop.height / 2, prop.z1 + d / 2),
			rgb(prop.color),
			Enum.Material.Wood
		)
		p.CanCollide = true
	end

	-- Locked doors: a slab in the gap that you bump into until it's picked open
	local doors: { [string]: Model } = {}
	for _, door in Bank.Doors do
		local hits = opts.locks[door.id]
		if hits then
			local d = Instance.new("Model")
			d.Name = "Door_" .. door.id
			local vault = door.id == Bank.VaultDoor
			local size = if door.axis == "x"
				then Vector3.new(door.width, Bank.WallHeight - 1, 0.8)
				else Vector3.new(0.8, Bank.WallHeight - 1, door.width)
			local slab = part(
				d,
				size,
				at(door.x, (Bank.WallHeight - 1) / 2, door.z),
				if vault then Color3.fromRGB(150, 155, 170) else Color3.fromRGB(130, 85, 50),
				if vault then Enum.Material.DiamondPlate else Enum.Material.Wood
			)
			slab.Name = "Slab"
			slab.CanCollide = true
			if vault then
				local wheel = part(
					d,
					Vector3.new(0.4, 3, 3),
					at(door.x, 3.5, door.z) * CFrame.Angles(0, if door.axis == "x" then math.pi / 2 else 0, 0),
					Color3.fromRGB(230, 190, 60),
					Enum.Material.Metal
				)
				wheel.Shape = Enum.PartType.Cylinder
				wheel.CanCollide = false
			end
			tag(
				slab,
				string.format("🔒 %d", hits),
				Bank.WallHeight / 2 + 1,
				Color3.fromRGB(255, 220, 90),
				Vector2.new(70, 34)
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
		local card = part(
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
		tag(card, "🔑 KEYCARD", 2.2, Color3.fromRGB(140, 235, 255), Vector2.new(120, 30))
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
			main =
				part(m, Vector3.new(3, 6.5, 2.4), base * CFrame.new(0, 3.25, 0), Color3.fromRGB(90, 120, 150))
			main.Material = Enum.Material.Metal
			for j = 0, 2 do
				part(
					m,
					Vector3.new(2, 0.15, 0.1),
					base * CFrame.new(0, 5.4 - j * 0.35, 1.25),
					Color3.fromRGB(40, 50, 60)
				).CanCollide =
					false
			end
		elseif h.kind == "Plant" then
			main = part(m, Vector3.new(2.2, 2, 2.2), base * CFrame.new(0, 1, 0), Color3.fromRGB(190, 90, 50))
			local leaves = part(
				m,
				Vector3.new(4.5, 4.5, 4.5),
				base * CFrame.new(0, 4, 0),
				Color3.fromRGB(70, 160, 70),
				Enum.Material.Grass
			)
			leaves.Shape = Enum.PartType.Ball
			leaves.CanCollide = false
		else
			main = part(
				m,
				Vector3.new(3.4, 3.4, 3.4),
				base * CFrame.new(0, 1.7, 0),
				Color3.fromRGB(200, 160, 100)
			)
			main.Material = Enum.Material.Cardboard
			part(m, Vector3.new(3.5, 0.2, 0.6), base * CFrame.new(0, 3.45, 0), Color3.fromRGB(170, 130, 80)).CanCollide =
				false
		end
		main.Name = "Main"
		main.CanCollide = false
		tag(main, "HIDE", 4.6, Color3.fromRGB(190, 255, 190), Vector2.new(60, 24)).TextTransparency = 0.25
		m.PrimaryPart = main
		m.Parent = model
		hideSpots[i] = m
	end

	-- The dumpster you land in when you're caught
	local dumpster = Instance.new("Model")
	dumpster.Name = "Dumpster"
	local bin = part(
		dumpster,
		Vector3.new(5, 3.6, 3.4),
		at(Bank.Dumpster.x, 1.8, Bank.Dumpster.z),
		Color3.fromRGB(60, 130, 80),
		Enum.Material.Metal
	)
	bin.Name = "Bin"
	bin.CanCollide = false
	local lid = part(
		dumpster,
		Vector3.new(5.2, 0.4, 3.6),
		at(Bank.Dumpster.x, 3.8, Bank.Dumpster.z),
		Color3.fromRGB(40, 90, 55),
		Enum.Material.Metal
	)
	lid.Name = "Lid"
	lid.CanCollide = false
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
		local box = part(pm, Vector3.new(4, 0.3, 4), at(22, 3.35, 11.5), Color3.fromRGB(230, 200, 150))
		box.CanCollide = false
		local pie = part(
			pm,
			Vector3.new(0.3, 3.4, 3.4),
			at(22, 3.6, 11.5) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(240, 170, 60)
		)
		pie.Shape = Enum.PartType.Cylinder
		pie.CanCollide = false
		for _, o in { { -0.7, -0.5 }, { 0.6, 0.4 }, { -0.2, 0.9 }, { 0.8, -0.8 } } do
			local pep = part(
				pm,
				Vector3.new(0.35, 0.6, 0.6),
				at(22 + o[1], 3.78, 11.5 + o[2]) * CFrame.Angles(0, 0, math.pi / 2),
				Color3.fromRGB(200, 50, 40)
			)
			pep.Shape = Enum.PartType.Cylinder
			pep.CanCollide = false
		end
		tag(box, "🍕", 2.4, Color3.new(1, 1, 1), Vector2.new(40, 40))
		pm.Parent = model
		pizza = pm
	end
	setPizza(opts.pizza)

	-- Police lights on the street (off until the police are coming)
	local sirens: { PointLight } = {}
	for i, x in { 6, 38, 64 } do
		local holder = part(model, Vector3.new(0.4, 0.4, 0.4), at(x, 6, -7), Color3.new(0, 0, 0))
		holder.Transparency = 1
		holder.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = 34
		light.Brightness = 0
		light.Shadows = false
		light.Color = if i % 2 == 0 then Color3.fromRGB(255, 40, 40) else Color3.fromRGB(40, 90, 255)
		light.Parent = holder
		table.insert(sirens, light)
	end
	local policeOn = false

	-- Shop sign over the front door (its Front face looks down the street side, -z)
	local board = part(
		model,
		Vector3.new(26, 4, 0.6),
		at(22, Bank.WallHeight + 2.2, -0.8),
		Color3.fromRGB(40, 120, 90),
		Enum.Material.Wood
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.Parent = board
	local signText = Instance.new("TextLabel")
	signText.BackgroundTransparency = 1
	signText.Size = UDim2.fromScale(1, 1)
	signText.Text = "PAWN SHOP"
	signText.TextScaled = true
	signText.Font = Enum.Font.LuckiestGuy
	signText.TextColor3 = Color3.fromRGB(255, 230, 120)
	signText.Parent = gui

	-- The getaway van: back doors towards the shop
	local van = VanModel.build(at(Bank.Van.x, 0.2, Bank.Van.z), Color3.fromRGB(240, 120, 40), model, nil)
	-- Loading spot marker behind the van
	local mark = part(
		model,
		Vector3.new(0.2, 8, 8),
		at(Bank.VanBack.x, 0.45, Bank.VanBack.z + 1.5) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(255, 210, 60),
		Enum.Material.Neon
	)
	mark.Shape = Enum.PartType.Cylinder
	mark.Transparency = 0.55
	mark.CanCollide = false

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
			tag.Size = UDim2.fromOffset(120, 34)
			tag.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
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
