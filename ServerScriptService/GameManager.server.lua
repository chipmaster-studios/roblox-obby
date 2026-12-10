-- GameManager (Script) -> put in ServerScriptService
-- Handles: leaderboard (Stage + Coins), checkpoints, kill bricks, coins.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local checkpoints = Workspace:WaitForChild("Checkpoints") -- Folder with Parts named "1", "2", "3"...
local killBricks = Workspace:WaitForChild("KillBricks")   -- Folder with red Parts
local coins = Workspace:WaitForChild("Coins")             -- Folder with coin Parts

-- Leaderboard -------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- this exact name makes it show on the leaderboard
	stats.Parent = player

	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats

	local coinCount = Instance.new("IntValue")
	coinCount.Name = "Coins"
	coinCount.Value = 0
	coinCount.Parent = stats

	-- Respawn at the player's latest checkpoint
	player.CharacterAdded:Connect(function(character)
		local cp = checkpoints:FindFirstChild(tostring(stage.Value))
		if cp then
			local root = character:WaitForChild("HumanoidRootPart")
			task.wait() -- let the character finish loading
			root.CFrame = cp.CFrame + Vector3.new(0, 4, 0)
		end
	end)
end)

local function getPlayer(hit)
	local character = hit.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return Players:GetPlayerFromCharacter(character), humanoid
	end
end

-- Checkpoints -------------------------------------------------------------
for _, cp in ipairs(checkpoints:GetChildren()) do
	if cp:IsA("BasePart") then
		cp.Touched:Connect(function(hit)
			local player = getPlayer(hit)
			if not player then return end
			local stage = player.leaderstats.Stage
			local number = tonumber(cp.Name)
			if number and number == stage.Value + 1 then -- only advance one at a time
				stage.Value = number
				cp.BrickColor = BrickColor.new("Lime green")
			end
		end)
	end
end

-- Kill bricks -------------------------------------------------------------
for _, brick in ipairs(killBricks:GetChildren()) do
	if brick:IsA("BasePart") then
		brick.Touched:Connect(function(hit)
			local _, humanoid = getPlayer(hit)
			if humanoid then
				humanoid.Health = 0
			end
		end)
	end
end

-- Coins -------------------------------------------------------------------
for _, coin in ipairs(coins:GetChildren()) do
	if coin:IsA("BasePart") then
		local debounce = {}
		coin.Touched:Connect(function(hit)
			local player = getPlayer(hit)
			if not player or debounce[player] or coin.Transparency == 1 then return end
			debounce[player] = true
			player.leaderstats.Coins.Value += 1
			coin.Transparency = 1
			coin.CanTouch = false
			task.wait(10) -- coin respawns after 10 seconds
			coin.Transparency = 0
			coin.CanTouch = true
			debounce[player] = nil
		end)
	end
end
