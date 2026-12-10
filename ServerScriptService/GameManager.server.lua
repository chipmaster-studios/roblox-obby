-- GameManager (Script) -> put in ServerScriptService
-- Handles: leaderboard (Stage + Coins), checkpoints, kill bricks, coins.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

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

local function getPlayer(hit)
	local character = hit.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return Players:GetPlayerFromCharacter(character), humanoid
	end
end

local function getStats(player)
	return player and player:FindFirstChild("leaderstats")
end

-- Leaderboard -------------------------------------------------------------
local function setupPlayer(player)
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

	stats.Parent = player

	-- Respawn at the player's latest checkpoint
	local function onCharacter(character)
		local cp = checkpoints:FindFirstChild(tostring(stage.Value))
		if cp and cp:IsA("BasePart") then
			local root = character:WaitForChild("HumanoidRootPart", 5)
			if not root then return end
			task.wait() -- let the character finish loading
			root.CFrame = cp.CFrame + Vector3.new(0, 4, 0)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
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

-- Checkpoints -------------------------------------------------------------
forEachPart(checkpoints, function(cp)
	cp.Touched:Connect(function(hit)
		local player = getPlayer(hit)
		local stats = getStats(player)
		if not stats then return end
		local stage = stats.Stage
		local number = tonumber(cp.Name)
		if number and number == stage.Value + 1 then -- only advance one at a time
			stage.Value = number
			cp.BrickColor = BrickColor.new("Lime green")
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
	coin.Touched:Connect(function(hit)
		local stats = getStats(getPlayer(hit))
		if not stats or busy then return end
		busy = true
		stats.Coins.Value += 1
		coin.Transparency = 1
		coin.CanTouch = false
		task.wait(10) -- coin respawns after 10 seconds
		coin.Transparency = 0
		coin.CanTouch = true
		busy = false
	end)
end)
