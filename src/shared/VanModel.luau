--!strict
-- The getaway van, built from blocks. Used by the server (the van in the street) and the client
-- (the van outside the bank). Roblox-only (not used by Lune tests).
-- The van's back doors face +Z of `cf`; the cab faces -Z.

local VanModel = {}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	props: { [string]: any }?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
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

function VanModel.build(cf: CFrame, color: Color3, parent: Instance, label: string?): Model
	local model = Instance.new("Model")
	model.Name = "Van"
	local white = Color3.fromRGB(245, 240, 230)
	local dark = Color3.fromRGB(40, 40, 48)
	local body = part(model, "Body", Vector3.new(7, 5.5, 9), cf * CFrame.new(0, 3.75, 1.5), color)
	part(model, "Cab", Vector3.new(7, 4, 4), cf * CFrame.new(0, 3, -4.5), color)
	part(
		model,
		"Windshield",
		Vector3.new(6.2, 2, 0.3),
		cf * CFrame.new(0, 4, -6.4),
		Color3.fromRGB(150, 200, 230),
		{
			Material = Enum.Material.Glass,
			Transparency = 0.2,
		}
	)
	part(model, "Stripe", Vector3.new(7.1, 0.8, 9.1), cf * CFrame.new(0, 3.2, 1.5), white)
	part(model, "Bumper", Vector3.new(7.2, 0.8, 0.6), cf * CFrame.new(0, 1.2, 6.2), dark)
	-- open back doors, swung out to the sides
	part(model, "DoorL", Vector3.new(0.3, 5, 3.4), cf * CFrame.new(-3.7, 3.7, 7.6), color)
	part(model, "DoorR", Vector3.new(0.3, 5, 3.4), cf * CFrame.new(3.7, 3.7, 7.6), color)
	for _, x in { -3.2, 3.2 } do
		for _, z in { -4.5, 3.5 } do
			part(
				model,
				"Wheel",
				Vector3.new(1.2, 2.6, 2.6),
				cf * CFrame.new(x, 1.3, z) * CFrame.Angles(0, 0, 0),
				dark,
				{ Shape = Enum.PartType.Cylinder }
			)
		end
	end
	if label then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = body
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = label
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = white
		t.Rotation = 90
		t.Parent = gui
	end
	model.PrimaryPart = body
	model.Parent = parent
	return model
end

return VanModel
