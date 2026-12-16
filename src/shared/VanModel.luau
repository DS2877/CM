--!strict
-- The getaway van, built from blocks. Used by the server (the van in the street) and the client
-- (the van outside the bank). Roblox-only (not used by Lune tests).
-- The model's pivot is `cf` on the ground: the cab faces cf.LookVector (-Z), the back doors +Z.
-- It is 15 studs long (z -7.5 .. 7.5) and 7 wide.

local Decor = require(script.Parent.Decor)

local VanModel = {}

VanModel.Length = 15
VanModel.BackOffset = 7.5 -- from the pivot to the back doors

local DOOR_SIZE = Vector3.new(3.4, 5, 0.25)
local CLOSED: { [string]: CFrame } = {
	DoorL = CFrame.new(-1.75, 3.9, 7.55),
	DoorR = CFrame.new(1.75, 3.9, 7.55),
}
local OPEN: { [string]: CFrame } = {
	DoorL = CFrame.new(-3.65, 3.9, 9.25) * CFrame.Angles(0, math.pi / 2, 0),
	DoorR = CFrame.new(3.65, 3.9, 9.25) * CFrame.Angles(0, -math.pi / 2, 0),
}

function VanModel.build(cf: CFrame, color: Color3, parent: Instance, label: string?, open: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Van"
	local white = Color3.fromRGB(248, 244, 236)
	local dark = Color3.fromRGB(38, 40, 48)
	local glass = Color3.fromRGB(110, 150, 185)
	local chrome = Color3.fromRGB(205, 208, 215)

	local root = Decor.part(model, Vector3.new(0.2, 0.2, 0.2), cf, dark, nil, {
		Name = "Root",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	model.PrimaryPart = root
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end

	-- cargo box, cab and hood
	local body = Decor.part(model, Vector3.new(7, 5.6, 10), at(0, 4.2, 2.5), color)
	body.Name = "Body"
	Decor.part(model, Vector3.new(7, 4.2, 3.6), at(0, 3.5, -4.3), color).Name = "Cab"
	Decor.part(model, Vector3.new(7, 2.2, 1.6), at(0, 2.4, -6.7), color).Name = "Hood"
	-- the roof slopes down to the windshield
	local slope = Instance.new("WedgePart")
	slope.Anchored = true
	slope.Size = Vector3.new(7, 1.4, 3.6)
	slope.CFrame = at(0, 6.3, -4.3)
	slope.Color = color
	slope.Material = Enum.Material.SmoothPlastic
	slope.Parent = model
	Decor.trim(
		model,
		Vector3.new(6.2, 2.2, 0.2),
		at(0, 4.6, -6.15) * CFrame.Angles(math.rad(-20), 0, 0),
		glass,
		Enum.Material.Glass
	).Transparency =
		0.1
	for _, x in { -3.52, 3.52 } do
		Decor.trim(model, Vector3.new(0.1, 2, 2.6), at(x, 4.6, -4.4), glass, Enum.Material.Glass).Transparency =
			0.1
		-- white stripe along the side
		Decor.trim(model, Vector3.new(0.1, 1, 10), at(x, 3.4, 2.5), white)
		-- wheel arches + wheels with hubcaps
		for _, z in { -4.6, 4.4 } do
			Decor.trim(model, Vector3.new(0.12, 1.6, 3.4), at(x, 2.2, z), dark)
			local wheel = Decor.trim(model, Vector3.new(1.1, 2.8, 2.8), at(x * 0.93, 1.4, z), dark)
			wheel.Shape = Enum.PartType.Cylinder
			wheel.Name = "Wheel"
			local cap = Decor.trim(
				model,
				Vector3.new(1.16, 1.2, 1.2),
				at(x * 0.93, 1.4, z),
				chrome,
				Enum.Material.Metal
			)
			cap.Shape = Enum.PartType.Cylinder
		end
	end
	-- bumpers, lights and grille
	Decor.part(model, Vector3.new(7.3, 0.9, 0.6), at(0, 1.3, -7.5), chrome, Enum.Material.Metal)
	Decor.part(model, Vector3.new(7.3, 0.9, 0.6), at(0, 1.3, 7.75), dark)
	Decor.trim(model, Vector3.new(3, 1, 0.15), at(0, 2.5, -7.55), dark)
	for _, x in { -2.6, 2.6 } do
		local head = Decor.trim(
			model,
			Vector3.new(1.2, 0.8, 0.2),
			at(x, 2.6, -7.55),
			Color3.fromRGB(255, 248, 215),
			Enum.Material.Neon
		)
		head.Name = "Headlight"
		Decor.trim(
			model,
			Vector3.new(0.6, 1.2, 0.2),
			at(x * 1.27, 3, 7.6),
			Color3.fromRGB(230, 40, 40),
			Enum.Material.Neon
		)
	end
	-- roof rack
	Decor.trim(model, Vector3.new(6, 0.25, 8), at(0, 7.15, 2.5), dark, Enum.Material.Metal)

	-- back doors (open = swung out to the sides)
	for name, closed in CLOSED do
		local d = Decor.part(model, DOOR_SIZE, cf * (if open then OPEN[name] else closed), color)
		d.Name = name
		Decor.trim(
			d,
			Vector3.new(2.2, 1.6, 0.1),
			d.CFrame * CFrame.new(0, 1, 0.14),
			glass,
			Enum.Material.Glass
		).Parent =
			d
	end
	-- dark cargo space behind the doors
	Decor.trim(model, Vector3.new(6.4, 5, 0.1), at(0, 4.1, 7.45), Color3.fromRGB(25, 22, 28))

	if label then
		local roof = Decor.trim(model, Vector3.new(6.4, 0.1, 9), at(0, 7.02, 2.5), color)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = roof
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = label
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = white
		t.Rotation = 90
		t.Parent = gui
		for _, x in { -3.52, 3.52 } do
			local side = Decor.trim(model, Vector3.new(0.1, 1.8, 6), at(x, 5.5, 2.5), color)
			Decor.sign(
				side,
				if x < 0 then Enum.NormalId.Left else Enum.NormalId.Right,
				label,
				white,
				Enum.Font.LuckiestGuy,
				Color3.fromRGB(40, 25, 20)
			)
		end
	end
	model.Parent = parent
	return model
end

-- Swing the back doors open or shut (keeps the van wherever it is now).
function VanModel.setDoors(model: Model, open: boolean)
	local cf = model:GetPivot()
	for name, closed in CLOSED do
		local d = model:FindFirstChild(name)
		if d and d:IsA("BasePart") then
			local want = cf * (if open then OPEN[name] else closed)
			local glassPane = d:FindFirstChildWhichIsA("BasePart")
			d.CFrame = want
			if glassPane then
				glassPane.CFrame = want * CFrame.new(0, 1, 0.14)
			end
		end
	end
end

return VanModel
