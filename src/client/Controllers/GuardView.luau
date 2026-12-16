--!strict
-- Draws the guards from the server's 10 Hz snapshots, smoothed: a blocky guard, the vision cone
-- on the floor (clipped by walls; yellow -> orange -> red) and "?" / "!" above the head.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GuardsConfig = require(Shared.Config.Guards)
local HeistConfig = require(Shared.Config.Heist)
local BankGeo = require(Shared.BankGeo)
local HeistRules = require(Shared.HeistRules)

local GuardView = {}

local SEGMENTS = 8
local CONE_Y = 0.35
local TICK = 1 / HeistConfig.TickRate

type Snap = { x: number, z: number, yaw: number, state: string, meter: number }

type View = {
	model: Model,
	wedges: { WedgePart },
	from: Snap?,
	to: Snap?,
	recv: number,
	mark: TextLabel,
	fill: Frame,
	brain: TextLabel,
}

export type Handle = {
	update: (snaps: { { any } }) -> (),
	render: () -> (),
	destroy: () -> (),
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function buildGuard(def: any, parent: Instance): (Model, TextLabel, Frame, TextLabel)
	local model = Instance.new("Model")
	model.Name = "Guard_" .. def.id
	local uniform = rgb(def.color)
	local dark = Color3.fromRGB(35, 40, 60)
	local skin = Color3.fromRGB(240, 195, 150)
	local root = block(model, "Root", Vector3.new(0.2, 0.2, 0.2), dark)
	root.Transparency = 1
	root.CFrame = CFrame.new()
	model.PrimaryPart = root
	local parts = {
		{ block(model, "LegL", Vector3.new(0.9, 2.2, 1), dark), CFrame.new(-0.55, 1.1, 0) },
		{ block(model, "LegR", Vector3.new(0.9, 2.2, 1), dark), CFrame.new(0.55, 1.1, 0) },
		{ block(model, "Body", Vector3.new(2.4, 2.6, 1.5), uniform), CFrame.new(0, 3.5, 0) },
		{
			block(model, "Belly", Vector3.new(2.2, 1.4, 0.4), uniform:Lerp(Color3.new(1, 1, 1), 0.15)),
			CFrame.new(0, 3.2, -0.8),
		},
		{ block(model, "Head", Vector3.new(1.5, 1.5, 1.5), skin), CFrame.new(0, 5.55, 0) },
		{
			block(
				model,
				"Nose",
				Vector3.new(0.4, 0.4, 0.4),
				Color3.fromRGB(230, 150, 120),
				Enum.PartType.Ball
			),
			CFrame.new(0, 5.5, -0.8),
		},
		{ block(model, "Cap", Vector3.new(1.7, 0.6, 1.7), dark), CFrame.new(0, 6.55, 0) },
		{ block(model, "Brim", Vector3.new(1.7, 0.2, 0.8), dark), CFrame.new(0, 6.3, -1.1) },
		{
			block(model, "Badge", Vector3.new(0.5, 0.5, 0.1), Color3.fromRGB(255, 210, 60)),
			CFrame.new(-0.6, 4.1, -0.8),
		},
	}
	for _, entry in parts do
		entry[1].CFrame = entry[2]
	end
	local head = model:FindFirstChild("Head") :: Part

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(70, 90)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Parent = head
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.new(1, 0, 0, 60)
	mark.Font = Enum.Font.LuckiestGuy
	mark.TextScaled = true
	mark.Text = ""
	mark.TextColor3 = Color3.fromRGB(255, 220, 60)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(30, 20, 10)
	stroke.Parent = mark
	mark.Parent = gui
	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0.15, 0, 0, 64)
	bar.Size = UDim2.new(0.7, 0, 0, 10)
	bar.BackgroundColor3 = Color3.fromRGB(30, 25, 30)
	bar.Visible = false
	bar.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 160, 40)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local brain = Instance.new("TextLabel")
	brain.BackgroundTransparency = 0.3
	brain.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	brain.Position = UDim2.new(-0.5, 0, 0, 76)
	brain.Size = UDim2.new(2, 0, 0, 16)
	brain.Font = Enum.Font.GothamBold
	brain.TextScaled = true
	brain.TextColor3 = Color3.new(1, 1, 1)
	brain.Visible = false
	brain.Parent = gui

	model.Parent = parent
	return model, mark, fill, brain
end

-- Two wedges make one flat triangle (a, b, c) on the floor.
local function triangle(a: Vector3, b: Vector3, c: Vector3, w0: WedgePart, w1: WedgePart)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
		w0.Transparency, w1.Transparency = 1, 1
		return
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w0.Size = Vector3.new(0.05, height, math.abs(ab:Dot(back)))
	w0.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w1.Size = Vector3.new(0.05, height, math.abs(ac:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
end

local function lerpAngle(a: number, b: number, t: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

function GuardView.create(defs: { any }, origin: Vector3, geo: any, parent: Instance): Handle
	local views: { [string]: View } = {}
	local folder = Instance.new("Folder")
	folder.Name = "Guards"
	folder.Parent = parent
	for _, def in defs do
		local model, mark, fill, brain = buildGuard(def, folder)
		local wedges = {}
		for _ = 1, SEGMENTS * 2 do
			local w = Instance.new("WedgePart")
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = false
			w.CastShadow = false
			w.Material = Enum.Material.Neon
			w.Transparency = 1
			w.Parent = folder
			table.insert(wedges, w)
		end
		views[def.id] = {
			model = model,
			wedges = wedges,
			from = nil,
			to = nil,
			recv = 0,
			mark = mark,
			fill = fill,
			brain = brain,
		}
	end

	local player = Players.LocalPlayer
	local handle: Handle = {
		update = function(snaps)
			local now = os.clock()
			for _, s in snaps do
				local v = views[s[1]]
				if v then
					local snap: Snap = { x = s[2], z = s[3], yaw = s[4], state = s[5], meter = s[6] }
					v.from = v.to or snap
					v.to = snap
					v.recv = now
				end
			end
		end,
		render = function()
			local now = os.clock()
			local slotsAttr = player:GetAttribute("StackSlots")
			local slots = if typeof(slotsAttr) == "number" then slotsAttr else 0
			local range = GuardsConfig.ViewRange * HeistRules.detectMultiplier(HeistConfig, slots)
			local half = math.rad(GuardsConfig.ViewAngle) / 2
			local showBrain = player:GetAttribute("ShowBrain") == true
			for _, v in views do
				local from, to = v.from, v.to
				if from and to then
					local t = math.clamp((now - v.recv) / TICK, 0, 1)
					local x = from.x + (to.x - from.x) * t
					local z = from.z + (to.z - from.z) * t
					local yaw = lerpAngle(from.yaw, to.yaw, t)
					local pos = origin + Vector3.new(x, 0.3, z)
					v.model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(math.sin(yaw), 0, math.cos(yaw))))

					-- "?" fills while suspicious, "!" while chasing
					local state = to.state
					local bar = v.fill.Parent :: Frame
					bar.Visible = state == "Suspicious"
					v.fill.Size = UDim2.fromScale(to.meter, 1)
					if state == "Chase" then
						v.mark.Text = "!"
						v.mark.TextColor3 = Color3.fromRGB(255, 60, 60)
					elseif state == "Suspicious" or state == "Investigate" or state == "Search" then
						v.mark.Text = "?"
						v.mark.TextColor3 = Color3.fromRGB(255, 220, 60)
					elseif state == "Rescue" then
						v.mark.Text = "!?"
						v.mark.TextColor3 = Color3.fromRGB(120, 220, 255)
					else
						v.mark.Text = ""
					end
					v.brain.Visible = showBrain
					if showBrain then
						v.brain.Text = string.format("%s %.0f%%", state, to.meter * 100)
					end

					-- Vision cone, clipped by walls
					local color = Color3.fromRGB(255, 240, 150)
					local transparency = 0.7
					if state == "Suspicious" then
						color = Color3.fromRGB(255, 150, 40):Lerp(Color3.fromRGB(255, 240, 150), 1 - to.meter)
						transparency = 0.55
					elseif state == "Chase" then
						color = Color3.fromRGB(255, 50, 50)
						transparency = 0.5
					elseif state == "Rescue" then
						color = Color3.fromRGB(140, 220, 255)
					end
					local apex = origin + Vector3.new(x, CONE_Y, z)
					local points = {}
					for i = 0, SEGMENTS do
						local a = yaw - half + (2 * half) * i / SEGMENTS
						local ex, ez = x + math.sin(a) * range, z + math.cos(a) * range
						local f = BankGeo.clearFraction(geo, x, z, ex, ez)
						table.insert(points, origin + Vector3.new(x + (ex - x) * f, CONE_Y, z + (ez - z) * f))
					end
					for i = 1, SEGMENTS do
						local w0, w1 = v.wedges[i * 2 - 1], v.wedges[i * 2]
						w0.Color, w1.Color = color, color
						w0.Transparency, w1.Transparency = transparency, transparency
						triangle(apex, points[i], points[i + 1], w0, w1)
					end
				end
			end
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
	return handle
end

return GuardView
