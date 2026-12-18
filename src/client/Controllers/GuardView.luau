--!strict
-- Draws the guards from the server's 10 Hz snapshots, smoothed: a blocky guard, the vision cone
-- on the floor (clipped by walls; yellow -> orange -> red) and "?" / "!" above the head.
-- M2: Steve asleep (💤), Ron seated, eating guards (🍕), the hallway camera and its sweeping
-- cone, flashlights in the Blackout, and footstep rings at the screen edge for guards you can't
-- see (DESIGN.md §6 "Utan ljud").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GuardsConfig = require(Shared.Config.Guards)
local HeistConfig = require(Shared.Config.Heist)
local Bank = require(Shared.Config.Bank)
local BankGeo = require(Shared.BankGeo)
local HeistRules = require(Shared.HeistRules)

local GuardView = {}

local SEGMENTS = 8
local CONE_Y = 0.35
local TICK = 1 / HeistConfig.TickRate

type Snap = { x: number, z: number, yaw: number, state: string, meter: number, range: number }

type View = {
	model: Model,
	wedges: { WedgePart },
	from: Snap?,
	to: Snap?,
	recv: number,
	mark: TextLabel,
	fill: Frame,
	brain: TextLabel,
	scale: number,
	ring: Frame, -- footstep ring at the screen edge
	stepClock: number,
	lastX: number,
	lastZ: number,
}

type CamView = {
	x: number,
	z: number,
	wedges: { WedgePart },
	fromYaw: number?,
	toYaw: number?,
	meter: number,
	cooling: boolean,
	blind: boolean,
	recv: number,
	lens: Part,
}

export type Options = {
	viewMul: number, -- the night's view multiplier (Blackout 0.7)
	dark: boolean, -- Blackout: guards carry flashlights
}

export type Handle = {
	update: (snaps: { { any } }, cams: { { any } }?) -> (),
	render: () -> (),
	positionOf: (id: string) -> Vector3?,
	setXray: (on: boolean) -> (), -- Mimmi: guards glow through walls
	say: (id: string, text: string, seconds: number) -> (), -- a speech bubble over a guard (Frank)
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

local function buildGuard(def: any, parent: Instance, blackout: boolean): (Model, TextLabel, Frame, TextLabel)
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
	if def.id == "Frank" then
		-- Frank the Hot Dog Baron: a tall chef's hat with a hot dog on top, a big mustache and
		-- a white apron instead of the guard cap and badge
		local white = Color3.fromRGB(255, 255, 255)
		for _, entry in parts do
			local p = entry[1]
			if p.Name == "Cap" then
				p.Size = Vector3.new(1.6, 1.5, 1.6)
				p.Color = white
				entry[2] = CFrame.new(0, 7.0, 0)
			elseif p.Name == "Brim" then
				p.Name = "HatDog"
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(2, 0.5, 0.5)
				p.Color = Color3.fromRGB(225, 80, 60)
				entry[2] = CFrame.new(0, 8.0, 0)
			elseif p.Name == "Badge" then
				p.Name = "Apron"
				p.Size = Vector3.new(2, 2.2, 0.1)
				p.Color = white
				entry[2] = CFrame.new(0, 3.1, -1.05)
			end
		end
		table.insert(parts, {
			block(model, "Mustache", Vector3.new(1.3, 0.3, 0.25), Color3.fromRGB(60, 35, 25)),
			CFrame.new(0, 5.15, -0.8),
		})
	end
	local scale = def.scale or 1
	for _, entry in parts do
		local p = entry[1]
		local cf = entry[2]
		p.Size *= scale
		p.CFrame = CFrame.new(cf.Position * scale) * cf.Rotation
	end
	local head = model:FindFirstChild("Head") :: Part
	if blackout then
		local torch = Instance.new("SpotLight")
		torch.Range = GuardsConfig.ViewRange
		torch.Angle = GuardsConfig.ViewAngle
		torch.Brightness = 3
		torch.Color = Color3.fromRGB(255, 240, 190)
		torch.Face = Enum.NormalId.Front
		torch.Parent = head
	end

	-- marks over the head are sized in studs, so they stay in proportion with the guard
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(3.2, 4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6 * scale, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Parent = head
	local mark = Instance.new("TextLabel")
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromScale(1, 0.62)
	mark.Font = Enum.Font.LuckiestGuy
	mark.TextScaled = true
	mark.Text = ""
	mark.TextColor3 = Color3.fromRGB(255, 220, 60)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(30, 20, 10)
	stroke.Parent = mark
	mark.Parent = gui
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromScale(0.15, 0.66)
	bar.Size = UDim2.fromScale(0.7, 0.09)
	bar.BackgroundColor3 = Color3.fromRGB(30, 25, 30)
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.Parent = gui
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0.5, 0)
	barCorner.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 160, 40)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local brain = Instance.new("TextLabel")
	brain.BackgroundTransparency = 0.3
	brain.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	brain.Position = UDim2.fromScale(-0.5, 0.8)
	brain.Size = UDim2.fromScale(2, 0.16)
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

-- Cones are flat paint on the floor; only in the Blackout do they glow (Neon blooms otherwise).
local function newWedges(folder: Instance, glow: boolean): { WedgePart }
	local wedges = {}
	for _ = 1, SEGMENTS * 2 do
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CastShadow = false
		w.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		w.Transparency = 1
		w.Parent = folder
		table.insert(wedges, w)
	end
	return wedges
end

-- Fill a cone of `range` studs and `half` radians each side, clipped by the walls in `geo`.
local function drawCone(
	wedges: { WedgePart },
	origin: Vector3,
	geo: any,
	x: number,
	z: number,
	yaw: number,
	half: number,
	range: number,
	color: Color3,
	transparency: number
)
	if range <= 0.05 then
		for _, w in wedges do
			w.Transparency = 1
		end
		return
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
		local w0, w1 = wedges[i * 2 - 1], wedges[i * 2]
		w0.Color, w1.Color = color, color
		w0.Transparency, w1.Transparency = transparency, transparency
		triangle(apex, points[i], points[i + 1], w0, w1)
	end
end

local function buildCamera(cam: any, origin: Vector3, parent: Instance): Part
	local body = block(parent, "Camera", Vector3.new(1.4, 1.2, 2.2), Color3.fromRGB(60, 60, 70))
	body.CFrame = CFrame.new(origin + Vector3.new(cam.x, Bank.WallHeight - 1, cam.z))
	local lens =
		block(parent, "Lens", Vector3.new(0.8, 0.8, 0.3), Color3.fromRGB(255, 60, 60), Enum.PartType.Ball)
	lens.Material = Enum.Material.Neon
	lens.CFrame = body.CFrame
	local pole = block(parent, "Pole", Vector3.new(0.3, 1.5, 0.3), Color3.fromRGB(40, 40, 45))
	pole.CFrame = body.CFrame + Vector3.new(0, 1.2, 0)
	return lens
end

function GuardView.create(
	defs: { any },
	camDefs: { any },
	origin: Vector3,
	getGeo: () -> any,
	parent: Instance,
	opts: Options
): Handle
	local views: { [string]: View } = {}
	local folder = Instance.new("Folder")
	folder.Name = "Guards"
	folder.Parent = parent
	local player = Players.LocalPlayer

	-- Footstep rings for guards off screen
	local edgeGui = Instance.new("ScreenGui")
	edgeGui.Name = "GuardSteps"
	edgeGui.IgnoreGuiInset = true
	edgeGui.ResetOnSpawn = false
	edgeGui.DisplayOrder = 2
	edgeGui.Parent = player:WaitForChild("PlayerGui")

	for _, def in defs do
		local model, mark, fill, brain = buildGuard(def, folder, opts.dark)
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Size = UDim2.fromOffset(26, 26)
		ring.BackgroundTransparency = 1
		ring.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = rgb(def.color):Lerp(Color3.new(1, 1, 1), 0.3)
		stroke.Parent = ring
		ring.Parent = edgeGui
		views[def.id] = {
			model = model,
			wedges = newWedges(folder, opts.dark),
			from = nil,
			to = nil,
			recv = 0,
			mark = mark,
			fill = fill,
			brain = brain,
			scale = def.scale or 1,
			ring = ring,
			stepClock = 0,
			lastX = 0,
			lastZ = 0,
		}
	end

	local camViews: { [string]: CamView } = {}
	for _, cam in camDefs do
		camViews[cam.id] = {
			x = cam.x :: number,
			z = cam.z :: number,
			wedges = newWedges(folder, opts.dark),
			fromYaw = nil,
			toYaw = nil,
			meter = 0,
			cooling = false,
			blind = false,
			recv = 0,
			lens = buildCamera(cam, origin, folder),
		}
	end

	local handle: Handle = {
		update = function(snaps, cams)
			local now = os.clock()
			for _, s in snaps do
				local v = views[s[1]]
				if v then
					local snap: Snap = {
						x = s[2],
						z = s[3],
						yaw = s[4],
						state = s[5],
						meter = s[6],
						range = s[7] or GuardsConfig.ViewRange,
					}
					v.from = v.to or snap
					v.to = snap
					v.recv = now
				end
			end
			for _, c in cams or {} do
				local cv = camViews[c[1]]
				if cv then
					cv.fromYaw = cv.toYaw or c[2]
					cv.toYaw = c[2]
					cv.meter = c[3]
					cv.cooling = c[4] == 1
					cv.blind = c[5] == 1
					cv.recv = now
				end
			end
		end,
		say = function(id: string, text: string, seconds: number)
			local v = views[id]
			local head = v and v.model:FindFirstChild("Head")
			if not v or not head then
				return
			end
			local old = head:FindFirstChild("Say")
			if old then
				old:Destroy()
			end
			local gui = Instance.new("BillboardGui")
			gui.Name = "Say"
			gui.Size = UDim2.fromOffset(260, 64)
			gui.StudsOffsetWorldSpace = Vector3.new(0, 5.5 * v.scale, 0)
			gui.AlwaysOnTop = true
			gui.LightInfluence = 0
			local bubble = Instance.new("TextLabel")
			bubble.AnchorPoint = Vector2.new(0.5, 0.5)
			bubble.Position = UDim2.fromScale(0.5, 0.5)
			bubble.Size = UDim2.fromScale(1, 1)
			bubble.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			bubble.Font = Enum.Font.FredokaOne
			bubble.TextScaled = true
			bubble.TextColor3 = Color3.fromRGB(200, 40, 30)
			bubble.Text = text
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 18)
			corner.Parent = bubble
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 3
			stroke.Color = Color3.fromRGB(40, 30, 30)
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = bubble
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.PaddingRight = UDim.new(0, 10)
			pad.PaddingTop = UDim.new(0, 6)
			pad.PaddingBottom = UDim.new(0, 6)
			pad.Parent = bubble
			bubble.Parent = gui
			gui.Parent = head
			task.delay(seconds, function()
				gui:Destroy()
			end)
		end,
		setXray = function(on: boolean)
			for id, v in views do
				local old = v.model:FindFirstChild("Xray")
				if old then
					old:Destroy()
				end
				if on then
					local def = nil
					for _, d in defs do
						if d.id == id then
							def = d
						end
					end
					local color = if def then rgb(def.color) else Color3.new(1, 1, 1)
					local hl = Instance.new("Highlight")
					hl.Name = "Xray"
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillColor = color:Lerp(Color3.new(1, 1, 1), 0.3)
					hl.FillTransparency = 0.65
					hl.OutlineColor = Color3.fromRGB(255, 255, 255)
					hl.OutlineTransparency = 0.1
					hl.Adornee = v.model
					hl.Parent = v.model
				end
			end
		end,
		positionOf = function(id: string): Vector3?
			local v = views[id]
			local to = v and v.to
			if to then
				return origin + Vector3.new(to.x, 0, to.z)
			end
			return nil
		end,
		render = function()
			local now = os.clock()
			local geo = getGeo()
			local slotsAttr = player:GetAttribute("StackSlots")
			local slots = if typeof(slotsAttr) == "number" then slotsAttr else 0
			local detect = HeistRules.detectMultiplier(HeistConfig, slots) * opts.viewMul
			local half = math.rad(GuardsConfig.ViewAngle) / 2
			local showBrain = player:GetAttribute("ShowBrain") == true
			local camera = workspace.CurrentCamera
			local screen = if camera then camera.ViewportSize else Vector2.new(1, 1)
			for _, v in views do
				local from, to = v.from, v.to
				if from and to then
					local t = math.clamp((now - v.recv) / TICK, 0, 1)
					local x = from.x + (to.x - from.x) * t
					local z = from.z + (to.z - from.z) * t
					local yaw = lerpAngle(from.yaw, to.yaw, t)
					local state = to.state
					local sitting = state == "Sleep" or state == "Seated" or state == "Eat"
					local pos = origin + Vector3.new(x, if sitting then -0.9 * v.scale else 0.3, z)
					v.model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(math.sin(yaw), 0, math.cos(yaw))))

					-- Footsteps: a ring at the screen edge when he walks off screen
					local moved = math.sqrt((x - v.lastX) ^ 2 + (z - v.lastZ) ^ 2)
					v.lastX, v.lastZ = x, z
					v.stepClock += moved
					if camera then
						local sp, onScreen = camera:WorldToViewportPoint(pos + Vector3.new(0, 3, 0))
						local inView = onScreen
							and sp.X >= 0
							and sp.X <= screen.X
							and sp.Y >= 0
							and sp.Y <= screen.Y
						if inView or moved < 0.01 then
							v.ring.Visible = false
						else
							local cx, cy = screen.X / 2, screen.Y / 2
							local dx, dy = sp.X - cx, sp.Y - cy
							if sp.Z < 0 then
								dx, dy = -dx, -dy
							end
							local k = math.min(
								(cx - 30) / math.max(math.abs(dx), 1e-3),
								(cy - 30) / math.max(math.abs(dy), 1e-3)
							)
							v.ring.Position = UDim2.fromOffset(cx + dx * k, cy + dy * k)
							-- one pulse per step (~2.5 studs)
							local phase = (v.stepClock / 2.5) % 1
							v.ring.Size = UDim2.fromOffset(14 + phase * 26, 14 + phase * 26)
							local ringStroke = v.ring:FindFirstChildOfClass("UIStroke")
							if ringStroke then
								ringStroke.Transparency = phase
							end
							v.ring.Visible = true
						end
					end

					-- "?" fills while suspicious, "!" while chasing
					local bar = v.fill.Parent :: Frame
					bar.Visible = state == "Suspicious"
					v.fill.Size = UDim2.fromScale(to.meter, 1)
					v.mark.TextTransparency = 0
					v.mark.Size = UDim2.fromScale(1, 0.62)
					v.mark.Position = UDim2.fromScale(0, 0)
					if state == "Chase" then
						v.mark.Text = "!"
						v.mark.TextColor3 = Color3.fromRGB(255, 60, 60)
					elseif state == "Suspicious" or state == "Investigate" or state == "Search" then
						v.mark.Text = "?"
						v.mark.TextColor3 = Color3.fromRGB(255, 220, 60)
					elseif state == "Rescue" then
						v.mark.Text = "!?"
						v.mark.TextColor3 = Color3.fromRGB(120, 220, 255)
					elseif state == "Sleep" then
						v.mark.Text = if math.floor(now * 1.5) % 2 == 0 then "z" else "zz"
						v.mark.TextColor3 = Color3.fromRGB(200, 220, 255)
						v.mark.TextTransparency = 0.3
						v.mark.Size = UDim2.fromScale(0.55, 0.35)
						v.mark.Position = UDim2.fromScale(0.45, 0.2)
					elseif state == "Eat" then
						v.mark.Text = "🍕"
					elseif state == "Seated" then
						v.mark.Text = "📺"
					else
						v.mark.Text = ""
					end
					v.brain.Visible = showBrain
					if showBrain then
						v.brain.Text = string.format("%s %.0f%%", state, to.meter * 100)
					end

					-- Vision cone, clipped by walls (and closed doors)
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
					elseif sitting then
						transparency = 0.8
					end
					-- flat paint needs a little more colour than glowing Neon to read as well
					if not opts.dark then
						transparency -= 0.12
					end
					drawCone(v.wedges, origin, geo, x, z, yaw, half, to.range * detect, color, transparency)
				end
			end

			-- The camera: a narrow red-white cone that sweeps; turns red as it "sees" you
			local camHalf = math.rad(GuardsConfig.Camera.ViewAngle) / 2
			for _, cv in camViews do
				local a, b = cv.fromYaw, cv.toYaw
				if a and b then
					local t = math.clamp((now - cv.recv) / TICK, 0, 1)
					local yaw = lerpAngle(a, b, t)
					local color = Color3.fromRGB(255, 200, 200):Lerp(Color3.fromRGB(255, 40, 40), cv.meter)
					local range = if cv.blind then 0 else GuardsConfig.Camera.ViewRange * detect
					drawCone(
						cv.wedges,
						origin,
						geo,
						cv.x,
						cv.z,
						yaw,
						camHalf,
						range,
						color,
						if cv.cooling then 0.85 else 0.6
					)
					local lensPos = cv.lens.Position
					cv.lens.CFrame =
						CFrame.lookAt(lensPos, lensPos + Vector3.new(math.sin(yaw), -0.35, math.cos(yaw)))
					cv.lens.Color = if cv.cooling
						then Color3.fromRGB(80, 200, 80)
						else Color3.fromRGB(255, 60, 60)
				end
			end
		end,
		destroy = function()
			folder:Destroy()
			edgeGui:Destroy()
		end,
	}
	return handle
end

return GuardView
