-- TowerClient (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Client-side parts of the tower obby:
--   1. Wall-jump: in the air next to a wall with attribute WallJump, press jump (Space / ButtonA / tap)
--      to kick off it upward. Uses JumpRequest, so it works on keyboard, controller and touch.
--   2. Hides coins this player has already collected (they never come back for you).
--   3. Lighting mood per tower (server room dark, core red, boss arena night).
--   6. Jump pads (attribute Launch) and wall-jump strips that glow as you get close.
--   4. All coins collected -> the Chipmaster arena's neon accents turn gold for you.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local wallJumpSuccess = ReplicatedStorage:WaitForChild("WallJumpSuccess", 30)

local player = Players.LocalPlayer

-- Shift lock: Left Shift on keyboard, X on Xbox (Square on PlayStation),
-- and a large touch toggle on phones/tablets.
local shiftLocked = false
local RunService = game:GetService("RunService")
local shiftLockButton
local consoleHint
local function refreshShiftLockLabels()
	if shiftLockButton then
		shiftLockButton.Text = shiftLocked and "SHIFT LOCK: ON" or "SHIFT LOCK"
		shiftLockButton.BackgroundColor3 = shiftLocked and Color3.fromRGB(118, 255, 3) or Color3.fromRGB(20, 20, 25)
		shiftLockButton.TextColor3 = shiftLocked and Color3.fromRGB(20, 20, 25) or Color3.fromRGB(255, 255, 255)
	end
	if consoleHint then
		consoleHint.Visible = UserInputService.GamepadEnabled
		consoleHint.Text = shiftLocked and "X  •  SHIFT LOCK ON" or "X  •  SHIFT LOCK"
	end
end
local function setShiftLock(on)
	shiftLocked = on
	-- Mouse locking is only meaningful on keyboard/mouse; gamepad and touch keep their camera input.
	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		UserInputService.MouseBehavior = on and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = not on
		humanoid.CameraOffset = on and Vector3.new(1.6, 0, 0) or Vector3.zero
	end
	refreshShiftLockLabels()
end
RunService:BindToRenderStep("ObbyShiftLockFacing", Enum.RenderPriority.Camera.Value + 1, function()
	if not shiftLocked then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not root or not camera then return end
	local look = camera.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude > 0.001 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
	end
end)
local function hookShiftLockCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.AutoRotate = not shiftLocked
		humanoid.CameraOffset = shiftLocked and Vector3.new(1.6, 0, 0) or Vector3.zero
	end
end
player.CharacterAdded:Connect(hookShiftLockCharacter)
if player.Character then task.spawn(hookShiftLockCharacter, player.Character) end
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.ButtonX then
		setShiftLock(not shiftLocked)
		return
	end
	if processed then return end
	if input.KeyCode == Enum.KeyCode.LeftShift then setShiftLock(not shiftLocked) end
end)
UserInputService.GamepadConnected:Connect(refreshShiftLockLabels)
UserInputService.GamepadDisconnected:Connect(refreshShiftLockLabels)
task.spawn(function()
	local gui = player:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "ShiftLockControls"
	screen.ResetOnSpawn = false

	-- Large touch target, offset above the default mobile jump controls.
	shiftLockButton = Instance.new("TextButton")
	shiftLockButton.Name = "ToggleShiftLock"
	shiftLockButton.Size = UDim2.new(0, 160, 0, 52)
	shiftLockButton.Position = UDim2.new(1, -174, 0.5, 52)
	shiftLockButton.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	shiftLockButton.BackgroundTransparency = 0.15
	shiftLockButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	shiftLockButton.Font = Enum.Font.GothamBold
	shiftLockButton.TextScaled = true
	shiftLockButton.Text = "SHIFT LOCK"
	shiftLockButton.Visible = UserInputService.TouchEnabled
	Instance.new("UICorner", shiftLockButton).CornerRadius = UDim.new(0.3, 0)
	shiftLockButton.Activated:Connect(function() setShiftLock(not shiftLocked) end)
	shiftLockButton.Parent = screen

	-- Console hint makes the controller toggle discoverable on PS5 and Xbox.
	consoleHint = Instance.new("TextLabel")
	consoleHint.Name = "ConsoleShiftLockHint"
	consoleHint.Size = UDim2.new(0, 205, 0, 34)
	consoleHint.Position = UDim2.new(1, -220, 0.18, 0)
	consoleHint.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	consoleHint.BackgroundTransparency = 0.25
	consoleHint.TextColor3 = Color3.fromRGB(255, 255, 255)
	consoleHint.Font = Enum.Font.GothamBold
	consoleHint.TextScaled = true
	consoleHint.Visible = UserInputService.GamepadEnabled
	Instance.new("UICorner", consoleHint).CornerRadius = UDim.new(0.25, 0)
	consoleHint.Parent = screen
	screen.Parent = gui
	refreshShiftLockLabels()
end)

-- 1. Wall-jump --------------------------------------------------------------
local WALL_UP = 55      -- upward speed of the kick
local WALL_PUSH = 6     -- push away from the wall
local COOLDOWN = 0.35
local lastKick = 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function findWall(root)
	params.FilterDescendantsInstances = { player.Character }
	for _, dir in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }) do
		local hit = Workspace:Raycast(root.Position, dir * 2.5, params)
		if hit and hit.Instance:GetAttribute("WallJump") then
			return hit.Normal, hit.Instance
		end
	end
end

UserInputService.JumpRequest:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then return end
	if humanoid.FloorMaterial ~= Enum.Material.Air then return end -- only in mid-air
	if os.clock() - lastKick < COOLDOWN then return end
	local normal, wall = findWall(root)
	if normal then
		lastKick = os.clock()
		root.AssemblyLinearVelocity = Vector3.new(normal.X * WALL_PUSH, WALL_UP, normal.Z * WALL_PUSH)
		if wallJumpSuccess then wallJumpSuccess:FireServer(wall) end
	end
end)

-- 1b. Jump pads (attribute Launch) and wall-strip glow -----------------------
local courseFolder = Workspace:WaitForChild("Course", 15)
if courseFolder then
	local lastLaunch = 0
	local strips = {}
	local function hookPart(p)
		if not p:IsA("BasePart") then return end
		if p:GetAttribute("Launch") then
			p.Touched:Connect(function(hit)
				local character = player.Character
				if not character or not hit:IsDescendantOf(character) then return end
				local root = character:FindFirstChild("HumanoidRootPart")
				if not root or os.clock() - lastLaunch < 0.4 then return end
				lastLaunch = os.clock()
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(v.X, p:GetAttribute("Launch"), v.Z)
			end)
		elseif p:GetAttribute("WallStrip") then
			p.Transparency = 0.6
			table.insert(strips, p)
		end
	end
	for _, p in ipairs(courseFolder:GetDescendants()) do hookPart(p) end
	courseFolder.DescendantAdded:Connect(hookPart)
	-- wall-jump strips glow when you're within 14 studs, so you know where to kick
	task.spawn(function()
		while true do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			for _, strip in ipairs(strips) do
				local near = root and (root.Position - strip.Position).Magnitude < 14
				strip.Transparency = near and 0 or 0.6
				local light = strip:FindFirstChildOfClass("PointLight")
				if light then light.Brightness = near and 4 or 0.5 end
			end
			task.wait(0.2)
		end
	end)
end

-- 1c. Fly mode for the game's owner and the owner's Roblox friends (testing aid).
-- F key, ButtonY on controller, or the on-screen Fly button. Fly where the camera points;
-- hold jump to rise.
local FLY_NAMES = { jolpu90 = true } -- extra testers allowed by username
local function canFly()
	if FLY_NAMES[string.lower(player.Name)] then return true end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)

		if ok and rank == 255 then return true end
		-- The group owner can show up with a low rank (e.g. "Member", 1), so also check the owner directly.
		local okInfo, info = pcall(function() return game:GetService("GroupService"):GetGroupInfoAsync(game.CreatorId) end)
		if okInfo and info and info.Owner and info.Owner.Id == player.UserId then return true end
		local ok2, role = pcall(function() return player:GetRoleInGroup(game.CreatorId) end)
		return ok2 and role == "Admin"
	end
	if game.CreatorType ~= Enum.CreatorType.User then return false end
	if player.UserId == game.CreatorId then return true end
	local ok, isFriend = pcall(function() return player:IsFriendsWith(game.CreatorId) end)
	return ok and isFriend
end
if canFly() then
	local RunService = game:GetService("RunService")
	local flying, lv, att, conn = false, nil, nil, nil
	local SPEED = 60
	local button
	local function setFly(on)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if on and (not root or not humanoid) then return end
		flying = on
		if button then button.Text = on and "Fly: ON" or "Fly" end
		if conn then conn:Disconnect() conn = nil end
		if lv then lv:Destroy() lv = nil end
		if att then att:Destroy() att = nil end
		if not on then return end
		att = Instance.new("Attachment")
		att.Parent = root
		lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.MaxForce = math.huge
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VectorVelocity = Vector3.zero
		lv.Parent = root
		conn = RunService.RenderStepped:Connect(function()
			if not root.Parent then setFly(false) return end
			local move = humanoid.MoveDirection
			local look = Workspace.CurrentCamera.CFrame.LookVector
			local v = move * SPEED + Vector3.new(0, look.Y * SPEED * move.Magnitude, 0)
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or humanoid.Jump then
				v += Vector3.new(0, SPEED * 0.6, 0)
			end
			lv.VectorVelocity = v
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY then
			setFly(not flying)
		end
	end)
	player.CharacterAdded:Connect(function() setFly(false) end)
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui")
		local screen = Instance.new("ScreenGui")
		screen.Name = "CreatorFly"
		screen.ResetOnSpawn = false
		button = Instance.new("TextButton")
		button.Size = UDim2.new(0, 90, 0, 40)
		button.Position = UDim2.new(1, -100, 0.5, 0)
		button.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
		button.BackgroundTransparency = 0.3
		button.TextColor3 = Color3.fromRGB(118, 255, 3)
		button.Font = Enum.Font.GothamBold
		button.TextScaled = true
		button.Text = "Fly"
		Instance.new("UICorner", button).CornerRadius = UDim.new(0.3, 0)
		button.Parent = screen
		button.Activated:Connect(function() setFly(not flying) end)
		screen.Parent = gui
	end)
end

-- 2. Hide collected coins ---------------------------------------------------
local coins = Workspace:WaitForChild("Coins", 15)
local function hideCoin(name)
	local coin = coins and coins:FindFirstChild(name)
	if coin then
		local burst = coin:FindFirstChild("Burst") -- starter coin: the first-success burst
		if burst and burst:IsA("ParticleEmitter") and coin.Transparency < 1 then
			burst:Emit(40)
		elseif coin.Transparency < 1 and coin:IsA("BasePart") then
			-- small gold pop for every other coin
			local a = Instance.new("Attachment")
			a.WorldPosition = coin.Position
			a.Parent = Workspace.Terrain
			local pop = Instance.new("ParticleEmitter")
			pop.Enabled = false
			pop.Color = ColorSequence.new(Color3.fromRGB(255, 215, 0))
			pop.LightEmission = 1
			pop.Size = NumberSequence.new(0.5, 0)
			pop.Lifetime = NumberRange.new(0.4, 0.7)
			pop.Speed = NumberRange.new(8, 14)
			pop.SpreadAngle = Vector2.new(180, 180)
			pop.Parent = a
			pop:Emit(14)
			game:GetService("Debris"):AddItem(a, 1.5)
		end
		coin.LocalTransparencyModifier = 1
		coin.Transparency = 1 -- client-only change; other players still see their copy
	end
end
player.AttributeChanged:Connect(function(attr)
	local name = attr:match("^Coin_(.+)$")
	if name and player:GetAttribute(attr) then
		hideCoin(name)
	end
end)
for attr, value in pairs(player:GetAttributes()) do
	local name = attr:match("^Coin_(.+)$")
	if name and value then
		hideCoin(name)
	end
end

-- 5. Referral banner and neon companion skin ---------------------------------
task.spawn(function()
	local bannerEvent = ReplicatedStorage:WaitForChild("ReferralBanner", 30)
	if not bannerEvent then return end
	bannerEvent.OnClientEvent:Connect(function(text)
		local gui = player:WaitForChild("PlayerGui")
		local screen = Instance.new("ScreenGui")
		screen.Name = "ReferralBanner"
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(0.5, 0, 0.05, 0)
		l.Position = UDim2.new(0.25, 0, 0.9, 0)
		l.BackgroundColor3 = Color3.new(0, 0, 0)
		l.BackgroundTransparency = 0.4
		l.TextColor3 = Color3.fromRGB(118, 255, 3)
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.Text = text
		l.Parent = screen
		screen.Parent = gui
		task.delay(7, function() screen:Destroy() end)
	end)
end)

local NEON = Color3.fromRGB(0, 255, 200)
local function applyNeonCompanions()
	if not player:GetAttribute("NeonCompanion") then return end
	for _, model in ipairs(Workspace:GetChildren()) do
		if model:IsA("Model") and model.Name:match("^Companion_") then
			for _, part in ipairs(model:GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Material = Enum.Material.Neon -- client-only: only you see your skin
					part.Color = part.Color:Lerp(NEON, 0.5)
				end
			end
		end
	end
end
player:GetAttributeChangedSignal("NeonCompanion"):Connect(applyNeonCompanions)
task.delay(5, applyNeonCompanions) -- companions spawn a moment after join

-- 3 + 4. Boss arena lighting and the gold reward -----------------------------
local stats = player:WaitForChild("leaderstats", 30)
if not stats then return end
local tower = stats:WaitForChild("Tower")
local coinCount = stats:WaitForChild("Coins")

-- Per-tower mood, all at cyberspace night (Ambience sets Tower 1's): violet server room,
-- hot core, cold steel for the boss. Only the fill light's tint changes, so it's always readable.
local normalLight = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, OutdoorAmbient = Lighting.OutdoorAmbient }
local MOODS = {
	[2] = { Brightness = 1.1, ClockTime = 0, OutdoorAmbient = Color3.fromRGB(110, 96, 150) },
	[3] = { Brightness = 1.2, ClockTime = 0, OutdoorAmbient = Color3.fromRGB(150, 100, 85) },
	[4] = { Brightness = 1.1, ClockTime = 0, OutdoorAmbient = Color3.fromRGB(115, 118, 145) }, -- boss
}
local function updateLighting()
	local goal = MOODS[math.min(tower.Value, 4)] or normalLight
	TweenService:Create(Lighting, TweenInfo.new(2), goal):Play()
end
tower.Changed:Connect(updateLighting)
updateLighting()

local GOLD = Color3.fromRGB(255, 200, 40)
local function updateAccents()
	local total = player:GetAttribute("TotalCoins") or 55
	if coinCount.Value < total then return end
	for _, part in ipairs(Workspace:GetDescendants()) do
		if part:IsA("BasePart") and part:GetAttribute("BossAccent") then
			part.Color = GOLD
			local light = part:FindFirstChildOfClass("PointLight")
			if light then light.Color = GOLD end
		end
	end
end
coinCount.Changed:Connect(updateAccents)
tower.Changed:Connect(updateAccents)
updateAccents()
