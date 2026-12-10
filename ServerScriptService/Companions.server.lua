-- Companions (Script) -> put in ServerScriptService
-- Every time a player's Stage goes up, a new companion joins their squad and follows them.
-- Setup: ServerStorage > Folder "Companions" with character models named "1", "2", "3"...
-- (Avatar tab > Rig Builder makes a rig; dress it up, name it, drag it into the folder.)

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local templates = ServerStorage:WaitForChild("Companions")

local squads = {} -- player -> list of companion models

local function clearSquad(player)
	for _, model in ipairs(squads[player] or {}) do
		model:Destroy()
	end
	squads[player] = {}
end

local function spawnCompanion(player, number)
	local template = templates:FindFirstChild(tostring(number))
	local character = player.Character
	if not template or not character or not character:FindFirstChild("HumanoidRootPart") then return end

	local model = template:Clone()
	model.Name = player.Name .. "_Companion" .. number
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root then return end
	model:PivotTo(character.HumanoidRootPart.CFrame * CFrame.new(3, 0, 3))
	model.Parent = Workspace

	-- Companions don't collide with players, so they never block a jump
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part:SetNetworkOwner(player)
		end
	end

	table.insert(squads[player], model)
end

local function rebuildSquad(player)
	clearSquad(player)
	local stage = player.leaderstats.Stage.Value
	for i = 1, stage - 1 do -- stage 1 = no companions yet
		spawnCompanion(player, i)
	end
end

Players.PlayerAdded:Connect(function(player)
	squads[player] = {}
	local stats = player:WaitForChild("leaderstats")
	local stage = stats:WaitForChild("Stage")

	stage.Changed:Connect(function()
		rebuildSquad(player)
	end)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		rebuildSquad(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	clearSquad(player)
	squads[player] = nil
end)

-- Make every companion walk behind its player in a line
while true do
	for player, squad in pairs(squads) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			for i, model in ipairs(squad) do
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				local mRoot = model:FindFirstChild("HumanoidRootPart")
				if humanoid and mRoot then
					local target = (root.CFrame * CFrame.new(((i % 2) * 2 - 1) * 3, 0, 4 + i * 2)).Position
					if (mRoot.Position - target).Magnitude > 40 then
						model:PivotTo(CFrame.new(target)) -- teleport if left too far behind
					else
						humanoid.WalkSpeed = 20
						humanoid:MoveTo(target)
						if root.Position.Y - mRoot.Position.Y > 3 then
							humanoid.Jump = true
						end
					end
				end
			end
		end
	end
	task.wait(0.2)
end
