--!strict
-- The end scene (DESIGN.md §5 "Bossen"): you got Frank's Golden Hot Dog home. Once nothing else
-- is on screen the camera goes to the corner of your block, Frank's sign tips over (only on this
-- client), the server raises your flag, "THE BLOCK IS YOURS! +25 % income forever", and the camera
-- pulls back over the city to the harbor behind the skyline: the next area, coming soon.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local CityConfig = require(Shared.Config.City)
local DistrictGeo = require(Shared.DistrictGeo)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.Util.UI)
local Sound = require(script.Parent.Parent.Util.Sound)
local Haptics = require(script.Parent.Parent.Util.Haptics)
local HeistFX = require(script.Parent.Parent.Util.HeistFX)
local CityHUD = require(script.Parent.CityHUD)

local BossScene = {}

local player = Players.LocalPlayer
local D = CityConfig.District

local function turf(): Model?
	local index = player:GetAttribute("Plot")
	local city = workspace:FindFirstChild("City")
	local plot = city and typeof(index) == "number" and city:FindFirstChild("Plot" .. index)
	local m = plot and plot:FindFirstChild("Turf")
	return if m and m:IsA("Model") then m else nil
end

local function fly(camera: Camera, to: CFrame, seconds: number)
	local tween = TweenService:Create(
		camera,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ CFrame = to }
	)
	tween:Play()
	tween.Completed:Wait()
end

local function caption(gui: ScreenGui, text: string, y: number, size: number, color: Color3): TextLabel
	local label = UI.bigText({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, y),
		Size = UDim2.fromOffset(780, size),
		Text = text,
		TextColor3 = color,
		TextTransparency = 1,
		Parent = gui,
	}, Color3.fromRGB(70, 30, 0), 4)
	UI.scaleObject(label)
	UI.tween(label, 0.4, { TextTransparency = 0 })
	return label
end

local function play(gui: ScreenGui)
	local camera = workspace.CurrentCamera
	if not camera then
		Remotes.get(Remotes.Names.BossSceneDone):FireServer()
		return
	end
	CityHUD.setBlocked(true)
	local start = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable

	-- 1) Frank's sign on your corner
	local sign = turf()
	local index = player:GetAttribute("Plot")
	if sign and typeof(index) == "number" then
		local p = DistrictGeo.plot(D, index)
		local base = sign:GetPivot() * CFrame.new(0, -7, 0) -- the pole's foot
		local street = Vector3.new(-p.bx, 0, -p.bz) -- from the block out towards the road
		local eye = base.Position + street * 26 + Vector3.new(0, 12, 0) - Vector3.new(p.rx, 0, p.rz) * 8
		fly(camera, CFrame.lookAt(eye, base.Position + Vector3.new(0, 8, 0)), 1.8)
		task.wait(0.4)
		-- it wobbles, then tips over towards the street (the sign faces the street)
		local pivot = sign:GetPivot()
		local foot = base
		local rel = foot:ToObjectSpace(pivot)
		HeistFX.animate(0.5, function(t)
			if sign.Parent then
				sign:PivotTo(foot * CFrame.Angles(math.sin(t * math.pi * 4) * 0.06, 0, 0) * rel)
			end
		end)
		task.wait(0.55)
		Sound.play("Caught")
		HeistFX.animate(0.7, function(t)
			if sign.Parent then
				sign:PivotTo(foot * CFrame.Angles(-(t * t) * math.pi / 2, 0, 0) * rel)
			end
		end)
		task.wait(0.75)
		Haptics.pulse("heavy")
		local f = sign:FindFirstChild("Pole")
		if f and f:IsA("BasePart") then
			HeistFX.ring(
				workspace,
				Vector3.new(f.Position.X, 0.8, f.Position.Z),
				10,
				Color3.fromRGB(255, 220, 70)
			)
		end
		task.wait(0.5)
	end

	-- 2) your flag goes up (the server builds it when we say the sign fell)
	Remotes.get(Remotes.Names.BossSceneDone):FireServer()
	local waited = 0
	local flag: Model? = nil
	while waited < 3 do
		local m = turf()
		if m and m:GetAttribute("Yours") == true then
			flag = m
			break
		end
		waited += task.wait(0.1)
	end
	local cloth = flag and flag:FindFirstChild("Flag")
	if cloth and cloth:IsA("BasePart") then
		local top = cloth.CFrame
		cloth.CFrame = top * CFrame.new(0, -9, 0)
		TweenService
			:Create(
				cloth,
				TweenInfo.new(1.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ CFrame = top }
			)
			:Play()
	end
	Sound.play("Payout")
	local big = caption(gui, "THE BLOCK IS YOURS!", 0.3, 84, Color3.fromRGB(255, 215, 70))
	local bonus = math.floor(CityConfig.BossIncomeBonus * 100 + 0.5)
	local small = caption(gui, "+" .. bonus .. " % income forever", 0.42, 48, Color3.fromRGB(140, 255, 140))
	task.wait(3.4)
	UI.tween(big, 0.4, { TextTransparency = 1 })
	UI.tween(small, 0.4, { TextTransparency = 1 })

	-- 3) pull back over the city to the harbor
	local H = CityConfig.Harbor
	local harbor = Vector3.new(H.x, 0, H.z)
	fly(camera, CFrame.lookAt(Vector3.new(0, 260, -120), Vector3.new(0, 0, 40)), 2.4)
	fly(camera, CFrame.lookAt(harbor + Vector3.new(60, 70, -90), harbor + Vector3.new(0, 4, 20)), 2.6)
	big:Destroy()
	small:Destroy()
	local next1 = caption(gui, "NEXT: THE HARBOR", 0.3, 80, Color3.fromRGB(120, 220, 255))
	local next2 = caption(gui, "Coming soon. Keep your crew busy!", 0.42, 44, Color3.fromRGB(255, 255, 255))
	task.wait(3.6)
	UI.tween(next1, 0.4, { TextTransparency = 1 })
	UI.tween(next2, 0.4, { TextTransparency = 1 })
	fly(camera, start, 2)
	next1:Destroy()
	next2:Destroy()
	if player:GetAttribute("InHeist") ~= true then
		camera.CameraType = Enum.CameraType.Custom
	end
	CityHUD.setBlocked(false)
end

function BossScene.start()
	local gui = UI.new("ScreenGui", {
		Name = "BossScene",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
		Parent = player:WaitForChild("PlayerGui"),
	})
	local pending = false
	Remotes.get(Remotes.Names.CityEvent).OnClientEvent:Connect(function(e: any)
		if typeof(e) ~= "table" or e.kind ~= "bossWon" or pending then
			return
		end
		pending = true
		task.spawn(function()
			-- wait for the result card (and the drive home) to be gone
			task.wait(1)
			local waited = 0
			while CityHUD.busy() and waited < 60 do
				waited += task.wait(0.25)
			end
			task.wait(0.6)
			play(gui)
			pending = false
		end)
	end)
end

return BossScene
