-- GameManager (Script) -> put in ServerScriptService
-- Handles: leaderboard (Stage, Coins, Squad), checkpoints, respawn, kill bricks, coins,
-- story beats and companion-joined toasts.
-- Stage = level index: reaching checkpoint N sets Stage to N. Progress lasts for the session.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

-- Startup guard: BuildLevel creates these, so give it a few seconds
local checkpoints = Workspace:WaitForChild("Checkpoints", 10) -- Parts named "1", "2", "3"...
local killBricks = Workspace:WaitForChild("KillBricks", 10)
local coins = Workspace:WaitForChild("Coins", 10)
for name, found in pairs({ Checkpoints = checkpoints, KillBricks = killBricks, Coins = coins }) do
	if not found then
		warn("[GameManager] Missing Workspace folder '" .. name .. "'. Add BuildLevel or create it. GameManager disabled.")
		return
	end
end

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
local Story = loadModule("Story") or { Beats = {} }
local Levels = loadModule("Levels") or {}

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

-- Fades a text box in, holds it, then fades it out
local function showText(player, slot, text, y, color, seconds)
	local screen = getScreen(player)
	if not screen or not text or text == "" then return end
	local old = screen:FindFirstChild(slot)
	if old then old:Destroy() end

	local label = Instance.new("TextLabel")
	label.Name = slot
	label.Size = UDim2.new(0.7, 0, 0.08, 0) -- scale, so it reads on a TV as well as a phone
	label.Position = UDim2.new(0.15, 0, y, 0)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 1
	label.TextTransparency = 1
	label.TextColor3 = color
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = text
	label.Parent = screen

	TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 0, BackgroundTransparency = 0.4 }):Play()
	task.delay(seconds, function()
		if label.Parent then
			local fade = TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1, BackgroundTransparency = 1 })
			fade:Play()
			fade.Completed:Wait()
			label:Destroy()
		end
	end)
end

local function showStory(player, stage)
	local level = Levels[stage]
	local title = level and ("Stage " .. stage .. ": " .. level.Name .. "\n") or ""
	showText(player, "Story", title .. (Story.Beats[stage] or ""), 0.68, Color3.new(1, 1, 1), 6)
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

-- Players -----------------------------------------------------------------
local function setupPlayer(player)
	if player:FindFirstChild("leaderstats") then return end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- this exact name makes it show on the leaderboard

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats

	local coinCount = Instance.new("IntValue")
	coinCount.Name = "Coins"
	coinCount.Value = 0
	coinCount.Parent = stats

	local squad = Instance.new("IntValue")
	squad.Name = "Squad" -- set by Companions.server.lua
	squad.Value = 0
	squad.Parent = stats

	stats.Parent = player
	player:SetAttribute("StartTime", os.clock())

	-- HUD: minimal top-centre Stage + coin counter
	player:WaitForChild("PlayerGui", 10)
	local screen = getScreen(player)
	if screen and not screen:FindFirstChild("HUD") then
		local hud = Instance.new("TextLabel")
		hud.Name = "HUD"
		hud.Size = UDim2.new(0.3, 0, 0.06, 0) -- scale-based; was 32px, too small on a TV
		hud.Position = UDim2.new(0.35, 0, 0.01, 0)
		hud.BackgroundColor3 = Color3.new(0, 0, 0)
		hud.BackgroundTransparency = 0.5
		hud.TextColor3 = Color3.new(1, 1, 1)
		hud.Font = Enum.Font.GothamBold
		hud.TextScaled = true
		hud.Parent = screen
		local function refresh()
			hud.Text = ("Stage %d/%d   ·   Coins %d"):format(stage.Value, math.max(#Levels, 1), coinCount.Value)
		end
		refresh()
		stage.Changed:Connect(refresh)
		coinCount.Changed:Connect(refresh)
	end

	stage.Changed:Connect(function(value)
		showStory(player, value)
	end)

	local lastSquad = 0
	squad.Changed:Connect(function(value)
		if value > lastSquad then
			local name = player:GetAttribute("LastCompanion") or "A new friend"
			showText(player, "Toast", name .. " joined your squad!", 0.2, Color3.fromRGB(118, 255, 3), 3)
		end
		lastSquad = value
	end)

	-- Respawn at the player's latest checkpoint
	local firstSpawn = true
	local function onCharacter(character)
		local cp = checkpoints:FindFirstChild(tostring(stage.Value))
		if cp and cp:IsA("BasePart") then
			local root = character:WaitForChild("HumanoidRootPart", 5)
			if root then
				task.wait() -- let the character finish loading
				root.CFrame = cp.CFrame + Vector3.new(0, 4, 0)
			end
		end
		if firstSpawn then
			firstSpawn = false
			task.delay(2, showStory, player, stage.Value)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do -- players who joined before this script ran
	task.spawn(setupPlayer, player)
end

-- Hooks each part in a folder now, and any part added later (e.g. by BuildLevel)
local function forEachPart(folder, hook)
	local function try(child)
		if child:IsA("BasePart") then
			hook(child)
		end
	end
	for _, child in ipairs(folder:GetChildren()) do
		try(child)
	end
	folder.ChildAdded:Connect(try)
end

-- Checkpoints: touching checkpoint N+1 moves you to Stage N+1 -------------
-- Sounds are built into the Roblox client (rbxasset://), not uploaded assets
local function addSound(part, name, id)
	if part:FindFirstChild(name) then return end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Parent = part
end

forEachPart(checkpoints, function(cp)
	addSound(cp, "CheckpointSound", "rbxasset://sounds/button.wav")
	cp.Touched:Connect(function(hit)
		local stats = getStats((getPlayer(hit)))
		if not stats then return end
		local stage = stats.Stage
		local number = tonumber(cp.Name)
		if number and number == stage.Value + 1 then -- only advance one at a time
			stage.Value = number
			local ding = cp:FindFirstChild("CheckpointSound")
			if ding then ding:Play() end
		end
	end)
end)

-- Kill bricks -------------------------------------------------------------
forEachPart(killBricks, function(brick)
	brick.Touched:Connect(function(hit)
		local _, humanoid = getPlayer(hit)
		if humanoid then
			humanoid.Health = 0
		end
	end)
end)

-- Coins -------------------------------------------------------------------
forEachPart(coins, function(coin)
	local busy = false
	addSound(coin, "CoinSound", "rbxasset://sounds/electronicpingshort.wav")
	coin.Touched:Connect(function(hit)
		local stats = getStats((getPlayer(hit)))
		if not stats or busy then return end
		busy = true
		stats.Coins.Value += 1
		coin.CoinSound:Play()
		coin.Transparency = 1
		coin.CanTouch = false
		task.wait(10) -- coin respawns after 10 seconds
		coin.Transparency = 0
		coin.CanTouch = true
		busy = false
	end)
end)
