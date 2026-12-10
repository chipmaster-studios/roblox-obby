-- ZoneEffects (LocalScript) -> StarterPlayerScripts
-- Applies the region effects the server tags in ObstacleLibrary to YOUR character (the client owns
-- its character's physics): WindZone push, LowGravity (half gravity, x1.6 jump, blue tint),
-- Sticky (half jump), Bouncy (fall speed -> launch), Darkness (black lighting + close fog),
-- Resonator (launch off a resonating beam).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local BASE_G = workspace.Gravity
local tint = Instance.new("ColorCorrectionEffect")
tint.TintColor, tint.Enabled, tint.Parent = Color3.fromRGB(170, 200, 255), false, Lighting

local function inside(part, pos)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end
local function anyInside(tag, pos)
	for _, r in ipairs(CollectionService:GetTagged(tag)) do
		if r:IsDescendantOf(workspace) and inside(r, pos) then return r end
	end
end

local baseJumpPower, baseJumpHeight
local inLow, inDark, saved = false, false, nil
local lastBounce = 0
local launched = false

RunService.Heartbeat:Connect(function(dt)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then return end
	baseJumpPower = baseJumpPower or hum.JumpPower
	baseJumpHeight = baseJumpHeight or hum.JumpHeight
	local pos = root.Position

	local wind = anyInside("WindZone", pos)
	if wind then
		local dir = wind:GetAttribute("WindDir") or Vector3.zero
		root.AssemblyLinearVelocity += dir * (wind:GetAttribute("Strength") or 30) * dt
	end

	local low = anyInside("LowGravity", pos) ~= nil
	local floor = hum.FloorMaterial ~= Enum.Material.Air
	local ray = workspace:Raycast(pos, Vector3.new(0, -4, 0), RaycastParams.new())
	local onSticky = ray and CollectionService:HasTag(ray.Instance, "Sticky")
	local mult = (low and 1.6 or 1) * (onSticky and 0.5 or 1)
	hum.JumpPower, hum.JumpHeight = baseJumpPower * mult, baseJumpHeight * mult
	if low ~= inLow then
		inLow = low
		workspace.Gravity = low and BASE_G / 2 or BASE_G
		tint.Enabled = low
	end

	if ray and CollectionService:HasTag(ray.Instance, "Bouncy") and os.clock() - lastBounce > 0.3 then
		local vy = root.AssemblyLinearVelocity.Y
		if vy < -20 then -- momentum-based: faster fall, higher bounce
			lastBounce = os.clock()
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, -vy * 1.05 + 10, v.Z)
		end
	end
	-- Resonator launch: once per life, standing on the beam, peak amplitude over threshold, and
	-- the beam swinging up (d/dt of sin(2*pi*f*t) > 0, using the shared server clock).
	if ray and CollectionService:HasTag(ray.Instance, "Resonator") and not launched then
		local beam = ray.Instance
		local f = beam:GetAttribute("Freq") or 1
		local t = workspace:GetServerTimeNow()
		if (beam:GetAttribute("AmpDeg") or 0) > (beam:GetAttribute("Threshold") or 12)
			and math.cos(2 * math.pi * f * t) > 0 then
			launched = true
			local dir = beam:GetAttribute("LaunchDir") or Vector3.zero
			root.AssemblyLinearVelocity += Vector3.new(0, beam:GetAttribute("LaunchVelocity") or 120, 0) + dir * 15
		end
	end
	local _ = floor

	local dark = anyInside("Darkness", pos) ~= nil
	if dark ~= inDark then
		inDark = dark
		if dark then
			saved = { Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor }
			Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness = Color3.new(), Color3.new(), 0
			Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 4, 18, Color3.new()
		elseif saved then
			Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, Lighting.FogEnd, Lighting.FogStart, Lighting.FogColor = table.unpack(saved)
		end
	end
end)

player.CharacterAdded:Connect(function()
	inLow = false
	workspace.Gravity = BASE_G
	tint.Enabled = false
	baseJumpPower, baseJumpHeight = nil, nil
	launched = false
end)
