-- Ambience (Script) -> put in ServerScriptService
-- "Cyberspace night" look for Floor 1 (Tron-style backdrop, see Cyberspace.server.lua and
-- DigitalRain.client.lua): dark sky, cool ambient fill so every platform stays readable, and
-- stronger bloom so the orange neon glows. (Was the golden-hour factory look before Dec 2026.) Built-in Roblox effects only (no uploaded assets).
-- TowerClient already shifts the mood per tower (it reads these values as Tower 1's baseline),
-- and ZoneEffects/Floor2Client save and restore Lighting around their own zones, so this only
-- sets the starting values. Runs once at server start. UNTESTED until someone plays it.

local Lighting = game:GetService("Lighting")

Lighting.ClockTime = 0 -- midnight: black sky so the neon grid and skyline carry the scene
Lighting.GeographicLatitude = 35
Lighting.Brightness = 1.2 -- moonlight
Lighting.Ambient = Color3.fromRGB(70, 72, 90)
Lighting.OutdoorAmbient = Color3.fromRGB(110, 110, 135) -- fill light: platforms stay readable at night
Lighting.ColorShift_Top = Color3.fromRGB(255, 200, 140)
Lighting.ColorShift_Bottom = Color3.fromRGB(40, 50, 80)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.8
Lighting.ExposureCompensation = 0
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

effect("BloomEffect", "AmbienceBloom", { Intensity = 0.6, Size = 26, Threshold = 1.3 }) -- neon glows, walls don't
effect("SunRaysEffect", "AmbienceSunRays", { Intensity = 0, Spread = 0.4 }) -- no sun at midnight
effect("ColorCorrectionEffect", "AmbienceGrade", {
	Brightness = 0.03, Contrast = 0.15, Saturation = 0.1, TintColor = Color3.fromRGB(255, 244, 232),
})

-- plain night sky: the place's custom skybox images would stay daytime-looking, so clear them
local sky = Lighting:FindFirstChildOfClass("Sky")
if sky then
	for _, face in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
		sky[face] = ""
	end
	sky.StarCount = 3000
end

local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
if atmo then
	-- BuildLevel creates it; thin dark haze so the distant skyline still shows through
	atmo.Density = math.min(atmo.Density, 0.2)
	atmo.Color = Color3.fromRGB(30, 32, 44)
	atmo.Decay = Color3.fromRGB(60, 40, 20)
	atmo.Glare, atmo.Haze = 0, 1
end
