-- GiantMouth (Script) -> put in ServerScriptService
-- Builds THE CHIPMASTER at the end of the course: a giant tech boss in a black leather jacket,
-- holding a glowing graphics card. His jaw stays shut until a player lands on the last tile of
-- the boss run (a part with attribute OpensJaw), then opens for a few seconds. Jump in to win.
--
-- Setup: put one Anchored Part named "ChipmasterSpot" in Workspace where he should stand.
-- His face points the way the Part's FRONT faces (use the Move tool and check the front arrow),
-- so turn that side toward the course.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

-- Startup guard: BuildLevel creates the spot, so give it a few seconds
local spot = Workspace:WaitForChild("ChipmasterSpot", 10)
if not spot or not spot:IsA("BasePart") then
	warn("[GiantMouth] Missing Workspace Part 'ChipmasterSpot'. The Chipmaster was not built.")
	return
end
local old = Workspace:FindFirstChild("Chipmaster")
if old then
	old:Destroy() -- never build two
end
spot.Transparency = 1
spot.CanCollide = false
local base = spot.CFrame

local SKIN = Color3.fromRGB(234, 192, 150)
local LEATHER = Color3.fromRGB(20, 20, 22)

local model = Instance.new("Model")
model.Name = "Chipmaster"

local function part(name, size, offset, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = base * offset
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props or {}) do
		p[k] = v
	end
	p.Parent = model
	return p
end

-- Body: leather jacket shoulders plus a shirt collar
part("Jacket", Vector3.new(70, 12, 36), CFrame.new(0, 6, 0), LEATHER, { Material = Enum.Material.SmoothPlastic, Reflectance = 0.15 })
part("Collar", Vector3.new(16, 12.2, 2), CFrame.new(0, 6, -17.6), Color3.fromRGB(40, 40, 40))

-- Head, built as a box with a big open mouth in the front
local jaw = part("Jaw", Vector3.new(40, 8, 40), CFrame.new(0, 16, 0), SKIN)
part("MouthBack", Vector3.new(40, 12, 4), CFrame.new(0, 26, 18), Color3.fromRGB(120, 20, 30))
part("CheekL", Vector3.new(4, 12, 40), CFrame.new(-18, 26, 0), SKIN)
part("CheekR", Vector3.new(4, 12, 40), CFrame.new(18, 26, 0), SKIN)
part("Tongue", Vector3.new(24, 1, 26), CFrame.new(0, 20.5, 4), Color3.fromRGB(200, 70, 90))
part("TopHead", Vector3.new(40, 20, 40), CFrame.new(0, 42, 0), SKIN)
part("TeethTop", Vector3.new(32, 3, 2), CFrame.new(0, 30.5, -19), Color3.new(1, 1, 1))

-- Face: black glasses, slicked-back hair
part("Glasses", Vector3.new(32, 6, 1), CFrame.new(0, 44, -20.5), Color3.new(0, 0, 0), { Reflectance = 0.4 })
part("Hair", Vector3.new(42, 5, 42), CFrame.new(0, 54, 1), Color3.fromRGB(30, 30, 30))
part("HairFront", Vector3.new(42, 4, 6), CFrame.new(0, 51, -19), Color3.fromRGB(30, 30, 30))

-- Glowing graphics card held up beside him
part("Arm", Vector3.new(8, 20, 8), CFrame.new(40, 16, -6), LEATHER)
local gpu = part("GPU", Vector3.new(20, 5, 10), CFrame.new(40, 29, -6), Color3.fromRGB(60, 60, 60))
part("GPUGlow", Vector3.new(20.2, 1, 10.2), CFrame.new(40, 29, -6), Color3.fromRGB(118, 255, 3), { Material = Enum.Material.Neon }):SetAttribute("BossAccent", true)
local light = Instance.new("PointLight")
light.Color = Color3.fromRGB(118, 255, 3)
light.Range = 30
light.Brightness = 3
light.Parent = gpu

-- Invisible win zone inside the mouth
local trigger = part("MouthTrigger", Vector3.new(30, 9, 30), CFrame.new(0, 25, 0), Color3.new(1, 1, 1), {
	Transparency = 1,
	CanCollide = false,
})

-- Name sign
local sign = Instance.new("BillboardGui")
sign.Size = UDim2.fromOffset(400, 80)
sign.StudsOffsetWorldSpace = Vector3.new(0, 64, 0)
sign.AlwaysOnTop = false
sign.Adornee = jaw
local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.Text = "THE CHIPMASTER"
label.TextColor3 = Color3.fromRGB(118, 255, 3)
label.TextStrokeTransparency = 0
label.Font = Enum.Font.GothamBlack
label.TextScaled = true
label.Parent = sign
sign.Parent = jaw

model.PrimaryPart = jaw
model.Parent = Workspace

-- Jaw: shut by default. Landing on the last tile of the boss run (attribute OpensJaw)
-- opens it for OPEN_SECONDS, then it snaps shut again.
local OPEN_SECONDS = 4
local open = jaw.CFrame
local shut = open * CFrame.new(0, 7, 0)
local jawOpen = false
jaw.CFrame = shut
local chomp = Instance.new("Sound")
chomp.SoundId = "rbxasset://sounds/swordlunge.wav" -- built into the Roblox client, not an uploaded asset
chomp.Volume = 1
chomp.RollOffMaxDistance = 300
chomp.Parent = jaw

local openToken = 0
local function openJaw()
	openToken += 1
	local token = openToken
	if not jawOpen then
		jawOpen = true
		TweenService:Create(jaw, TweenInfo.new(0.5), { CFrame = open }):Play()
	end
	task.delay(OPEN_SECONDS, function()
		if token ~= openToken then return end -- someone re-opened it meanwhile
		jawOpen = false
		chomp:Play()
		TweenService:Create(jaw, TweenInfo.new(0.3, Enum.EasingStyle.Back), { CFrame = shut }):Play()
	end)
end

local course = Workspace:WaitForChild("Course", 10)
if course then
	local function hook(p)
		if p:IsA("BasePart") and p:GetAttribute("OpensJaw") then
			p.Touched:Connect(function(hit)
				if Players:GetPlayerFromCharacter(hit.Parent) then
					openJaw()
				end
			end)
		end
	end
	for _, p in ipairs(course:GetChildren()) do hook(p) end
	course.ChildAdded:Connect(hook)
end

-- GPU slowly pulses
task.spawn(function()
	while true do
		TweenService:Create(light, TweenInfo.new(1), { Brightness = 6 }):Play()
		task.wait(1)
		TweenService:Create(light, TweenInfo.new(1), { Brightness = 1 }):Play()
		task.wait(1)
	end
end)

-- Winning
local winners = {}
trigger.Touched:Connect(function(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if not player or winners[player] or not jawOpen then return end
	winners[player] = true

	local stats = player:FindFirstChild("leaderstats")

	-- Win screen for the winner: time and coins
	local started = player:GetAttribute("StartTime")
	local seconds = started and math.floor(os.clock() - started) or 0
	local coinsNow = stats and stats.Coins.Value or 0
	local total = player:GetAttribute("TotalCoins") or 54
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui and not playerGui:FindFirstChild("WinScreen") then
		local screen = Instance.new("ScreenGui")
		screen.Name = "WinScreen"
		screen.ResetOnSpawn = false
		local panel = Instance.new("TextLabel")
		panel.Size = UDim2.new(0.6, 0, 0.4, 0)
		panel.Position = UDim2.new(0.2, 0, 0.3, 0)
		panel.BackgroundColor3 = Color3.new(0, 0, 0)
		panel.BackgroundTransparency = 0.2
		panel.TextColor3 = Color3.fromRGB(118, 255, 3)
		panel.Font = Enum.Font.GothamBlack
		panel.TextScaled = true
		panel.TextWrapped = true
		panel.Text = ("YOU BEAT THE CHIPMASTER!\nTime: %d:%02d\nCoins: %d / %d\n\nThe city's lights are yours again."):format(seconds // 60, seconds % 60, coinsNow, total)
		panel.Parent = screen
		screen.Parent = playerGui
		task.delay(8, function() screen:Destroy() end)
	end

	-- Banner for everyone (replaces the deprecated Message object)
	local text = player.DisplayName .. " jumped into THE CHIPMASTER's mouth and won!"
	for _, p in ipairs(Players:GetPlayers()) do
		local gui = p:FindFirstChildOfClass("PlayerGui")
		if gui then
			local screen = Instance.new("ScreenGui")
			screen.Name = "ChipmasterWin"
			screen.ResetOnSpawn = false
			local banner = Instance.new("TextLabel")
			banner.Size = UDim2.new(0.8, 0, 0.08, 0)
			banner.Position = UDim2.new(0.1, 0, 0.15, 0)
			banner.BackgroundColor3 = Color3.new(0, 0, 0)
			banner.BackgroundTransparency = 0.3
			banner.TextColor3 = Color3.fromRGB(118, 255, 3)
			banner.Font = Enum.Font.GothamBlack
			banner.TextScaled = true
			banner.Text = text
			banner.Parent = screen
			screen.Parent = gui
			task.delay(4, function() screen:Destroy() end)
		end
	end
	-- One win per session, so standing in the mouth can't farm coins
end)
-- Boss taunt: entering the arena (checkpoint "4") shows a line above The Chipmaster,
-- only to that player, for 3 seconds. No voice, no name.
local TAUNT = "You want the prototype? You'll have to go through me."
local taunted = {}
local checkpoints = Workspace:FindFirstChild("Checkpoints")
local arena = checkpoints and checkpoints:WaitForChild("4", 10)
if arena and arena:IsA("BasePart") then
	arena.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then return end
		local now = os.clock()
		if taunted[player] and now - taunted[player] < 30 then return end -- not every step
		taunted[player] = now
		local gui = player:FindFirstChildOfClass("PlayerGui")
		if not gui then return end
		local board = Instance.new("BillboardGui") -- in PlayerGui, so only this player sees it
		board.Name = "ChipmasterTaunt"
		board.Adornee = jaw
		board.Size = UDim2.fromOffset(600, 90)
		board.StudsOffsetWorldSpace = Vector3.new(0, 48, 0)
		board.ResetOnSpawn = false
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundColor3 = Color3.new(0, 0, 0)
		l.BackgroundTransparency = 0.3
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.TextWrapped = true
		l.Text = TAUNT
		l.Parent = board
		board.Parent = gui
		task.delay(3, function() board:Destroy() end)
	end)
end

-- The prototype: touching the chip after jumping into the mouth gives the "Chip Thief"
-- title on the leaderboard and a green neon trail.
local GREEN = Color3.fromRGB(118, 255, 3)
local thieves = {}

local function addTrail(character)
	local root = character and character:WaitForChild("HumanoidRootPart", 5)
	if not root or root:FindFirstChild("ChipTrail") then return end
	local a0 = Instance.new("Attachment")
	a0.Name = "ChipTrailTop"
	a0.Position = Vector3.new(0, 1, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "ChipTrailBottom"
	a1.Position = Vector3.new(0, -1, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "ChipTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(GREEN)
	trail.LightEmission = 1
	trail.Lifetime = 0.6
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Parent = root
end

local function showChipText(player)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then return end
	local screen = Instance.new("ScreenGui")
	screen.Name = "PrototypeAcquired"
	screen.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(0.7, 0, 0.1, 0)
	l.Position = UDim2.new(0.15, 0, 0.75, 0)
	l.BackgroundColor3 = Color3.new(0, 0, 0)
	l.BackgroundTransparency = 0.25
	l.TextColor3 = GREEN
	l.Font = Enum.Font.GothamBlack
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = "Prototype acquired. The Chipmaster is not amused."
	l.Parent = screen
	screen.Parent = gui
	task.delay(6, function() screen:Destroy() end)
end

local function onChipTouched(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if not player or not winners[player] or thieves[player] then return end -- must be inside the mouth first
	thieves[player] = true
	showChipText(player)
	local stats = player:FindFirstChild("leaderstats")
	local title = stats and stats:FindFirstChild("Title")
	if title then title.Value = "Chip Thief" end
	player:SetAttribute("ChipThief", true)
	addTrail(player.Character)
	player.CharacterAdded:Connect(addTrail)
end

local chip = Workspace:WaitForChild("PrototypeChip", 10)
if chip then
	chip.Touched:Connect(onChipTouched)
	for _, d in ipairs(chip:GetDescendants()) do
		if d:IsA("BasePart") then d.Touched:Connect(onChipTouched) end
	end
	-- slow spin so it reads as a pickup
	local spin = Instance.new("NumberValue")
	local baseCF = chip.CFrame
	spin.Changed:Connect(function(v)
		chip.CFrame = baseCF * CFrame.Angles(0, math.rad(v), 0)
		local core = chip:FindFirstChild("PrototypeChipCore")
		if core then core.CFrame = chip.CFrame end
	end)
	TweenService:Create(spin, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Value = 360 }):Play()
else
	warn("[GiantMouth] PrototypeChip not found.")
end

Players.PlayerRemoving:Connect(function(player)
	winners[player] = nil
	thieves[player] = nil
	taunted[player] = nil
end)
