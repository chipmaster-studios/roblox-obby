-- Floor2Client (LocalScript) -> StarterPlayerScripts
-- Client side of Floor 2 (the client owns its character's physics):
--   * sky / lighting per area while you're on Floor 2 (Docks, Cliffs, Lighthouse + lightning)
--   * rope_swing: grab a RopeHandle by jumping into it, Jump lets go with the rope's speed
--   * gravity_flip_zone: inside a GravityFlip region your gravity points up
--   * companion_boost: a second jump in mid-air while DoubleJumpUntil is in the future
--   * hides Floor 2 coins you've already collected
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local BASE_G = workspace.Gravity

-- Lighting -----------------------------------------------------------------
local AREA_LOOK = {
	{ ClockTime = 14, Ambient = Color3.fromRGB(150, 165, 180), OutdoorAmbient = Color3.fromRGB(150, 165, 180), Brightness = 2, Cover = 0.8 },
	{ ClockTime = 17.8, Ambient = Color3.fromRGB(200, 150, 100), OutdoorAmbient = Color3.fromRGB(200, 150, 100), Brightness = 2, Cover = 0.6 },
	{ ClockTime = 0, Ambient = Color3.fromRGB(50, 60, 90), OutdoorAmbient = Color3.fromRGB(70, 80, 110), Brightness = 1, Cover = 0.9 },
}
local saved
local currentArea = 0
local function clouds() return workspace.Terrain:FindFirstChildOfClass("Clouds") end
local function applyArea(area)
	if area == currentArea then return end
	if area > 0 and not saved then
		local c = clouds()
		saved = { Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, c and c.Cover }
	end
	currentArea = area
	if area == 0 then
		if saved then
			Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness = saved[1], saved[2], saved[3], saved[4]
			local c = clouds()
			if c and saved[5] then c.Cover = saved[5] end
			saved = nil
		end
		return
	end
	local look = AREA_LOOK[area]
	Lighting.ClockTime, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness = look.ClockTime, look.Ambient, look.OutdoorAmbient, look.Brightness
	local c = clouds()
	if c then c.Cover = look.Cover end
end
local function areaNow()
	if player:GetAttribute("Floor") ~= 2 then return 0 end
	return math.clamp(math.ceil((player:GetAttribute("F2Level") or 1) / 6), 1, 3)
end
for _, a in ipairs({ "Floor", "F2Level" }) do
	player:GetAttributeChangedSignal(a):Connect(function() applyArea(areaNow()) end)
end
applyArea(areaNow())
-- lightning over the Lighthouse: a quick brightness flash every 6-14 s
task.spawn(function()
	while true do
		task.wait(math.random(6, 14))
		if currentArea == 3 then
			local b = Lighting.Brightness
			Lighting.Brightness = 6
			task.wait(0.08)
			Lighting.Brightness = b
			task.wait(0.1)
			Lighting.Brightness = 4
			task.wait(0.06)
			Lighting.Brightness = b
		end
	end
end)

-- Double jump indicator -------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "Floor2HUD", false
local djLabel = Instance.new("TextLabel")
djLabel.Size, djLabel.Position = UDim2.new(0.18, 0, 0.045, 0), UDim2.new(0.02, 0, 0.18, 0)
djLabel.BackgroundColor3, djLabel.BackgroundTransparency, djLabel.TextColor3 = Color3.new(0, 0, 0), 0.4, Color3.fromRGB(0, 230, 200)
djLabel.Font, djLabel.TextScaled, djLabel.Visible = Enum.Font.GothamBold, true, false
djLabel.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

-- Rope, gravity flip, double jump ------------------------------------------------
local function ropePos(h, t)
	local pivot, axis = h:GetAttribute("Pivot"), h:GetAttribute("Axis")
	local L, amp, period = h:GetAttribute("Len"), h:GetAttribute("Amp"), h:GetAttribute("Period")
	if not (pivot and axis and L and amp and period) then return nil end
	local a = amp * math.sin(2 * math.pi * t / period)
	return pivot + axis * (L * math.sin(a)) - Vector3.new(0, L * math.cos(a), 0)
end

local function inside(part, pos)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z
end

local grabbed, grabCooldown = nil, 0
local usedDouble = false
local lastPos = {}

UserInputService.JumpRequest:Connect(function()
	local c = player.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then return end
	if grabbed then -- let go of the rope with its speed plus a hop
		local t = workspace:GetServerTimeNow()
		local p1, p0 = ropePos(grabbed, t), ropePos(grabbed, t - 1 / 30)
		local v = (p1 and p0) and (p1 - p0) * 30 or Vector3.zero
		grabbed, grabCooldown = nil, os.clock() + 0.6
		hum.PlatformStand = false
		hrp.AssemblyLinearVelocity = v * 1.1 + Vector3.new(0, 35, 0)
		return
	end
	if hum.FloorMaterial == Enum.Material.Air and not usedDouble
		and (player:GetAttribute("DoubleJumpUntil") or 0) > workspace:GetServerTimeNow() then
		usedDouble = true
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, 50, v.Z)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local c = player.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or hum.Health <= 0 then grabbed = nil; return end
	local t = workspace:GetServerTimeNow()

	if hum.FloorMaterial ~= Enum.Material.Air then usedDouble = false end
	local djLeft = (player:GetAttribute("DoubleJumpUntil") or 0) - t
	djLabel.Visible = djLeft > 0
	if djLeft > 0 then djLabel.Text = ("Double jump: %ds"):format(math.ceil(djLeft)) end

	if grabbed then
		local pos = ropePos(grabbed, t)
		if not pos or not grabbed:IsDescendantOf(workspace) then
			grabbed = nil
			hum.PlatformStand = false
		else
			local hang = pos - Vector3.new(0, 2.5, 0)
			hrp.CFrame = CFrame.new(hang) * hrp.CFrame.Rotation
			hrp.AssemblyLinearVelocity = (hang - (lastPos.rope or hang)) / math.max(dt, 1 / 240)
			lastPos.rope = hang
		end
		return
	end
	if os.clock() > grabCooldown then
		for _, h in ipairs(CollectionService:GetTagged("RopeHandle")) do
			if h:IsDescendantOf(workspace) then
				local pos = ropePos(h, t)
				if pos and (hrp.Position - pos).Magnitude < 4.5 then
					grabbed, lastPos.rope = h, nil
					hum.PlatformStand = true
					break
				end
			end
		end
	end

	for _, r in ipairs(CollectionService:GetTagged("GravityFlip")) do
		if r:IsDescendantOf(workspace) and inside(r, hrp.Position) then
			local v = hrp.AssemblyLinearVelocity
			-- cancel normal gravity and add the same amount upward (net: falling up), capped
			hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.min(v.Y + 2 * BASE_G * dt, 40), v.Z)
			break
		end
	end
end)

player.CharacterAdded:Connect(function()
	grabbed, usedDouble = nil, false
end)

-- Collected Floor 2 coins are hidden for you --------------------------------------
local function hideCoin(name)
	local course = workspace:FindFirstChild("Course")
	local f2 = course and course:FindFirstChild("Floor2")
	local coin = f2 and f2:FindFirstChild(name)
	if coin then coin.Transparency = 1 end
end
player.AttributeChanged:Connect(function(attr)
	if attr:match("^F2Coin_") and player:GetAttribute(attr) then hideCoin(attr) end
end)
task.spawn(function()
	local course = workspace:WaitForChild("Course", 30)
	if course then course:WaitForChild("Floor2", 30) end
	for attr, v in pairs(player:GetAttributes()) do
		if attr:match("^F2Coin_") and v then hideCoin(attr) end
	end
end)
