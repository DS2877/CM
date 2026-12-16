--!strict
-- The heist's feel (DESIGN.md §6 "Känslan"), all purely visual and client-side:
-- loot hopping onto your stack, loot flying into the van while it sinks on its springs, smoke
-- puffs, noise rings, the slow-motion flight into the dumpster, and screen-edge flashes.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ItemModel = require(script.Parent.ItemModel)

local HeistFX = {}

-- Run `fn(t)` every frame for `seconds` with t going 0 -> 1. Returns when done.
function HeistFX.animate(seconds: number, fn: (t: number) -> ()): RBXScriptConnection
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - t0) / seconds, 0, 1)
		fn(t)
		if t >= 1 then
			conn:Disconnect()
		end
	end)
	return conn
end

local function easeOut(t: number): number
	return 1 - (1 - t) ^ 2
end

-- An item hops in an arc from the floor onto the top of your stack, then disappears (the stack
-- itself grows from the replicated attribute).
function HeistFX.hopToStack(m: Model, getTarget: () -> Vector3?)
	local from = m:GetPivot().Position
	HeistFX.animate(0.28, function(t)
		local to = getTarget() or from
		if not m.Parent then
			return
		end
		local p = from:Lerp(to, easeOut(t)) + Vector3.new(0, math.sin(t * math.pi) * 4, 0)
		m:PivotTo(CFrame.new(p) * CFrame.Angles(0, t * 4, 0))
		for _, part in m:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if t > 0.85 then 1 else 0
			end
		end
		if t >= 1 then
			m:Destroy()
		end
	end)
end

-- The van dips on its springs and bounces back.
function HeistFX.vanSink(van: Model, depth: number)
	local base = van:GetPivot()
	HeistFX.animate(0.55, function(t)
		if not van.Parent then
			return
		end
		local dip = math.sin(t * math.pi) * depth * (1 - t * 0.5)
			- math.sin(t * math.pi * 3) * depth * 0.2 * t
		van:PivotTo(base * CFrame.new(0, -dip, 0))
		if t >= 1 then
			van:PivotTo(base)
		end
	end)
end

-- Loot flies from your back into the van one by one, faster and faster. onEach(i) fires as each
-- one lands (sound, value tick).
function HeistFX.loadVan(
	parent: Instance,
	kinds: { string },
	from: Vector3,
	vanBack: Vector3,
	van: Model,
	onEach: (i: number) -> ()
)
	task.spawn(function()
		local gap = 0.16
		for i, kind in kinds do
			local m = ItemModel.build(kind)
			m:PivotTo(CFrame.new(from + Vector3.new(0, 3 + i * 0.4, 0)))
			m.Parent = parent
			local start = m:GetPivot().Position
			HeistFX.animate(0.32, function(t)
				if not m.Parent then
					return
				end
				local p = start:Lerp(vanBack, t) + Vector3.new(0, math.sin(t * math.pi) * 5, 0)
				m:PivotTo(CFrame.new(p) * CFrame.Angles(t * 5, t * 2, 0))
				if t >= 1 then
					m:Destroy()
					onEach(i)
					HeistFX.vanSink(van, 0.18 + math.min(i, 6) * 0.03)
				end
			end)
			task.wait(gap)
			gap = math.max(0.05, gap * 0.8)
		end
	end)
end

-- A flat ring on the floor that grows to `radius`: who can hear this?
function HeistFX.ring(parent: Instance, pos: Vector3, radius: number, color: Color3)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.55
	ring.Size = Vector3.new(0.1, 1, 1)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = parent
	TweenService:Create(ring, TweenInfo.new(0.6), { Size = Vector3.new(0.1, radius * 2, radius * 2) }):Play()
	TweenService:Create(ring, TweenInfo.new(1.3), { Transparency = 1 }):Play()
	task.delay(1.4, function()
		ring:Destroy()
	end)
end

-- Grey smoke balls that swell and fade.
function HeistFX.smoke(parent: Instance, pos: Vector3, radius: number, seconds: number)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local r = if i == 1 then 0 else radius * 0.45
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		ball.Anchored = true
		ball.CanCollide = false
		ball.CanQuery = false
		ball.CastShadow = false
		ball.Color = Color3.fromRGB(200, 200, 210)
		ball.Material = Enum.Material.SmoothPlastic
		ball.Transparency = 0.2
		ball.Size = Vector3.new(2, 2, 2)
		ball.CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r))
		ball.Parent = parent
		local size = radius * (if i == 1 then 0.9 else 0.6)
		TweenService
			:Create(ball, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = Vector3.new(size, size, size) })
			:Play()
		task.delay(seconds - 0.8, function()
			if ball.Parent then
				TweenService:Create(ball, TweenInfo.new(0.8), { Transparency = 1 }):Play()
			end
		end)
		task.delay(seconds + 0.1, function()
			ball:Destroy()
		end)
	end
end

-- A little stand-in thief (striped shirt, mask) for the slow-motion flight into the dumpster.
local function dummy(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "FlyingThief"
	local function p(size: Vector3, offset: Vector3, color: Color3): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Size = size
		part.Color = color
		part.CFrame = CFrame.new(offset)
		part.Parent = m
		return part
	end
	local body = p(Vector3.new(2, 2, 1), Vector3.zero, Color3.fromRGB(240, 240, 240))
	for i = -1, 1 do
		p(Vector3.new(2.05, 0.35, 1.05), Vector3.new(0, i * 0.6, 0), Color3.fromRGB(30, 30, 40))
	end
	p(Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, 1.8, 0), Color3.fromRGB(240, 200, 160))
	p(Vector3.new(1.45, 0.4, 1.45), Vector3.new(0, 1.9, 0), Color3.fromRGB(25, 25, 30))
	p(Vector3.new(0.8, 2, 0.8), Vector3.new(-0.5, -2, 0), Color3.fromRGB(50, 55, 80))
	p(Vector3.new(0.8, 2, 0.8), Vector3.new(0.5, -2, 0), Color3.fromRGB(50, 55, 80))
	m.PrimaryPart = body
	m.Parent = parent
	return m
end

-- Caught: you fly out of the door in a big slow arc and land in the dumpster. onCamera(pos)
-- lets the heist camera follow the flight. Returns when you've landed.
function HeistFX.caughtFlight(
	parent: Instance,
	from: Vector3,
	to: Vector3,
	lid: BasePart?,
	onCamera: (pos: Vector3?) -> ()
)
	local m = dummy(parent)
	local landed = false
	HeistFX.animate(1.3, function(t)
		-- slow at the top: ease in-out on the way
		local e = t * t * (3 - 2 * t)
		local p = from:Lerp(to + Vector3.new(0, 3, 0), e) + Vector3.new(0, math.sin(e * math.pi) * 14, 0)
		m:PivotTo(CFrame.new(p) * CFrame.Angles(t * 9, t * 4, t * 2))
		onCamera(p)
		if t >= 1 then
			landed = true
		end
	end)
	while not landed do
		task.wait()
	end
	m:Destroy()
	onCamera(nil)
	if lid and lid.Parent then
		local base = lid.CFrame
		HeistFX.animate(0.6, function(t)
			local open = math.sin(t * math.pi) * (1 - t * 0.4)
			lid.CFrame = base * CFrame.new(0, open * 1.5, 0) * CFrame.Angles(-open * 1.2, 0, 0)
			if t >= 1 then
				lid.CFrame = base
			end
		end)
	end
end

-- Flash the screen edge towards a direction (screen space; x right, y down).
function HeistFX.edgeFlash(edges: { [string]: Frame }, dir: Vector2, color: Color3)
	local names = {}
	if math.abs(dir.X) > 0.35 then
		table.insert(names, if dir.X > 0 then "Right" else "Left")
	end
	if math.abs(dir.Y) > 0.35 then
		table.insert(names, if dir.Y > 0 then "Bottom" else "Top")
	end
	if #names == 0 then
		names = { "Left", "Right", "Top", "Bottom" }
	end
	for _, name in names do
		local f = edges[name]
		if f then
			f.BackgroundColor3 = color
			f.BackgroundTransparency = 0.15
			TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		end
	end
end

return HeistFX
