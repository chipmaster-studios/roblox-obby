-- Floor2 (Script) -> put in ServerScriptService
-- Floor 2 "Storm Harbor" (FLOOR2-DESIGN.md). Self-contained so Floor 1 and its boss are untouched:
--   * builds Workspace.Course.Floor2 from ReplicatedStorage.Floor2Levels (+ ObstacleLibrary)
--   * the Lift hub (choose a companion if you've collected 25 coins), 18 levels, Boss 2
--   * its own checkpoints (part attribute CP2), fall reset, coins (player attr F2Coin_*), HUD text
--     and saved progress (DataStore "ObbyFloor2")
-- Entry: touching the prototype chip on Floor 1 (player attribute ChipThief) opens the Lift.
-- Player attribute Floor = 2 while on Floor 2; GameManager leaves those players alone.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")

local okL, Levels = pcall(require, ReplicatedStorage:WaitForChild("Floor2Levels", 10))
local okLib, Library = pcall(require, ReplicatedStorage:WaitForChild("ObstacleLibrary", 10))
if not okL or type(Levels) ~= "table" or not okLib then
	warn("[Floor2] Floor2Levels or ObstacleLibrary failed to load: " .. tostring(Levels) .. " / " .. tostring(Library))
	return
end
local CPS = Levels.Checkpoints
local BOSS_LEVEL = #Levels + 1
local DANGER = Color3.fromRGB(255, 35, 35)
local TEAL = Color3.fromRGB(0, 200, 180)

local course = Workspace:WaitForChild("Course", 15) or Instance.new("Folder", Workspace)
course.Name = "Course"
local root = course:FindFirstChild("Floor2")
local fresh = root == nil
if fresh then
	root = Instance.new("Folder")
	root.Name = "Floor2"
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then p[k] = v end
	end
	p.Parent = props.Parent or root
	return p
end

local function sign(parent, text, color, size)
	local g = Instance.new("BillboardGui")
	g.Size, g.StudsOffset, g.MaxDistance = size or UDim2.fromOffset(300, 50), Vector3.new(0, 4, 0), 120
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.TextScaled = UDim2.fromScale(1, 1), 1, true
	l.Font, l.TextStrokeTransparency, l.TextColor3 = Enum.Font.GothamBold, 0, color or Color3.new(1, 1, 1)
	l.Text = text
	l.Parent = g
	g.Parent = parent
	return l
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
local hubPad
if fresh then
	-- one big sea surface under everything (visual only)
	local minP, maxP = Levels.Origin, Levels.Origin
	for _, level in ipairs(Levels) do
		for _, pos in ipairs(level.PlatformPositions) do
			minP = Vector3.new(math.min(minP.X, pos.X), 0, math.min(minP.Z, pos.Z))
			maxP = Vector3.new(math.max(maxP.X, pos.X), 0, math.max(maxP.Z, pos.Z))
		end
	end
	local mid = (minP + maxP) / 2
	local span = math.max(maxP.X - minP.X, maxP.Z - minP.Z) + 600
	part({ Name = "StormSea", Size = Vector3.new(math.min(span, 2048), 1, math.min(span, 2048)),
		Position = Vector3.new(mid.X, Levels.Origin.Y - 30, mid.Z), Color = Color3.fromRGB(30, 70, 95),
		Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false })

	-- The Lift hub
	hubPad = part({ Name = "LiftHub", Size = Vector3.new(Levels.HubSize, 1, Levels.HubSize), Position = Levels.Origin,
		Color = Color3.fromRGB(90, 100, 110), Material = Enum.Material.DiamondPlate })
	hubPad:SetAttribute("CP2", Levels.AreaPadCP[1])
	part({ Name = "LiftStripe", Size = Vector3.new(Levels.HubSize, 0.2, 1.2), Position = Levels.Origin + Vector3.new(0, 0.6, Levels.HubSize / 2 - 1),
		Color = TEAL, Material = Enum.Material.Neon, CanCollide = false })
	for _, r in ipairs({ { Vector3.new(Levels.HubSize, 4, 0.4), Vector3.new(0, 2.5, -Levels.HubSize / 2) },
		{ Vector3.new(0.4, 4, Levels.HubSize), Vector3.new(Levels.HubSize / 2, 2.5, 0) },
		{ Vector3.new(0.4, 4, Levels.HubSize), Vector3.new(-Levels.HubSize / 2, 2.5, 0) } }) do
		part({ Name = "HubRail", Size = r[1], Position = Levels.Origin + r[2], Color = TEAL, Material = Enum.Material.Glass, Transparency = 0.6 })
	end
	sign(part({ Name = "HubSign", Size = Vector3.new(1, 1, 1), Position = Levels.Origin + Vector3.new(0, 6, -6), Transparency = 1, CanCollide = false }),
		"THE LIFT · Floor 2: Storm Harbor", TEAL)

	-- Levels
	for g, level in ipairs(Levels) do
		local folder = Instance.new("Folder")
		folder.Name = ("F2Level%02d"):format(g)
		for i, el in ipairs(level.Elements) do
			local entry = Library[el.Name]
			local ok, m = pcall(entry.BuildFunction, el.Params)
			if ok and typeof(m) == "Instance" then
				m.Name = ("%02d_%s"):format(i, el.Name)
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						d:SetAttribute("F2Level", g)
						-- Floor 2 checkpoint indexes are separate from Floor 1's
						if d:GetAttribute("CP") then d:SetAttribute("CP2", d:GetAttribute("CP")); d:SetAttribute("CP", nil) end
					end
				end
				m.Parent = folder
			else
				warn(("[Floor2] Level %d: module '%s' failed to build: %s"):format(g, el.Name, tostring(m)))
			end
		end
		folder.Parent = root
		for n, pos in ipairs(level.CoinPositions) do
			part({ Name = ("F2Coin_%d_%d"):format(g, n), Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 215, 0),
				Material = Enum.Material.Neon, CanCollide = false })
		end
	end
	root.Parent = course
end
hubPad = hubPad or root:FindFirstChild("LiftHub")

---------------------------------------------------------------------------
-- Progress, HUD and saving
---------------------------------------------------------------------------
local okStore, store = pcall(function() return DataStoreService:GetDataStore("ObbyFloor2") end)
local loaded = {}

local function save(player)
	if not okStore or not loaded[player] then return end
	local got = {}
	for attr, v in pairs(player:GetAttributes()) do
		local name = attr:match("^F2Coin_(.+)$")
		if name and v then table.insert(got, name) end
	end
	local data = { Unlocked = player:GetAttribute("F2Unlocked") == true, In = player:GetAttribute("Floor") == 2,
		CP = player:GetAttribute("F2CP") or 1, Coins = got, Companion = player:GetAttribute("Companion2"),
		Done = player:GetAttribute("StormBreaker") == true }
	pcall(function() store:SetAsync("p_" .. player.UserId, data) end)
end

local function hud(player)
	if player:GetAttribute("Floor") ~= 2 then return end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local screen = gui and gui:FindFirstChild("ObbyUI")
	if not screen then return end
	local level = player:GetAttribute("F2Level") or 1
	local tl, ll, cl, bar = screen:FindFirstChild("TowerLabel"), screen:FindFirstChild("LevelLabel"), screen:FindFirstChild("CoinLabel"), screen:FindFirstChild("ProgressBar")
	local boss = level >= BOSS_LEVEL
	if tl then tl.Text = boss and "Floor 2: The Beacon Engine" or ("Floor 2: %s"):format(Levels.AreaNames[Levels[level].Area]) end
	if ll then ll.Text = boss and "Floor 2 / 10 · Final climb" or ("Floor 2 / 10 · Level %d"):format((level - 1) % 6 + 1) end
	if cl then cl.Text = ("Coins: %d / %d"):format(player:GetAttribute("F2Coins") or 0, Levels.TotalCoins) end
	if bar then
		local done = math.min(level, #Levels)
		bar.Fill.Size = UDim2.new(done / #Levels, 0, 1, 0)
		local t = bar:FindFirstChildOfClass("TextLabel")
		if t then t.Text = boss and "Boss" or ("Level %d / %d"):format(done, #Levels) end
	end
end

-- One respawn move per character at a time; the client moves itself (see GameManager's ObbyRespawn).
local respawnEvent = ReplicatedStorage:WaitForChild("ObbyRespawn", 10)
local moving = setmetatable({}, { __mode = "k" })
local function moveCharacter(player, character, hrp, target)
	if moving[character] and os.clock() - moving[character] < 1.5 then return end
	moving[character] = os.clock()
	if respawnEvent then respawnEvent:FireClient(player, target) end
	hrp.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
	task.delay(0.7, function()
		if hrp.Parent and (hrp.Position - target.Position).Magnitude > 8 then
			if respawnEvent then respawnEvent:FireClient(player, target) end
			hrp.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(target)
		end
	end)
end

local function sendToCP(player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local info = CPS[player:GetAttribute("F2CP") or 1]
	if not hrp or not info then return end
	local target = CFrame.new(info.Pos + Vector3.new(0, 4, 0))
	moveCharacter(player, character, hrp, target)
end

local function enterFloor2(player)
	player:SetAttribute("F2Unlocked", true)
	player:SetAttribute("Floor", 2)
	player:SetAttribute("F2CP", player:GetAttribute("F2CP") or 1)
	player:SetAttribute("F2Level", CPS[player:GetAttribute("F2CP")].Level)
	sendToCP(player)
	hud(player)
	task.spawn(save, player)
end

local function addTrail(character)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp or hrp:FindFirstChild("StormTrail") then return end
	local a0 = Instance.new("Attachment", hrp); a0.Position = Vector3.new(0, 1, 0)
	local a1 = Instance.new("Attachment", hrp); a1.Position = Vector3.new(0, -1, 0)
	local trail = Instance.new("Trail")
	trail.Name = "StormTrail"
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(TEAL)
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.Parent = hrp
end

local function setup(player)
	local data
	if okStore then
		local ok, d = pcall(function() return store:GetAsync("p_" .. player.UserId) end)
		data = ok and type(d) == "table" and d or nil
	end
	if data then
		player:SetAttribute("F2CP", math.clamp(tonumber(data.CP) or 1, 1, #CPS))
		local n = 0
		for _, name in ipairs(data.Coins or {}) do
			if type(name) == "string" then player:SetAttribute("F2Coin_" .. name, true); n += 1 end
		end
		player:SetAttribute("F2Coins", n)
		if type(data.Companion) == "string" then player:SetAttribute("Companion2", data.Companion) end
		if data.Done then player:SetAttribute("StormBreaker", true) end
		if data.Unlocked then player:SetAttribute("F2Unlocked", true) end
	end
	loaded[player] = true
	player:SetAttribute("F2Coins", player:GetAttribute("F2Coins") or 0)
	player:SetAttribute("F2TotalCoins", Levels.TotalCoins)

	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("StormBreaker") then task.spawn(addTrail, character) end
		if player:GetAttribute("Floor") == 2 then
			character:WaitForChild("HumanoidRootPart", 5)
			task.wait(0.1)
			sendToCP(player)
		end
	end)
	-- Beating Floor 1 opens the Lift: either the boss win screen appearing (GiantMouth adds a
	-- "WinScreen" GUI when you jump into the mouth) or touching the prototype chip (ChipThief).
	local leaving = false
	local function floor1Cleared()
		if leaving or player:GetAttribute("Floor") == 2 then return end
		leaving = true
		player:SetAttribute("F2Unlocked", true)
		task.spawn(save, player)
		local gui = player:FindFirstChildOfClass("PlayerGui")
		if gui then
			local s = Instance.new("ScreenGui")
			s.Name, s.ResetOnSpawn = "LiftNotice", false
			local l = Instance.new("TextLabel")
			l.Size, l.Position = UDim2.new(0.6, 0, 0.07, 0), UDim2.new(0.2, 0, 0.82, 0)
			l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.3, TEAL
			l.Font, l.TextScaled = Enum.Font.GothamBold, true
			l.Text = "Floor 2 unlocked! The Lift is taking you up..."
			l.Parent = s
			s.Parent = gui
			task.delay(8, function() s:Destroy() end)
		end
		task.wait(6) -- let the Floor 1 win screen play
		leaving = false
		if player.Parent then enterFloor2(player) end
	end
	player:GetAttributeChangedSignal("ChipThief"):Connect(function()
		if player:GetAttribute("ChipThief") then floor1Cleared() end
	end)
	task.spawn(function()
		local gui = player:WaitForChild("PlayerGui", 20)
		if not gui then return end
		gui.ChildAdded:Connect(function(c)
			if c.Name == "WinScreen" then floor1Cleared() end
		end)
	end)
	for _, a in ipairs({ "F2Level", "F2Coins", "Floor" }) do
		player:GetAttributeChangedSignal(a):Connect(function() hud(player) end)
	end
	-- returning players who left while on Floor 2 start back there
	if data and data.In and data.Unlocked then
		task.wait(1)
		if player.Parent then enterFloor2(player) end
	end
	local stats = player:WaitForChild("leaderstats", 10)
	if stats and player:GetAttribute("StormBreaker") and stats:FindFirstChild("Title") then stats.Title.Value = "Storm Breaker" end
	if player:GetAttribute("StormBreaker") and player.Character then task.spawn(addTrail, player.Character) end
end
Players.PlayerAdded:Connect(setup)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(setup, p) end
Players.PlayerRemoving:Connect(function(p) save(p); loaded[p] = nil end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(save, p) end
	task.wait(2)
end)

-- Studio / owner shortcut for testing: chat "/floor2"
local function trusted(player)
	if RunService:IsStudio() then return true end
	return (function()
		if game.CreatorType == Enum.CreatorType.Group then
			local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)

			if ok and rank == 255 then return true end
			-- The group owner can show up with a low rank (e.g. "Member", 1), so also check the owner directly.
			local okInfo, info = pcall(function() return game:GetService("GroupService"):GetGroupInfoAsync(game.CreatorId) end)
			if okInfo and info and info.Owner and info.Owner.Id == player.UserId then return true end
			local ok2, role = pcall(function() return player:GetRoleInGroup(game.CreatorId) end)
			return ok2 and role == "Admin"
		end
		return player.UserId == game.CreatorId
	end)()
end
Players.PlayerAdded:Connect(function(player)
	player.Chatted:Connect(function(msg)
		if msg == "/floor2" and trusted(player) then enterFloor2(player) end
	end)
end)

-- Lift portal beside the Floor 1 boss arena pad: takes anyone who has unlocked Floor 2 (or the
-- owner) back up to Floor 2.
task.spawn(function()
	local cps = Workspace:WaitForChild("Checkpoints", 20)
	local arena = cps and cps:WaitForChild("4", 20)
	if not arena or Workspace:FindFirstChild("LiftPortal") then return end
	local portal = part({ Name = "LiftPortal", Size = Vector3.new(6, 0.6, 6),
		CFrame = arena.CFrame * CFrame.new(-arena.Size.X / 2 + 3.5, arena.Size.Y / 2 + 0.3, arena.Size.Z / 2 - 3.5),
		Color = TEAL, Material = Enum.Material.Neon, CanCollide = false, Parent = Workspace })
	sign(portal, "Lift to Floor 2 (after you beat Floor 1)", TEAL, UDim2.fromOffset(260, 40))
	portal.Touched:Connect(function(hit)
		local c = hit and hit.Parent
		local p = c and Players:GetPlayerFromCharacter(c)
		if p and p:GetAttribute("Floor") ~= 2 and (p:GetAttribute("F2Unlocked") or trusted(p)) then enterFloor2(p) end
	end)
end)

-- owner checkpoint jump on Floor 2 (same RemoteEvent as Floor 1, created by GameManager)
task.spawn(function()
	local ev = ReplicatedStorage:WaitForChild("OwnerCheckpoint", 30)
	if not ev then return end
	ev.OnServerEvent:Connect(function(player, step)
		if player:GetAttribute("Floor") ~= 2 or not trusted(player) then return end
		if step ~= 1 and step ~= -1 then return end
		local cp = math.clamp((player:GetAttribute("F2CP") or 1) + step, 1, #CPS)
		player:SetAttribute("F2CP", cp)
		player:SetAttribute("F2Level", CPS[cp].Level)
		sendToCP(player)
		task.spawn(save, player)
	end)
end)

local function playerOf(hit)
	local c = hit and hit.Parent
	local p = c and Players:GetPlayerFromCharacter(c)
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if p and h and h.Health > 0 and p:GetAttribute("Floor") == 2 then return p end
end

-- checkpoints (next in order only, unless trusted), coins, level tracking
local function hook(d)
	if not d:IsA("BasePart") then return end
	local cp = d:GetAttribute("CP2")
	if cp then
		d.Touched:Connect(function(hit)
			local p = playerOf(hit)
			if not p then return end
			local cur = p:GetAttribute("F2CP") or 1
			if cp <= cur or (cp ~= cur + 1 and not trusted(p)) then return end
			p:SetAttribute("F2CP", cp)
			p:SetAttribute("F2Level", CPS[cp].Level)
			task.spawn(save, p)
		end)
	elseif d.Name:match("^F2Coin_") then
		d.Touched:Connect(function(hit)
			local p = playerOf(hit)
			local key = d.Name
			if not p or p:GetAttribute(key) then return end
			p:SetAttribute(key, true)
			p:SetAttribute("F2Coins", (p:GetAttribute("F2Coins") or 0) + 1)
		end)
	end
end
for _, d in ipairs(root:GetDescendants()) do hook(d) end
root.DescendantAdded:Connect(hook)

-- falling: below the checkpoint's DeathY sends you back to it
task.spawn(function()
	while true do
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("Floor") == 2 then
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local info = CPS[p:GetAttribute("F2CP") or 1]
				local deathY = info and info.DeathY or -50
				if info and info.Level == BOSS_LEVEL then deathY = Levels.Boss.DeathY end
				if hrp and hrp.Position.Y < deathY then sendToCP(p) end
			end
		end
		task.wait(0.1)
	end
end)

---------------------------------------------------------------------------
-- The Lift: choose a companion for Floor 2 (needs 25 coins collected on Floor 1; free, no Robux)
---------------------------------------------------------------------------
local function liftBot(name, offset, perk)
	local cf = CFrame.new(Levels.Origin + offset + Vector3.new(0, 0.5, 0))
	local body = part({ Name = "Lift_" .. name, Size = Vector3.new(2, 2.6, 1.4), CFrame = cf * CFrame.new(0, 1.3, 0),
		Color = TEAL, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part({ Name = "Lift_" .. name .. "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = cf * CFrame.new(0, 3.4, 0),
		Color = Color3.fromRGB(230, 240, 240), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	sign(body, name .. ": " .. perk, Color3.fromRGB(200, 255, 250), UDim2.fromOffset(240, 36))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "Choose " .. name, "Needs 25 coins", 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	prompt.Triggered:Connect(function(player)
		local stats = player:FindFirstChild("leaderstats")
		local coins = stats and stats:FindFirstChild("Coins") and stats.Coins.Value or 0
		local gui = player:FindFirstChildOfClass("PlayerGui")
		local msg
		if coins >= 25 then
			player:SetAttribute("Companion2", name)
			msg = name .. " joins you for Floor 2."
			task.spawn(save, player)
		else
			msg = ("You need 25 coins from Floor 1 (you have %d)."):format(coins)
		end
		if gui then
			local s = gui:FindFirstChild("LiftMsg") or Instance.new("ScreenGui")
			s.Name, s.ResetOnSpawn = "LiftMsg", false
			s:ClearAllChildren()
			local l = Instance.new("TextLabel")
			l.Size, l.Position = UDim2.new(0.5, 0, 0.06, 0), UDim2.new(0.25, 0, 0.62, 0)
			l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.4, Color3.new(1, 1, 1)
			l.Font, l.TextScaled, l.Text = Enum.Font.GothamBold, true, msg
			l.Parent = s
			s.Parent = gui
			task.delay(3, function() if s.Parent then s:Destroy() end end)
		end
	end)
end
if fresh then
	liftBot("Pixel", Vector3.new(-6, 0, -6), "gates stay open 9 s")
	liftBot("Volt", Vector3.new(6, 0, -6), "double jump lasts 14 s")
end

---------------------------------------------------------------------------
-- Boss 2: The Beacon Engine
---------------------------------------------------------------------------
local B = Levels.Boss
local C = B.Center
local F = B.Dir
local R = Vector3.new(F.Z, 0, -F.X)
local base = B.PadTop
local bossFolder = root:FindFirstChild("Boss2") or Instance.new("Folder")
bossFolder.Name = "Boss2"
local function bp(props) props.Parent = bossFolder; return part(props) end

local switches, landings, door, beam, lampHead, tide, finish = {}, {}, nil, nil, nil, nil, nil
local TIER_RISE, STEPS, RADIUS = 14, 24, 17
local function stepPos(i) -- spiral step i (0-based), counter-clockwise around the tower from the bridge side
	local a = math.rad(180 + i * 15)
	return C + (F * math.cos(a) + R * math.sin(a)) * RADIUS + Vector3.new(0, (i + 1) * TIER_RISE / STEPS, 0)
end

-- start pad (a checkpoint) and the bridge to the island
local pad = bp({ Name = "Boss2Pad", Size = Vector3.new(12, 1, 12), Position = B.PadPos, Color = Color3.fromRGB(60, 70, 80), Material = Enum.Material.Slate })
pad:SetAttribute("CP2", B.CP)
bp({ Name = "Boss2Bridge", Size = (F.Z ~= 0) and Vector3.new(8, 1, 14) or Vector3.new(14, 1, 8),
	Position = B.PadPos + F * 13, Color = Color3.fromRGB(120, 90, 60), Material = Enum.Material.WoodPlanks })
local island = bp({ Name = "Island", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 64, 64),
	CFrame = CFrame.new(C - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(85, 85, 90), Material = Enum.Material.Slate })
local _ = island
bp({ Name = "BeaconTower", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3 * TIER_RISE + 14, 18, 18),
	CFrame = CFrame.new(C + Vector3.new(0, (3 * TIER_RISE + 14) / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(230, 230, 235), Material = Enum.Material.Concrete })
for i = 0, 3 * STEPS - 1 do
	local pos = stepPos(i)
	local look = CFrame.lookAt(pos, Vector3.new(C.X, pos.Y, C.Z))
	bp({ Name = "Step", Size = Vector3.new(4.8, 1, 8), CFrame = look * CFrame.new(0, -0.5, 0),
		Color = (i % STEPS == STEPS - 1) and Color3.fromRGB(200, 255, 255) or Color3.fromRGB(110, 115, 125), Material = Enum.Material.Slate })
end
-- landing with a switch at ground level (tier 1, held by your companion) and after each spiral turn
for tier = 1, 3 do
	local pos = (tier == 1) and (C - F * 26 + R * 8) or stepPos(tier == 2 and STEPS - 1 or 2 * STEPS - 1)
	local top = (tier == 1) and base or pos.Y
	local sw = bp({ Name = "Switch" .. tier, Size = Vector3.new(2.4, 3, 2.4), Position = Vector3.new(pos.X, top + 1.5, pos.Z) + ((tier == 1) and Vector3.zero or (pos - Vector3.new(C.X, pos.Y, C.Z)).Unit * 3),
		Color = DANGER, Material = Enum.Material.Neon, CanCollide = false })
	switches[tier] = { part = sw, at = -math.huge }
	landings[tier] = (tier == 1) and Vector3.new(C.X, base, C.Z) - F * 24 or Vector3.new(pos.X, top, pos.Z)
end
-- top landing, exit door and the finish
local topPos = stepPos(3 * STEPS - 1)
door = bp({ Name = "ExitDoor", Size = Vector3.new(6, 8, 1), CFrame = CFrame.lookAt(topPos + Vector3.new(0, 4, 0), Vector3.new(C.X, topPos.Y + 4, C.Z)) * CFrame.new(0, 0, 4.5),
	Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal })
local outward = (topPos - Vector3.new(C.X, topPos.Y, C.Z)).Unit
finish = bp({ Name = "StormFinish", Size = Vector3.new(10, 1, 10), Position = topPos + outward * 12 - Vector3.new(0, 0.5, 0), Color = TEAL, Material = Enum.Material.Neon })
bp({ Name = "FinishWalk", Size = Vector3.new(4, 1, 6), CFrame = CFrame.lookAt(topPos + outward * 6 - Vector3.new(0, 0.5, 0), topPos + outward * 12 - Vector3.new(0, 0.5, 0)), Color = Color3.fromRGB(110, 115, 125), Material = Enum.Material.Slate })
door.CFrame = CFrame.lookAt(topPos + outward * 4 + Vector3.new(0, 4, 0), topPos + outward * 10 + Vector3.new(0, 4, 0))
door.Size = Vector3.new(5, 8, 1)
sign(finish, "STORM BREAKER", TEAL)
lampHead = bp({ Name = "LampHead", Shape = Enum.PartType.Ball, Size = Vector3.new(8, 8, 8), Position = C + Vector3.new(0, 3 * TIER_RISE + 18, 0),
	Color = Color3.fromRGB(200, 255, 255), Material = Enum.Material.Neon, CanCollide = false })
beam = bp({ Name = "Searchlight", Size = Vector3.new(4, 4, 90), CFrame = CFrame.new(lampHead.Position), Color = Color3.fromRGB(200, 255, 255),
	Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false })
tide = bp({ Name = "Tide", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 66, 66), CFrame = CFrame.new(C + Vector3.new(0, -1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	Color = Color3.fromRGB(40, 110, 140), Material = Enum.Material.Glass, Transparency = 0.4, CanCollide = false, CanTouch = false, CanQuery = false })
bossFolder.Parent = root

-- companion holds switch 1
do
	local body = bp({ Name = "BossHelper", Size = Vector3.new(2, 2.6, 1.4), Position = landings[1] + R * 3 + Vector3.new(0, 1.8, 0), Color = TEAL, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.RequiresLineOfSight = "Hold switch 1", "Helper", 0, false
	prompt.Parent = body
	prompt.Triggered:Connect(function()
		body.CFrame = CFrame.new(switches[1].part.Position + R * 2)
		switches[1].at = os.clock()
	end)
end
for tier = 2, 3 do
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.RequiresLineOfSight = "Throw switch", "Switch " .. tier, 0, false
	prompt.Parent = switches[tier].part
	prompt.Triggered:Connect(function() switches[tier].at = os.clock() end)
end

local WINDOW = 60
local won, wonAt = false, 0
local exposure = {}
local beamDir = F
local function inArena(hrp)
	local flat = Vector3.new(hrp.Position.X - C.X, 0, hrp.Position.Z - C.Z)
	return flat.Magnitude < 40 and hrp.Position.Y > base - 6
end
local function tierOf(y) return math.clamp(math.floor((y - base) / TIER_RISE) + 1, 1, 3) end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	-- switches: lit green while within the 60 s window
	local allOn = true
	for _, s in ipairs(switches) do
		local on = now - s.at < WINDOW
		s.part.Color = on and Color3.fromRGB(60, 255, 90) or DANGER
		allOn = allOn and on
	end
	if allOn and not won then
		won, wonAt = true, now
		door.CanCollide, door.Transparency = false, 0.9
		beam.Transparency, lampHead.Color = 1, Color3.fromRGB(40, 40, 45)
	end
	if won and now - wonAt > 90 then -- reset for the next group
		won = false
		for _, s in ipairs(switches) do s.at = -math.huge end
		door.CanCollide, door.Transparency = true, 0
		beam.Transparency, lampHead.Color = 0.6, Color3.fromRGB(200, 255, 255)
	end
	-- tide: rises slowly while the lamp is on, drains after the win
	local tideY = tide.Position.Y + (won and -2 or 0.03) * dt
	tideY = math.clamp(tideY, base - 1.5, base + 2)
	tide.CFrame = CFrame.new(C.X, tideY, C.Z) * CFrame.Angles(0, 0, math.rad(90))
	if won then return end

	-- searchlight follows the nearest player in the arena, turning at most 35 deg/s
	local lamp = lampHead.Position
	local target, best
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and p:GetAttribute("Floor") == 2 and inArena(hrp) then
			local d = (hrp.Position - lamp).Magnitude
			if not best or d < best then target, best = hrp, d end
		end
	end
	if target then
		local want = (target.Position - lamp).Unit
		local angle = math.acos(math.clamp(beamDir:Dot(want), -1, 1))
		local maxTurn = math.rad(35) * dt
		if angle > maxTurn then
			local axis = beamDir:Cross(want)
			if axis.Magnitude < 1e-4 then axis = Vector3.yAxis end
			beamDir = (CFrame.fromAxisAngle(axis.Unit, maxTurn) * beamDir).Unit
		else
			beamDir = want
		end
	else
		beamDir = (CFrame.fromAxisAngle(Vector3.yAxis, math.rad(20) * dt) * beamDir).Unit
	end
	beam.CFrame = CFrame.lookAt(lamp + beamDir * 45, lamp + beamDir * 90)

	-- standing in the beam: 0.5 s warning flash, at 1 s you are knocked down one tier
	local flashing = false
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and p:GetAttribute("Floor") == 2 and inArena(hrp) then
			local rel = hrp.Position - lamp
			local along = rel:Dot(beamDir)
			local perp = (rel - beamDir * along).Magnitude
			if along > 0 and perp < 3.5 then
				exposure[p] = (exposure[p] or 0) + dt
				if exposure[p] > 0.5 then flashing = true end
				if exposure[p] >= 1 then
					exposure[p] = 0
					local t = tierOf(hrp.Position.Y)
					local dest = landings[math.max(t - 1, 1)]
					if t == 1 then dest = landings[1] end
					hrp.AssemblyLinearVelocity = Vector3.zero
					p.Character:PivotTo(CFrame.new(dest + Vector3.new(0, 4, 0)))
				end
			else
				exposure[p] = 0
			end
		end
	end
	beam.Color = (flashing and (math.floor(now * 10) % 2 == 0)) and Color3.new(1, 1, 1) or Color3.fromRGB(200, 255, 255)
end)
Players.PlayerRemoving:Connect(function(p) exposure[p] = nil end)

-- the finish: title "Storm Breaker" and a teal trail
finish.Touched:Connect(function(hit)
	local p = playerOf(hit)
	if not p or p:GetAttribute("StormBreaker") then return end
	p:SetAttribute("StormBreaker", true)
	local stats = p:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Title") then stats.Title.Value = "Storm Breaker" end
	if p.Character then task.spawn(addTrail, p.Character) end
	task.spawn(save, p)
	local gui = p:FindFirstChildOfClass("PlayerGui")
	if gui then
		local s = Instance.new("ScreenGui")
		s.Name, s.ResetOnSpawn = "StormWin", false
		local l = Instance.new("TextLabel")
		l.Size, l.Position = UDim2.new(0.6, 0, 0.12, 0), UDim2.new(0.2, 0, 0.3, 0)
		l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.35, TEAL
		l.Font, l.TextScaled = Enum.Font.GothamBold, true
		l.Text = "FLOOR 2 CLEARED · Storm Breaker"
		l.Parent = s
		s.Parent = gui
		task.delay(6, function() s:Destroy() end)
	end
end)

do
	local count = 0
	for _, d in ipairs(root:GetDescendants()) do if d:IsA("BasePart") then count += 1 end end
	print(("[Floor2] Built: %d levels, %d checkpoints, %d coins, %d parts"):format(#Levels, #CPS, Levels.TotalCoins, count))
end
