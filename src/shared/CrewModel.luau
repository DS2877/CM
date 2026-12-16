--!strict
-- A crew member as a chunky, bright toy figure (Roblox-only): legs, shirt, head, hair, two eyes
-- and a smile, plus a name tag. Used by the city (standing on your block) and the heist client
-- (waiting at the van). cf = between the feet, LookVector = where they look.

local Decor = require(script.Parent.Decor)

local CrewModel = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

function CrewModel.build(parent: Instance, cf: CFrame, member: any, tag: boolean?): Model
	local m = Instance.new("Model")
	m.Name = member.id
	local s = member.scale or 1
	local shirt = rgb(member.color)
	local skin = rgb(member.skin)
	local hair = rgb(member.hair)
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x * s, y * s, z * s)
	end
	Decor.trim(m, Vector3.new(1.8, 2, 1) * s, at(0, 1, 0), Color3.fromRGB(70, 90, 200))
	local body = Decor.trim(m, Vector3.new(2.2, 2.2, 1.3) * s, at(0, 3.1, 0), shirt)
	body.Name = "Body"
	local head = Decor.trim(m, Vector3.new(1.7, 1.6, 1.6) * s, at(0, 5, 0), skin)
	head.Name = "Head"
	Decor.trim(m, Vector3.new(1.85, 0.6, 1.75) * s, at(0, 5.9, 0.05), hair)
	-- face (towards -Z = LookVector)
	for _, x in { -0.38, 0.38 } do
		Decor.trim(m, Vector3.new(0.26, 0.34, 0.1) * s, at(x, 5.15, -0.82), Color3.fromRGB(30, 30, 40))
	end
	Decor.trim(m, Vector3.new(0.7, 0.14, 0.1) * s, at(0, 4.6, -0.82), Color3.fromRGB(200, 70, 80))
	if tag then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(110, 30)
		gui.StudsOffset = Vector3.new(0, 2 * s, 0)
		gui.MaxDistance = 45
		gui.LightInfluence = 0
		gui.Parent = head
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Text = member.name
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = Color3.new(1, 1, 1)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = shirt:Lerp(Color3.new(0, 0, 0), 0.5)
		stroke.Parent = l
		l.Parent = gui
	end
	m.PrimaryPart = body
	m.Parent = parent
	return m
end

return CrewModel
