--!strict
-- The look of the world: sky, light, haze and colour grading. Client only, one preset at a time:
-- "City" (warm late afternoon), "Heist" (dusk: blue outside, warm lamps inside) and "Blackout"
-- (moonlight: dark but still readable).

local Lighting = game:GetService("Lighting")

local Look = {}

type Preset = {
	clock: number,
	brightness: number,
	ambient: Color3,
	outdoor: Color3,
	atmosphere: { density: number, offset: number, color: Color3, decay: Color3, glare: number, haze: number },
	tint: Color3,
	saturation: number,
	contrast: number,
	exposure: number,
	bloom: { intensity: number, size: number, threshold: number },
}

local rgb = Color3.fromRGB

local PRESETS: { [string]: Preset } = {
	City = {
		clock = 16.2,
		brightness = 2.6,
		ambient = rgb(100, 95, 110),
		outdoor = rgb(150, 145, 155),
		atmosphere = {
			density = 0.27,
			offset = 0.15,
			color = rgb(205, 196, 185),
			decay = rgb(110, 118, 135),
			glare = 0.25,
			haze = 1.4,
		},
		tint = rgb(255, 249, 240),
		saturation = 0.14,
		contrast = 0.07,
		exposure = 0,
		bloom = { intensity = 0.35, size = 22, threshold = 1.7 },
	},
	Heist = {
		clock = 18.55,
		brightness = 1.7,
		ambient = rgb(85, 80, 115),
		outdoor = rgb(115, 105, 150),
		atmosphere = {
			density = 0.33,
			offset = 0.1,
			color = rgb(200, 160, 175),
			decay = rgb(95, 75, 120),
			glare = 0.5,
			haze = 1.8,
		},
		tint = rgb(252, 245, 255),
		saturation = 0.16,
		contrast = 0.08,
		exposure = 0.05,
		bloom = { intensity = 0.55, size = 24, threshold = 1.35 },
	},
	Blackout = {
		clock = 0.6,
		brightness = 0.9,
		ambient = rgb(60, 66, 105),
		outdoor = rgb(78, 88, 135),
		atmosphere = {
			density = 0.38,
			offset = 0,
			color = rgb(70, 80, 120),
			decay = rgb(35, 35, 65),
			glare = 0,
			haze = 1,
		},
		tint = rgb(215, 222, 255),
		saturation = 0,
		contrast = 0.1,
		exposure = 0.15,
		bloom = { intensity = 0.8, size = 26, threshold = 1.1 },
	},
}

local function child(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

local currentName: string? = nil

function Look.apply(name: string)
	local p = PRESETS[name] or PRESETS.City
	currentName = name
	Lighting.ClockTime = p.clock
	Lighting.Brightness = p.brightness
	Lighting.Ambient = p.ambient
	Lighting.OutdoorAmbient = p.outdoor
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.ShadowSoftness = 0.35
	Lighting.GeographicLatitude = 35
	Lighting.ExposureCompensation = p.exposure
	Lighting.FogEnd = 100000
	local a = child("Atmosphere", "LookAtmosphere") :: Atmosphere
	a.Density = p.atmosphere.density
	a.Offset = p.atmosphere.offset
	a.Color = p.atmosphere.color
	a.Decay = p.atmosphere.decay
	a.Glare = p.atmosphere.glare
	a.Haze = p.atmosphere.haze
	local cc = child("ColorCorrectionEffect", "LookGrade") :: ColorCorrectionEffect
	cc.TintColor = p.tint
	cc.Saturation = p.saturation
	cc.Contrast = p.contrast
	cc.Brightness = 0
	local bloom = child("BloomEffect", "LookBloom") :: BloomEffect
	bloom.Intensity = p.bloom.intensity
	bloom.Size = p.bloom.size
	bloom.Threshold = p.bloom.threshold
end

function Look.current(): string?
	return currentName
end

return Look
