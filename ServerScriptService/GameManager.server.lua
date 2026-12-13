-- GameManager (Script) -> put in ServerScriptService
-- Handles: leaderboard (Tower, Coins), tower checkpoints, falling (DeathY), respawn,
-- one-time coins, HUD and tower-start story lines.
--
-- Checkpoints exist only at tower starts. Fall anywhere in a tower and you go back to that
-- tower's start. The boss run (Tower 4 = arena) sends you back to the arena pad.
-- Player attribute "Level" = which level you're on (1..18, 19 = boss run), used for DeathY and the HUD.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local checkpoints = Workspace:WaitForChild("Checkpoints", 10) -- "1".."3" tower pads, "4" boss arena
local coins = Workspace:WaitForChild("Coins", 10)
local course = Workspace:WaitForChild("Course", 10)
for name, found in pairs({ Checkpoints = checkpoints, Coins = coins, Course = course }) do
	if not found then
		warn("[GameManager] Missing Workspace folder '" .. name .. "'. Add BuildLevel or create it. GameManager disabled.")
		return
	end
end

local PLAYER_COLLISION_GROUP = "ObbyPlayers"
local collisionGroupRegistered = false
for _, group in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
	if group.name == PLAYER_COLLISION_GROUP then
		collisionGroupRegistered = true
		break
	end
end
if not collisionGroupRegistered then
	PhysicsService:RegisterCollisionGroup(PLAYER_COLLISION_GROUP)
end
PhysicsService:CollisionGroupSetCollidable(PLAYER_COLLISION_GROUP, PLAYER_COLLISION_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(PLAYER_COLLISION_GROUP, "Default", true)

local function loadModule(name)
	local module = ReplicatedStorage:WaitForChild(name, 10)
	if not module then
		warn("[GameManager] Missing ReplicatedStorage ModuleScript '" .. name .. "'. Running without it.")
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn("[GameManager] " .. name .. " failed to load: " .. tostring(result))
		return nil
	end
	return result
end
local Story = loadModule("Story") or {}
local Levels = loadModule("Levels") or {}
local Floor2Levels = loadModule("Floor2Levels") or {}
local PER_TOWER = Levels.LevelsPerTower or 6
local TOWERS = Levels.TowerCount or 3
local BOSS_LEVEL = TOWERS * PER_TOWER + 1
local TOTAL_COINS = Levels.TotalCoins or 54

local function firstLevel(tower)
	return (tower > TOWERS) and BOSS_LEVEL or (tower - 1) * PER_TOWER + 1
end
local function towerOf(level)
	return (level >= BOSS_LEVEL) and TOWERS + 1 or math.ceil(level / PER_TOWER)
end
local function deathY(level)
	if level >= BOSS_LEVEL then
		return Levels.Boss and Levels.Boss.DeathY or -50
	end
	return Levels[level] and Levels[level].DeathY or -50
end

-- On-screen text ----------------------------------------------------------
local function getScreen(player)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then return end
	local screen = gui:FindFirstChild("ObbyUI")
	if not screen then
		screen = Instance.new("ScreenGui")
		screen.Name = "ObbyUI"
		screen.ResetOnSpawn = false
		screen.Parent = gui
	end
	return screen
end

local function label(screen, name, size, pos, transparency)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = size
	l.Position = pos
	l.BackgroundColor3 = Color3.new(0, 0, 0)
	l.BackgroundTransparency = transparency
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextWrapped = true
	if transparency < 1 then -- soften visible boxes: rounded corners + subtle stroke
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = l
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.7
		stroke.Thickness = 1.5
		stroke.Parent = l
	end
	l.Parent = screen
	return l
end

-- Fades a text box in, holds it, then fades it out. slot/y let story and hints sit apart.
local function showText(player, text, seconds, slot, y)
	slot = slot or "Story"
	local screen = getScreen(player)
	if not screen or not text or text == "" then return end
	local old = screen:FindFirstChild(slot)
	if old then old:Destroy() end
	local l = label(screen, slot, UDim2.new(0.7, 0, 0.06, 0), UDim2.new(0.15, 0, y or 0.7, 0), 1)
	l.TextTransparency = 1
	l.Text = text
	TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 0, BackgroundTransparency = 0.4 }):Play()
	task.delay(seconds, function()
		if l.Parent then
			local fade = TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1 })
			fade:Play()
			fade.Completed:Wait()
			l:Destroy()
		end
	end)
end

-- Opening line on first spawn: one short line, gone after 3 s or as soon as the player moves.
-- Never blocks movement.
local OPENING = "Get in. Get the chip. Get out."
local function showOpening(player, character)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui or gui:FindFirstChild("Opening") then return end
	local screen = Instance.new("ScreenGui")
	screen.Name = "Opening"
	screen.ResetOnSpawn = false
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(0.5, 0, 0.06, 0)
	l.Position = UDim2.new(0.25, 0, 0.3, 0)
	l.BackgroundColor3 = Color3.new(0, 0, 0)
	l.BackgroundTransparency = 0.35
	l.TextColor3 = Color3.fromRGB(118, 255, 3)
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextWrapped = true
	l.Active = false -- clicks and touches pass through
	l.Text = OPENING
	l.Parent = screen
	screen.Parent = gui

	local gone = false
	local moveConn
	local function fadeOut()
		if gone then return end
		gone = true
		if moveConn then moveConn:Disconnect() end
		local fade = TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		screen:Destroy()
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		task.delay(0.5, function() -- ignore the spawn teleport
			if gone then return end
			moveConn = humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(function()
				if humanoid.MoveDirection.Magnitude > 0 then
					task.spawn(fadeOut)
				end
			end)
		end)
	end
	task.delay(3, fadeOut)
end

local function showStory(player, tower)
	local text = (tower > TOWERS) and Story.Boss or (Story.Towers and Story.Towers[tower])
	showText(player, text, 5)
end

-- Only real players count (companions have Humanoids too)
local function getPlayer(hit)
	local character = hit.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local player = character and Players:GetPlayerFromCharacter(character)
	if player and humanoid and humanoid.Health > 0 then
		return player, humanoid
	end
end

local function getStats(player)
	return player and player:FindFirstChild("leaderstats")
end

-- Checkpoints (Levels.Checkpoints, in course order): section pads, every level start, plus
-- a midpoint (levels 6-11) or thirds (levels 12-18). Player attribute "CP" = index reached.
local CPS = Levels.Checkpoints or {}
local function cpOf(player)
	return player:GetAttribute("CP") or 1
end
local function deathYFor(player)
	local info = CPS[cpOf(player)]
	if info and info.Tower <= TOWERS then
		return info.DeathY or (info.Pos.Y - 12) -- 12 below the lowest point since this checkpoint
	end
	return deathY(player:GetAttribute("Level") or 1)
end

-- Respawn moves. The client owns its character, so the server asks the client to move itself
-- (RemoteEvent ObbyRespawn) and moves its own copy too. Only one move per character at a time:
-- the fall check runs every 0.1 s and used to start a new move each tick while the client's old
-- falling position was still arriving, so players flickered between the fall spot and the checkpoint.
local respawnEvent = ReplicatedStorage:FindFirstChild("ObbyRespawn") or Instance.new("RemoteEvent")
respawnEvent.Name = "ObbyRespawn"
respawnEvent.Parent = ReplicatedStorage
local moving = setmetatable({}, { __mode = "k" }) -- character -> os.clock() its move started
local function moveCharacter(player, character, root, target)
	if moving[character] and os.clock() - moving[character] < 1.5 then return end
	moving[character] = os.clock()
	respawnEvent:FireClient(player, target)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(target)
	task.delay(0.7, function() -- one retry if neither move landed
		if root.Parent and (root.Position - target.Position).Magnitude > 8 then
			respawnEvent:FireClient(player, target)
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(target)
		end
	end)
end

local function sendToCheckpoint(player)
	if player:GetAttribute("Floor") == 2 then return end -- Floor2 script handles Floor 2
	local stats = getStats(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not stats or not root then return end
	local tower = stats.Tower.Value
	local info = CPS[cpOf(player)]
	local cp = checkpoints:FindFirstChild(tostring(tower))
	if info or cp then
		local target = info and CFrame.new(info.Pos + Vector3.new(0, 4, 0)) or (cp.CFrame + Vector3.new(0, 4, 0))
		-- On the Tower 1 start pad, face +Z: the arch, the path into Level 1 and the squad, instead
		-- of the back of the plaza. Position is unchanged; other checkpoints are untouched.
		local pad1 = checkpoints:FindFirstChild("1")
		if pad1 and (target.Position - pad1.Position).Magnitude < pad1.Size.X / 2 + 5 then
			target = CFrame.lookAt(target.Position, target.Position + Vector3.new(0, 0, 1))
		end
		moveCharacter(player, character, root, target)
	end
	player:SetAttribute("Level", info and info.Level or firstLevel(tower))
end

-- Saved progress: section reached + coins collected, so rejoining or a server restart
-- doesn't send you back to the start. DataStore errors (e.g. in Studio) just skip saving.
local DataStoreService = game:GetService("DataStoreService")
local okStore, progressStore = pcall(function() return DataStoreService:GetDataStore("ObbyProgress") end)
local loaded = {}
local function loadProgress(player)
	if not okStore then return nil end
	local ok, data = pcall(function() return progressStore:GetAsync("p_" .. player.UserId) end)
	return ok and type(data) == "table" and data or nil
end
local function saveProgress(player)
	if not okStore or not loaded[player] then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local got = {}
	for attr, value in pairs(player:GetAttributes()) do
		local name = attr:match("^Coin_(.+)$")
		if name and value then table.insert(got, name) end
	end
	local data = { Tower = stats.Tower.Value, CP = cpOf(player), Coins = got }
	pcall(function() progressStore:SetAsync("p_" .. player.UserId, data) end)
end

-- Players -----------------------------------------------------------------
local function setupPlayer(player)
	if player:FindFirstChild("leaderstats") then return end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- this exact name makes it show on the leaderboard

	local tower = Instance.new("IntValue")
	tower.Name = "Tower"
	tower.Value = 1
	tower.Parent = stats

	local coinCount = Instance.new("IntValue")
	coinCount.Name = "Coins"
	coinCount.Value = 0
	coinCount.Parent = stats

	local title = Instance.new("StringValue") -- earned titles, e.g. "Chip Thief" (set by GiantMouth)
	title.Name = "Title"
	title.Value = ""
	title.Parent = stats

	-- restore saved progress before the first spawn
	local saved = loadProgress(player)
	if saved then
		tower.Value = math.clamp(tonumber(saved.Tower) or 1, 1, TOWERS + 1)
		local padCP = Levels.TowerPadCP and Levels.TowerPadCP[tower.Value] or 1
		local cp = math.clamp(tonumber(saved.CP) or padCP, 1, math.max(#CPS, 1))
		if CPS[cp] then tower.Value = CPS[cp].Tower end
		player:SetAttribute("CP", cp)
		local n = 0
		for _, name in ipairs(saved.Coins or {}) do
			if type(name) == "string" then
				player:SetAttribute("Coin_" .. name, true)
				n += 1
			end
		end
		coinCount.Value = n
	end
	-- The Insider: coins count double, including ones already picked up (rebuilt from Coin_ keys)
	player:GetAttributeChangedSignal("Insider"):Connect(function()
		local got = 0
		for attr, v in pairs(player:GetAttributes()) do
			if attr:match("^Coin_") and v then got += 1 end
		end
		coinCount.Value = got * (player:GetAttribute("Insider") and 2 or 1)
	end)
	loaded[player] = true
	if not player:GetAttribute("CP") then player:SetAttribute("CP", 1) end

	stats.Parent = player
	local startInfo = CPS[cpOf(player)]
	player:SetAttribute("Level", startInfo and startInfo.Level or firstLevel(tower.Value))
	player:SetAttribute("StartTime", os.clock())
	player:SetAttribute("TotalCoins", TOTAL_COINS)

	-- HUD: "Tower 1 / 3" with the level small below, and a coin counter
	player:WaitForChild("PlayerGui", 10)
	local screen = getScreen(player)
	if screen and not screen:FindFirstChild("TowerLabel") then
		local towerLabel = label(screen, "TowerLabel", UDim2.new(0.3, 0, 0.06, 0), UDim2.new(0.35, 0, 0.01, 0), 0.5)
		local levelLabel = label(screen, "LevelLabel", UDim2.new(0.2, 0, 0.035, 0), UDim2.new(0.4, 0, 0.07, 0), 0.6)
		local coinLabel = label(screen, "CoinLabel", UDim2.new(0.16, 0, 0.045, 0), UDim2.new(0.02, 0, 0.12, 0), 0.5)
		coinLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
		-- always-visible progress: bar + "Level N / 18" under the tower label
		local TOTAL_LEVELS = PER_TOWER * TOWERS
		local barBack = Instance.new("Frame")
		barBack.Name = "ProgressBar"
		barBack.Size = UDim2.new(0.3, 0, 0.022, 0)
		barBack.Position = UDim2.new(0.35, 0, 0.11, 0)
		barBack.BackgroundColor3 = Color3.new(0, 0, 0)
		barBack.BackgroundTransparency = 0.5
		Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
		local barStroke = Instance.new("UIStroke", barBack)
		barStroke.Color, barStroke.Transparency = Color3.new(1, 1, 1), 0.7
		local barFill = Instance.new("Frame")
		barFill.Name = "Fill"
		barFill.BackgroundColor3 = Color3.fromRGB(118, 255, 3)
		barFill.Size = UDim2.new(0, 0, 1, 0)
		barFill.Parent = barBack
		Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)
		local barText = Instance.new("TextLabel")
		barText.BackgroundTransparency = 1
		barText.Size = UDim2.new(1, 0, 1, 0)
		barText.Font = Enum.Font.GothamBold
		barText.TextScaled = true
		barText.TextColor3 = Color3.new(1, 1, 1)
		barText.TextStrokeTransparency = 0.4
		barText.Parent = barBack
		barBack.Parent = screen
		local function refresh()
			if player:GetAttribute("Floor") == 2 then return end -- Floor2 script writes the HUD there
			local t = tower.Value
			local level = player:GetAttribute("Level") or 1
			-- The 3 towers are sections of Floor 1 (of 10 planned floors)
			local SECTIONS = { "Factory", "Server Room", "Core" }
			if t > TOWERS then
				towerLabel.Text = "Floor 1: The Chipmaster"
				levelLabel.Text = "Floor 1 / 10 · Final run"
			else
				towerLabel.Text = ("Floor 1: %s"):format(SECTIONS[t] or "")
				levelLabel.Text = ("Floor 1 / 10 · Level %d"):format((level - 1) % PER_TOWER + 1)
			end
			coinLabel.Text = ("Coins: %d / %d"):format(coinCount.Value, TOTAL_COINS * (player:GetAttribute("Insider") and 2 or 1))
			local done = (t > TOWERS) and TOTAL_LEVELS or math.min(level, TOTAL_LEVELS)
			barFill.Size = UDim2.new(done / TOTAL_LEVELS, 0, 1, 0)
			barText.Text = (t > TOWERS) and "Boss" or ("Level %d / %d"):format(done, TOTAL_LEVELS)
		end
		refresh()
		tower.Changed:Connect(refresh)
		coinCount.Changed:Connect(refresh)
		player:GetAttributeChangedSignal("Level"):Connect(refresh)
	end

	tower.Changed:Connect(function(value)
		showStory(player, value)
		task.spawn(saveProgress, player)
	end)

	-- First-minute onboarding, one line at a time, never blocking movement:
	-- starter coin (first success) -> "Collect 3 coins." -> 3 more coins -> keep climbing.
	local HINT_Y = 0.6
	local hinted = { first = false, three = false }
	coinCount.Changed:Connect(function(value)
		if not hinted.first and value >= 1 then
			hinted.first = true
			showText(player, "Collect 3 coins.", 5, "Hint", HINT_Y)
		elseif not hinted.three and value >= 4 then
			hinted.three = true
			showText(player, "Nice. Keep climbing. The chip is at the top.", 5, "Hint", HINT_Y)
		end
	end)

	local firstSpawn = true
	local function onCharacter(character)
		local function applyPlayerCollisionGroup(instance)
			if instance:IsA("BasePart") then
				instance.CollisionGroup = PLAYER_COLLISION_GROUP
			end
		end
		character.DescendantAdded:Connect(applyPlayerCollisionGroup)
		for _, descendant in ipairs(character:GetDescendants()) do
			applyPlayerCollisionGroup(descendant)
		end
		character:WaitForChild("HumanoidRootPart", 5)
		task.wait() -- let the character finish loading
		sendToCheckpoint(player)
		if firstSpawn then
			firstSpawn = false
			showOpening(player, character) -- no story gate on join; tower stories show on later towers
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	saveProgress(player)
	loaded[player] = nil
end)
game:BindToClose(function() -- server restart / shutdown: save everyone
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(saveProgress, player)
	end
	task.wait(3)
end)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end

local function forEachPart(folder, hook)
	local function try(child)
		if child:IsA("BasePart") then
			hook(child)
		end
	end
	-- descendants: obstacle modules are Models inside level folders
	for _, child in ipairs(folder:GetDescendants()) do
		try(child)
	end
	folder.DescendantAdded:Connect(try)
end

-- Sounds are built into the Roblox client (rbxasset://), not uploaded assets
local function addSound(part, name, id)
	if part:FindFirstChild(name) then return end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Parent = part
end

-- Tower checkpoints: reaching tower N+1's start pad moves you up ----------
Players.RespawnTime = 1.5 -- back in the game in under 2 seconds

-- Fly testers (owner, owner's friends, listed names) may skip ahead; everyone else must take
-- checkpoints in order. Cached so the friends check runs once per player.
local trustedCache = {}
local FLY_NAMES = { jolpu90 = true }
local function trusted(player)
	if trustedCache[player] == nil then
		local ok = FLY_NAMES[string.lower(player.Name)] or false
		if not ok and game.CreatorType == Enum.CreatorType.Group then
			ok = (function()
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
		elseif not ok and game.CreatorType == Enum.CreatorType.User then
			if player.UserId == game.CreatorId then
				ok = true
			else
				local fine, isFriend = pcall(function() return player:IsFriendsWith(game.CreatorId) end)
				ok = fine and isFriend or false
			end
		end
		trustedCache[player] = ok
	end
	return trustedCache[player]
end
Players.PlayerRemoving:Connect(function(player) trustedCache[player] = nil end)

-- Owner checkpoint jump: the game's owner (and Studio) can step back or forward one checkpoint
-- with the OwnerTools buttons. Floor 2 players are handled by the Floor2 script on the same event.
local ownerCP = ReplicatedStorage:FindFirstChild("OwnerCheckpoint") or Instance.new("RemoteEvent")
ownerCP.Name = "OwnerCheckpoint"
ownerCP.Parent = ReplicatedStorage
local function isOwner(player)
	if game:GetService("RunService"):IsStudio() then return true end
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
ownerCP.OnServerEvent:Connect(function(player, step)
	if not isOwner(player) or player:GetAttribute("Floor") == 2 then return end
	if step ~= 1 and step ~= -1 then return end
	local cp = math.clamp(cpOf(player) + step, 1, math.max(#CPS, 1))
	local info = CPS[cp]
	local stats = getStats(player)
	if not info or not stats then return end
	player:SetAttribute("CP", cp)
	stats.Tower.Value = info.Tower
	player:SetAttribute("Level", info.Level)
	sendToCheckpoint(player)
	task.spawn(saveProgress, player)
end)


-- Player level navigation: arrows move one level at a time across both available floors.
local navigateLevel = ReplicatedStorage:FindFirstChild("NavigateLevel") or Instance.new("RemoteEvent")
navigateLevel.Name = "NavigateLevel"
navigateLevel.Parent = ReplicatedStorage

local FLOOR1_MAX = #Levels + 1 -- includes The Chipmaster boss run
local FLOOR2_CPS = Floor2Levels.Checkpoints or {}
local FLOOR2_MAX = #Floor2Levels + 1 -- includes The Beacon Engine boss run

local function firstCheckpointFor(checkpointList, level)
	for index, info in ipairs(checkpointList) do
		if info.Level == level then return index, info end
	end
end

local function teleportTo(player, position)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then return end
	local target = CFrame.new(position + Vector3.new(0, 4, 0))
	task.spawn(function()
		for _ = 1, 5 do
			if not root.Parent then return end
			root.AssemblyLinearVelocity = Vector3.zero
			character:PivotTo(target)
			task.wait(0.3)
			if (root.Position - target.Position).Magnitude < 8 then return end
		end
	end)
end

navigateLevel.OnServerEvent:Connect(function(player, step)
	if step ~= -1 and step ~= 1 then return end
	local stats = getStats(player)
	if not stats then return end

	local floor = player:GetAttribute("Floor") == 2 and 2 or 1
	local level = floor == 2 and (player:GetAttribute("F2Level") or 1) or (player:GetAttribute("Level") or 1)
	local targetFloor, targetLevel = floor, level + step

	if targetFloor == 1 and targetLevel > FLOOR1_MAX then
		targetFloor, targetLevel = 2, 1
	elseif targetFloor == 2 and targetLevel < 1 then
		targetFloor, targetLevel = 1, FLOOR1_MAX
	end
	targetLevel = math.clamp(targetLevel, 1, targetFloor == 1 and FLOOR1_MAX or FLOOR2_MAX)

	if targetFloor == 1 then
		local cp, info = firstCheckpointFor(CPS, targetLevel)
		if not cp or not info then return end
		player:SetAttribute("Floor", 1)
		player:SetAttribute("CP", cp)
		stats.Tower.Value = info.Tower
		player:SetAttribute("Level", info.Level)
		teleportTo(player, info.Pos)
		task.spawn(saveProgress, player)
	else
		local cp, info = firstCheckpointFor(FLOOR2_CPS, targetLevel)
		if not cp or not info then return end
		player:SetAttribute("F2Unlocked", true)
		player:SetAttribute("Floor", 2)
		player:SetAttribute("F2CP", cp)
		player:SetAttribute("F2Level", info.Level)
		teleportTo(player, info.Pos)
	end
end)


-- Validate wall-jump reports and issue a one-use pass for that wall's exit gate.
local wallJumpSuccess = ReplicatedStorage:FindFirstChild("WallJumpSuccess") or Instance.new("RemoteEvent")
wallJumpSuccess.Name = "WallJumpSuccess"
wallJumpSuccess.Parent = ReplicatedStorage
local wallJumpReports = setmetatable({}, { __mode = "k" })
wallJumpSuccess.OnServerEvent:Connect(function(player, wall)
	if typeof(wall) ~= "Instance" or not wall:IsA("BasePart") or not wall:IsDescendantOf(course) then return end
	if wall:GetAttribute("WallJump") ~= true then return end
	local key = wall:GetAttribute("WallJumpKey")
	if type(key) ~= "string" then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then return end
	-- Character physics are client-owned; their updated jump velocity may not replicate
	-- before this remote arrives. The wall-distance check below is the reliable validation.
	local currentLevel = player:GetAttribute("Floor") == 2
		and player:GetAttribute("F2Level") or player:GetAttribute("Level")
	local wallLevel = wall:GetAttribute("F2Level") or wall:GetAttribute("Level")
	if currentLevel and wallLevel and currentLevel ~= wallLevel then return end
	local localPos = wall.CFrame:PointToObjectSpace(root.Position)
	local half = wall.Size / 2
	local dx = math.max(math.abs(localPos.X) - half.X, 0)
	local dy = math.max(math.abs(localPos.Y) - half.Y, 0)
	local dz = math.max(math.abs(localPos.Z) - half.Z, 0)
	if math.sqrt(dx * dx + dy * dy + dz * dz) > 6 then return end
	if wallJumpReports[player] and os.clock() - wallJumpReports[player] < 0.25 then return end
	wallJumpReports[player] = os.clock()
	player:SetAttribute("WallJumpPass", key)
end)
Players.PlayerRemoving:Connect(function(player) wallJumpReports[player] = nil end)

local function hookCheckpoint(cp)
	local index = cp:GetAttribute("CP")
	if not index then return end
	addSound(cp, "CheckpointSound", "rbxasset://sounds/button.wav")
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "CheckpointBurst"
	burst.Enabled = false
	burst.Color = ColorSequence.new(Color3.fromRGB(118, 255, 3), Color3.fromRGB(255, 255, 255))
	burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.8, 0)
	burst.Lifetime = NumberRange.new(0.6, 1.1)
	burst.Speed = NumberRange.new(18, 30)
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.Parent = cp
	cp.Touched:Connect(function(hit)
		local player = getPlayer(hit)
		local stats = getStats(player)
		if not stats then return end
		local current = cpOf(player)
		if index <= current then return end
		-- server-side validation: forward progress of at most one level (a missed pad, e.g. a
		-- midpoint you jumped past, must not lock out every later checkpoint), and standing on/near it
		if index ~= current + 1 and not trusted(player) then
			local from, to = CPS[current], CPS[index]
			if not (from and to and to.Level <= from.Level + 1) then return end
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local near = root and (root.Position - cp.Position).Magnitude <= math.max(cp.Size.X, cp.Size.Z) / 2 + 10
		if not near then return end
		player:SetAttribute("CP", index)
		local info = CPS[index]
		if info then
			if info.Tower ~= stats.Tower.Value then
				stats.Tower.Value = info.Tower -- leaderboard ticks up at each section
			end
			player:SetAttribute("Level", info.Level)
		end
		cp.CheckpointSound:Play()
		cp.CheckpointBurst:Emit(50)
		task.spawn(saveProgress, player)
	end)
end
forEachPart(checkpoints, hookCheckpoint)
forEachPart(course, hookCheckpoint)

-- Standing on a platform of a later level in your tower updates your Level (HUD + DeathY)
forEachPart(course, function(p)
	local level = p:GetAttribute("Level")
	if not level then return end
	p.Touched:Connect(function(hit)
		local player = getPlayer(hit)
		local stats = getStats(player)
		if not stats then return end
		local current = player:GetAttribute("Level") or 1
		if level > current and towerOf(level) == stats.Tower.Value then
			player:SetAttribute("Level", level)
		end
	end)
end)

-- Lasers: touching the bar sends you back (Safe levels: to the level start; else the tower start).
-- Checked by position every 0.05 s, because bars moved by tweens don't fire Touched reliably.
local lasers = {}
forEachPart(course, function(p)
	if p:GetAttribute("Laser") then table.insert(lasers, p) end
end)
local zapped = {}
local function zap(player, bar)
	if zapped[player] and os.clock() - zapped[player] < 1 then return end
	zapped[player] = os.clock()
	local level = Levels[bar:GetAttribute("Level")]
	local character = player.Character
	if bar:GetAttribute("Safe") and level and level.StartPos and character then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then root.AssemblyLinearVelocity = Vector3.zero end
		character:PivotTo(CFrame.new(level.StartPos))
	else
		sendToCheckpoint(player)
	end
end
task.spawn(function()
	while true do
		if #lasers > 0 then
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if root and humanoid and humanoid.Health > 0 then
					for _, bar in ipairs(lasers) do
						local rel = bar.CFrame:PointToObjectSpace(root.Position)
						-- root sits ~3 studs above the feet; the bar is ~1.4 above the floor
						if math.abs(rel.X) < 1.2 and rel.Y < 2 and rel.Y > -3.2 and math.abs(rel.Z) < bar.Size.Z / 2 then
							zap(player, bar)
							break
						end
					end
				end
			end
		end
		task.wait(0.05)
	end
end)
Players.PlayerRemoving:Connect(function(player) zapped[player] = nil end)

-- Coins: each coin counts once per player and never comes back -------------
-- TowerClient hides coins you've collected (player attribute "Coin_<name>").
-- The Insider game pass (player attribute "Insider", set by the Insider script): each coin is
-- worth 2, and coins within 2 extra studs are picked up (checked by distance below).
local function coinValue(player) return player:GetAttribute("Insider") and 2 or 1 end
local function collect(player, coin)
	local stats = getStats(player)
	local key = "Coin_" .. coin.Name
	if not stats or player:GetAttribute(key) then return end
	player:SetAttribute(key, true)
	stats.Coins.Value += coinValue(player)
	coin.CoinSound:Play()
end
local coinParts = {}
forEachPart(coins, function(coin)
	addSound(coin, "CoinSound", "rbxasset://sounds/electronicpingshort.wav")
	table.insert(coinParts, coin)
	coin.Touched:Connect(function(hit)
		local player = getPlayer(hit)
		if player then collect(player, coin) end
	end)
end)
-- coin magnet: +2 studs on top of the normal touch reach (coin radius 1.5 + body ~2)
task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			if player:GetAttribute("Insider") then
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 then
					for _, coin in ipairs(coinParts) do
						if coin.Parent and not player:GetAttribute("Coin_" .. coin.Name)
							and (coin.Position - root.Position).Magnitude <= 5.5 then
							collect(player, coin)
						end
					end
				end
			end
		end
		task.wait(0.1)
	end
end)

-- Falling: below your level's DeathY sends you to your tower's start --------
task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root.Position.Y < deathYFor(player) then
				sendToCheckpoint(player)
			end
		end
		task.wait(0.1)
	end
end)
