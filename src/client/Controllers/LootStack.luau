--!strict
-- The wobbly stack on everyone's back (DESIGN.md §2 "Traven"). The server replicates the stack
-- as the player attribute "Stack" (loot kinds, bottom first); every client draws it for every
-- player. Purely visual: it leans in turns and bounces when running, it never falls on its own.
-- Also draws the gadgets you wear (attributes "Disguise" and "Skate"): a fake mustache and a
-- skateboard under your feet.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ItemModel = require(script.Parent.Parent.Util.ItemModel)

local LootStack = {}

type Tracked = {
	player: Player,
	holder: Part?,
	weld: Weld?,
	root: BasePart?,
	lastYaw: number,
	lean: number,
	phase: number,
	kinds: string,
	squash: number,
}

local tracked: { [Player]: Tracked } = {}

local BACK = CFrame.new(0, -0.3, 1.05)

local function clear(t: Tracked)
	if t.holder then
		t.holder:Destroy()
	end
	t.holder = nil
	t.weld = nil
end

local function rebuild(t: Tracked)
	clear(t)
	local character = t.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or t.kinds == "" then
		return
	end
	t.root = root
	local holder = Instance.new("Part")
	holder.Name = "LootStack"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Massless = true
	holder.CFrame = root.CFrame * BACK
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = holder
	weld.C0 = BACK
	weld.Parent = holder
	local y = 0
	local i = 0
	for kind in string.gmatch(t.kinds, "[^,]+") do
		i += 1
		local size, color, mat, glow = ItemModel.stackBlock(kind)
		local block = Instance.new("Part")
		block.Name = "Block" .. i
		block.Size = size
		block.Color = color
		block.Material = mat
		block.CanCollide = false
		block.CanQuery = false
		block.CanTouch = false
		block.Massless = true
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		-- a little zig-zag so it reads as a pile of stuff, not a pillar
		local offset = CFrame.new((if i % 2 == 0 then 0.15 else -0.15), y + size.Y / 2, 0)
			* CFrame.Angles(0, (i % 3 - 1) * 0.12, 0)
		block.CFrame = holder.CFrame * offset
		local w = Instance.new("Weld")
		w.Part0 = holder
		w.Part1 = block
		w.C0 = offset
		w.Parent = block
		local outline = Instance.new("SelectionBox")
		outline.Adornee = block
		outline.LineThickness = 0.04
		outline.Color3 = Color3.fromRGB(30, 25, 30)
		outline.Transparency = 0.3
		outline.Parent = block
		if glow then
			local light = Instance.new("PointLight")
			light.Range = 8
			light.Color = color
			light.Parent = block
		end
		block.Parent = holder
		y += size.Y
	end
	holder.Parent = character
	t.holder = holder
	t.weld = weld
	t.squash = 0.25 -- grew or shrank: a little squash and bounce
end

local function weldTo(parent: BasePart, part: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = parent.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = parent
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

-- The fake mustache and the skateboard
local function wear(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("GadgetWear")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "GadgetWear"
	local head = character:FindFirstChild("Head")
	if player:GetAttribute("Disguise") == true and head and head:IsA("BasePart") then
		local stache = Instance.new("Part")
		stache.Name = "Mustache"
		stache.Size = Vector3.new(1.1, 0.25, 0.2)
		stache.Color = Color3.fromRGB(60, 35, 20)
		weldTo(head, stache, CFrame.new(0, -0.2, -0.62))
		stache.Parent = folder
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if player:GetAttribute("Skate") == true and root and root:IsA("BasePart") then
		local board = Instance.new("Part")
		board.Name = "Skateboard"
		board.Size = Vector3.new(1.6, 0.25, 4)
		board.Color = Color3.fromRGB(240, 80, 160)
		weldTo(root, board, CFrame.new(0, -2.9, 0))
		board.Parent = folder
		for _, z in { -1.3, 1.3 } do
			local wheel = Instance.new("Part")
			wheel.Shape = Enum.PartType.Cylinder
			wheel.Size = Vector3.new(1.4, 0.45, 0.45)
			wheel.Color = Color3.fromRGB(255, 230, 80)
			weldTo(root, wheel, CFrame.new(0, -3.2, z))
			wheel.Parent = folder
		end
	end
	folder.Parent = character
end

local function track(player: Player)
	local t: Tracked = {
		player = player,
		holder = nil,
		weld = nil,
		root = nil,
		lastYaw = 0,
		lean = 0,
		phase = 0,
		kinds = "",
		squash = 0,
	}
	tracked[player] = t
	local function update()
		local kinds = player:GetAttribute("Stack")
		t.kinds = if typeof(kinds) == "string" then kinds else ""
		rebuild(t)
	end
	player:GetAttributeChangedSignal("Stack"):Connect(update)
	player:GetAttributeChangedSignal("Disguise"):Connect(function()
		wear(player)
	end)
	player:GetAttributeChangedSignal("Skate"):Connect(function()
		wear(player)
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		update()
	end)
	if player.Character then
		task.spawn(update)
	end
end

function LootStack.start()
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(function(player)
		local t = tracked[player]
		if t then
			clear(t)
		end
		tracked[player] = nil
	end)
	for _, p in Players:GetPlayers() do
		track(p)
	end
	RunService.RenderStepped:Connect(function(dt)
		for _, t in tracked do
			local weld, root = t.weld, t.root
			if weld and root and root.Parent then
				local _, yaw, _ = root.CFrame:ToOrientation()
				local dYaw = (yaw - t.lastYaw + math.pi) % (2 * math.pi) - math.pi
				t.lastYaw = yaw
				local turnRate = if dt > 0 then dYaw / dt else 0
				-- lean against the turn, springy
				local targetLean = math.clamp(-turnRate * 0.06, -0.35, 0.35)
				t.lean += (targetLean - t.lean) * math.min(1, dt * 8)
				local speed =
					Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
				t.phase += dt * (6 + speed * 0.5)
				local bounce = math.abs(math.sin(t.phase)) * math.min(speed / 16, 1) * 0.18
				local sway = math.sin(t.phase * 0.5) * math.min(speed / 16, 1) * 0.05
				t.squash = math.max(0, t.squash - dt * 1.5)
				local pop = math.sin(t.squash * 20) * t.squash * 0.4
				weld.C0 = BACK * CFrame.new(0, bounce + pop, 0) * CFrame.Angles(sway, 0, t.lean)
			end
		end
	end)
end

return LootStack
