--!strict
-- Builds loot from Config/Loot part specs (blocks only). The model's pivot is the centre of its
-- base on the floor, so callers just PivotTo the spot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loot = require(ReplicatedStorage.Shared.Config.Loot)

local ItemModel = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- Full model for the floor (anchored, no collisions).
function ItemModel.build(kindId: string): Model
	local kind = Loot.Kinds[kindId]
	local model = Instance.new("Model")
	model.Name = kindId
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.Transparency = 1
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	for _, spec in kind.parts do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.Color = rgb(spec.color)
		p.Material = material(spec.material)
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local sx, sy, sz = spec.size[1], spec.size[2], spec.size[3]
		local off = spec.offset or { 0, 0, 0 }
		local center = CFrame.new(off[1], off[2] + sy / 2, off[3])
		if spec.shape == "Cylinder" then
			-- Roblox cylinders run along X: stand them up as discs/columns
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(sy, sx, sz)
			p.CFrame = center * CFrame.Angles(0, 0, math.pi / 2)
		elseif spec.shape == "Ball" then
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(sx, sy, sz)
			p.CFrame = center
		else
			p.Size = Vector3.new(sx, sy, sz)
			p.CFrame = center
		end
		p.Parent = model
	end
	if kind.glow then
		local light = Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.5
		light.Color = rgb(kind.parts[1].color)
		light.Parent = root
		local sparkle = Instance.new("Sparkles")
		sparkle.SparkleColor = rgb(kind.parts[1].color)
		sparkle.Parent = root
	end
	return model
end

-- Height and look of one block in the stack on your back.
function ItemModel.stackBlock(kindId: string): (Vector3, Color3, Enum.Material, boolean)
	local kind = Loot.Kinds[kindId]
	local slots = Loot.Sizes[kind.size].slots
	local first = kind.parts[1]
	local width = 1.6 + math.min(slots, 4) * 0.25
	return Vector3.new(width, slots * Loot.StackHeightPerSlot, 1.5),
		rgb(first.color),
		material(first.material),
		kind.glow == true
end

return ItemModel
