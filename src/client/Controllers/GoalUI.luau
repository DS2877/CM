--!strict
-- "Always a next step" and the trophy room (DESIGN.md §5, §3 "Gömstället").
--   * The goal line under your cash: "Laundry: $340 to go", "12 Rep to Mimmi" (Shared/Goals).
--     Tap it to see where: a big bouncing arrow over the place (or the van), or the crew panel.
--     New players (first few heists) always see the arrow.
--   * The fly-over: the first time a crew member runs one of your places, the camera lifts over
--     the whole city: "THE CITY IS 3 % YOURS". Saved as tutorial step 1.
--   * 🏆 in the top row: the trophy room, one tile per dream loot, the ones you have in 3D.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local CrewConfig = require(Shared.Config.Crew)
local Loot = require(Shared.Config.Loot)
local DistrictGeo = require(Shared.DistrictGeo)
local Goals = require(Shared.Goals)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Panel = require(script.Parent.Parent.Util.Panel)
local Sound = require(script.Parent.Parent.Util.Sound)
local ItemModel = require(script.Parent.Parent.Util.ItemModel)
local CityHUD = require(script.Parent.CityHUD)
local CrewUI = require(script.Parent.CrewUI)

local GoalUI = {}

local player = Players.LocalPlayer
local D = CityConfig.District
local NEW_PLAYER_HEISTS = 3 -- the arrow always shows for the first few heists

local function num(name: string): number
	local v = player:GetAttribute(name)
	return if typeof(v) == "number" then v else 0
end

local function snapshot(): Goals.State
	local crew = {}
	for _, m in CrewConfig.Members do
		local v = player:GetAttribute("Crew_" .. m.id)
		crew[m.id] = if typeof(v) == "string" then v else "locked"
	end
	return {
		cash = num("Cash"),
		rep = num("Rep"),
		heists = num("HeistsDone"),
		levels = { HotDog = num("Biz_HotDog"), Laundry = num("Biz_Laundry"), Arcade = num("Biz_Arcade") },
		crew = crew,
		bossDone = player:GetAttribute("BossDone") == true,
	}
end

-- Where a goal is in the world (a lot on your block, or your van), or nil.
local function goalPosition(goal: Goals.Goal): Vector3?
	local index = player:GetAttribute("Plot")
	if typeof(index) ~= "number" then
		return nil
	end
	local p = DistrictGeo.plot(D, index)
	local lx, lz
	if goal.kind == "business" and D.Lots[goal.target] then
		lx, lz = D.Lots[goal.target].x, -2
	elseif goal.kind == "heist" then
		lx, lz = D.VanSpot.x, D.VanSpot.z
	else
		return nil
	end
	local x, z = DistrictGeo.toWorld(p, lx, lz)
	return Vector3.new(x, 0, z)
end

function GoalUI.start()
	local gui = UI.new("ScreenGui", {
		Name = "GoalUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 2,
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- The goal line --------------------------------------------------------------------------
	local line: TextButton = UI.new("TextButton", {
		AnchorPoint = Vector2.new(0, 0),
		Size = UDim2.fromOffset(360, 34),
		BackgroundColor3 = UI.Glass,
		BackgroundTransparency = UI.GlassTransparency,
		AutoButtonColor = true,
		Text = "",
		Parent = gui,
	}, { UI.corner(17), UI.stroke(Color3.new(1, 1, 1), 1.5, 0.8) })
	local scale: UIScale = UI.new("UIScale", { Parent = line })
	local label = UI.label({
		Position = UDim2.fromOffset(12, 5),
		Size = UDim2.new(1, -24, 1, -10),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 235, 150),
		Font = Enum.Font.FredokaOne,
		Parent = line,
	})
	UI.textStroke(Color3.fromRGB(10, 10, 15), 1.2).Parent = label
	-- sits right under the top row
	local function place()
		local row = CityHUD.topRow()
		if row then
			scale.Scale = UI.screenScale()
			line.Position =
				UDim2.fromOffset(row.AbsolutePosition.X, row.AbsolutePosition.Y + row.AbsoluteSize.Y + 8)
		end
	end
	local row = CityHUD.topRow()
	if row then
		row:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
		row:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	end
	place()

	-- The arrow over the goal ------------------------------------------------------------------
	local arrow = Instance.new("Part")
	arrow.Name = "GoalArrow"
	arrow.Anchored = true
	arrow.CanCollide = false
	arrow.CanQuery = false
	arrow.CanTouch = false
	arrow.Transparency = 1
	arrow.Size = Vector3.new(1, 1, 1)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(7, 7)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Parent = arrow
	local glyph = Instance.new("TextLabel")
	glyph.BackgroundTransparency = 1
	glyph.Size = UDim2.fromScale(1, 1)
	glyph.Text = "▼"
	glyph.TextScaled = true
	glyph.Font = Enum.Font.GothamBlack
	glyph.TextColor3 = Color3.fromRGB(255, 220, 50)
	local glyphStroke = Instance.new("UIStroke")
	glyphStroke.Thickness = 4
	glyphStroke.Color = Color3.fromRGB(120, 60, 0)
	glyphStroke.Parent = glyph
	glyph.Parent = board

	local goal: Goals.Goal? = nil
	local showArrowUntil = 0

	local function refresh()
		local g = Goals.next(CityConfig, CrewConfig, snapshot())
		goal = g
		label.Text = (if g.ready then "👉 " else "🎯 ") .. g.text
		label.TextColor3 = if g.ready then Color3.fromRGB(140, 255, 140) else Color3.fromRGB(255, 235, 150)
		line.Size = UDim2.fromOffset(math.clamp(#g.text * 11 + 60, 220, 460), 34)
	end
	for _, attr in
		{
			"Cash",
			"Rep",
			"HeistsDone",
			"Biz_HotDog",
			"Biz_Laundry",
			"Biz_Arcade",
			"Crew_Bosse",
			"Crew_Mimmi",
			"BossDone",
			"BossOpen",
		}
	do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()

	line.Activated:Connect(function()
		Sound.play("Click")
		local g = goal
		if not g then
			return
		end
		if g.kind == "crew" then
			CrewUI.open()
		elseif g.kind == "boss" then
			-- same as the gold ROB FRANK! button
			if player:GetAttribute("BossOpen") == true and not CityHUD.busy() then
				Remotes.get(Remotes.Names.HeistStart):FireServer(false, true)
			end
		else
			showArrowUntil = os.clock() + CityConfig.GoalArrowSeconds
		end
		UI.bump(line, 0.06)
	end)

	RunService.Heartbeat:Connect(function()
		local inHeist = player:GetAttribute("InHeist") == true
		line.Visible = not inHeist
		local g = goal
		local pos = if g then goalPosition(g) else nil
		local wanted = not inHeist
			and pos ~= nil
			and (
				os.clock() < showArrowUntil
				or (num("HeistsDone") < NEW_PLAYER_HEISTS and g ~= nil and g.ready)
			)
		if wanted and pos then
			arrow.Position = pos + Vector3.new(0, 14 + math.sin(os.clock() * 5) * 1.2, 0)
			arrow.Parent = workspace
		else
			arrow.Parent = nil
		end
	end)

	-- The fly-over: the first time someone from your crew runs one of your places ---------------
	local flying = false
	local function flyOver()
		if flying then
			return
		end
		flying = true
		Remotes.get(Remotes.Names.Tutorial):FireServer(1)
		local camera = workspace.CurrentCamera
		if not camera then
			flying = false
			return
		end
		local start = camera.CFrame
		camera.CameraType = Enum.CameraType.Scriptable
		local high = CFrame.lookAt(Vector3.new(0, 230, -210), Vector3.new(0, 0, 10))
		local tween = TweenService:Create(
			camera,
			TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = high }
		)
		tween:Play()
		local snap = snapshot()
		local percent = Goals.percentYours(CityConfig, snap.levels, snap.bossDone)
		local big = UI.bigText({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.35),
			Size = UDim2.fromOffset(760, 80),
			Text = "THE CITY IS " .. percent .. " % YOURS",
			TextColor3 = Color3.fromRGB(255, 215, 70),
			TextTransparency = 1,
			Parent = gui,
		}, Color3.fromRGB(90, 40, 0), 4)
		UI.scaleObject(big)
		local small = UI.bigText({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.47),
			Size = UDim2.fromOffset(700, 44),
			Text = "Frank the Hot Dog Baron owns the rest. For now.",
			TextTransparency = 1,
			Parent = gui,
		}, Color3.fromRGB(40, 30, 60), 3)
		UI.scaleObject(small)
		task.wait(1.4)
		UI.tween(big, 0.5, { TextTransparency = 0 })
		UI.tween(small, 0.5, { TextTransparency = 0 })
		Sound.play("Payout")
		task.wait(3.2)
		UI.tween(big, 0.4, { TextTransparency = 1 })
		UI.tween(small, 0.4, { TextTransparency = 1 })
		local back = TweenService:Create(
			camera,
			TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = start }
		)
		back:Play()
		back.Completed:Wait()
		big:Destroy()
		small:Destroy()
		if player:GetAttribute("InHeist") ~= true then
			camera.CameraType = Enum.CameraType.Custom
		end
		flying = false
	end
	local function checkFlyOver()
		if num("TutorialStep") >= 1 or CityHUD.busy() then
			return
		end
		for _, m in CrewConfig.Members do
			local s = player:GetAttribute("Crew_" .. m.id)
			if typeof(s) == "string" and string.sub(s, 1, 9) == "Business:" then
				task.delay(1.2, flyOver)
				return
			end
		end
	end
	for _, m in CrewConfig.Members do
		player:GetAttributeChangedSignal("Crew_" .. m.id):Connect(checkFlyOver)
	end

	-- The trophy room --------------------------------------------------------------------------
	local panel = Panel.new(
		"Trophies",
		"TROPHY ROOM",
		Color3.fromRGB(255, 205, 60),
		Color3.fromRGB(140, 90, 0),
		Vector2.new(700, 400)
	)
	UI.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(160, 150),
		CellPadding = UDim2.fromOffset(10, 10),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel.body,
	})
	local spinners: { Model } = {}
	local function buildRoom()
		for _, c in panel.body:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		table.clear(spinners)
		local have = {}
		local list = player:GetAttribute("Trophies")
		local count = 0
		if typeof(list) == "string" then
			for id in string.gmatch(list, "[^,]+") do
				have[id] = true
				count += 1
			end
		end
		panel.subtitle.Text = count .. " / " .. #Loot.DreamOrder
		for i, id in Loot.DreamOrder do
			local kind = Loot.Kinds[id]
			local owned = have[id] == true
			local color = if kind and kind.parts[1] then UI.rgb(kind.parts[1].color) else Color3.new(1, 1, 1)
			local tile: Frame = UI.new("Frame", {
				LayoutOrder = i,
				BackgroundColor3 = if owned
					then color:Lerp(Color3.new(1, 1, 1), 0.65)
					else Color3.fromRGB(205, 200, 215),
				Parent = panel.body,
			}, { UI.corner(16), UI.stroke(if owned then color else Color3.fromRGB(150, 145, 160), 3) })
			if owned and kind then
				local vp: ViewportFrame = UI.new("ViewportFrame", {
					Position = UDim2.fromOffset(10, 6),
					Size = UDim2.new(1, -20, 0, 96),
					BackgroundTransparency = 1,
					Ambient = Color3.fromRGB(200, 200, 210),
					LightColor = Color3.new(1, 1, 1),
					Parent = tile,
				})
				local model = ItemModel.build(id)
				model:PivotTo(CFrame.new())
				model.Parent = vp
				local cam = Instance.new("Camera")
				cam.CFrame = CFrame.lookAt(Vector3.new(0, 3, -6.5), Vector3.new(0, 1.6, 0))
				cam.FieldOfView = 50
				cam.Parent = vp
				vp.CurrentCamera = cam
				table.insert(spinners, model)
			else
				UI.bigText({
					Position = UDim2.fromOffset(10, 18),
					Size = UDim2.new(1, -20, 0, 70),
					Text = "?",
					TextColor3 = Color3.new(1, 1, 1),
					Parent = tile,
				}, Color3.fromRGB(120, 115, 135), 3)
			end
			UI.label({
				Position = UDim2.fromOffset(6, 104),
				Size = UDim2.new(1, -12, 0, 40),
				Text = if owned and kind
					then (kind.icon or "") .. " " .. kind.name
					else "Steal a dream loot!",
				TextWrapped = true,
				TextColor3 = if owned then Color3.fromRGB(70, 45, 20) else Color3.fromRGB(110, 105, 125),
				Font = Enum.Font.FredokaOne,
				Parent = tile,
			})
		end
	end
	panel.onOpen = buildRoom
	player:GetAttributeChangedSignal("Trophies"):Connect(function()
		if panel.isOpen() then
			buildRoom()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if panel.isOpen() then
			local spin = CFrame.Angles(0, os.clock() * 1.2, 0)
			for _, m in spinners do
				m:PivotTo(spin)
			end
		end
	end)
	local trophyButton = CityHUD.addTopButton("🏆", Color3.fromRGB(255, 205, 60), 56, 6)
	trophyButton.Activated:Connect(function()
		Sound.play("Click")
		panel.toggle()
	end)
end

return GoalUI
