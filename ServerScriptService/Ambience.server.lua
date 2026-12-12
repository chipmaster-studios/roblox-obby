-- Ambience (Script) -> put in ServerScriptService
-- One consistent "golden-hour factory" look for Floor 1: warm low sun, cool shadows, soft bloom
-- so neon reads in screenshots and clips. Built-in Roblox effects only (no uploaded assets).
-- TowerClient already shifts the mood per tower (it reads these values as Tower 1's baseline),
-- and ZoneEffects/Floor2Client save and restore Lighting around their own zones, so this only
-- sets the starting values. Runs once at server start. UNTESTED until someone plays it.

local Lighting = game:GetService("Lighting")

Lighting.ClockTime = 17.3 -- low warm sun: long shadows, orange rim light on the towers
Lighting.GeographicLatitude = 35
Lighting.Brightness = 2.4
Lighting.Ambient = Color3.fromRGB(62, 62, 78)
Lighting.OutdoorAmbient = Color3.fromRGB(118, 108, 132)
Lighting.ColorShift_Top = Color3.fromRGB(255, 214, 170)
Lighting.ColorShift_Bottom = Color3.fromRGB(70, 90, 130)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.8
Lighting.ExposureCompensation = 0.1
Lighting.GlobalShadows = true

-- tune the place's existing effect of this class if it has one (no doubled bloom), else add one
local function effect(class, name, props)
	local e = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(class)
	if not e then
		e = Instance.new(class)
		e.Name = name
		e.Parent = Lighting
	end
	for k, v in pairs(props) do e[k] = v end
end

effect("BloomEffect", "AmbienceBloom", { Intensity = 0.6, Size = 24, Threshold = 1.4 }) -- neon glows, walls don't
effect("SunRaysEffect", "AmbienceSunRays", { Intensity = 0.05, Spread = 0.6 })
effect("ColorCorrectionEffect", "AmbienceGrade", {
	Brightness = 0.02, Contrast = 0.1, Saturation = 0.08, TintColor = Color3.fromRGB(255, 246, 236),
})

local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
if atmo then
	-- BuildLevel creates it; nudge it toward a warm industrial haze
	atmo.Color = Color3.fromRGB(210, 190, 170)
	atmo.Decay = Color3.fromRGB(80, 70, 110)
end
