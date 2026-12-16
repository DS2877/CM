--!strict
-- Builds the pawn shop locally from Config/Bank (DESIGN.md §7: the server only has it as data).
-- Simple blocks: floors per room, low walls with door gaps, shelves, the street and the van.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bank = require(Shared.Config.Bank)
local Loot = require(Shared.Config.Loot)
local BankGeo = require(Shared.BankGeo)
local VanModel = require(Shared.VanModel)
local Format = require(Shared.Format)

local ItemModel = require(script.Parent.Parent.Util.ItemModel)

local BankRender = {}

export type Built = {
	model: Model,
	origin: Vector3,
	geo: any,
	items: { [number]: Model },
	setItem: (id: number, kind: string, value: number, x: number?, z: number?) -> Model?,
	removeItem: (id: number) -> (),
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

local geo = BankGeo.new(Bank)

function BankRender.build(origin: Vector3): Built
	local model = Instance.new("Model")
	model.Name = "PawnShop"
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(origin + Vector3.new(x, y, z))
	end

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
			Enum.Material.WoodPlanks
		)
		floor.CanCollide = true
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
	VanModel.build(at(Bank.Van.x, 0.2, Bank.Van.z), Color3.fromRGB(240, 120, 40), model, nil)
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
	local built: Built
	built = {
		model = model,
		origin = origin,
		geo = geo,
		items = items,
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
			model:Destroy()
		end,
	}
	return built
end

return BankRender
