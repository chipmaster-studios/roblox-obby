-- Companions (Script) -> put in ServerScriptService
-- Every time a player's Stage goes up, a new companion joins their squad and follows them.
-- Setup: ServerStorage > Folder "Companions" with character models named "1", "2", "3"...
-- (Avatar tab > Rig Builder makes a rig; dress it up, name it, drag it into the folder.)

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- Startup guard: BuildLevel creates the folder, so give it a few seconds
local templates = ServerStorage:WaitForChild("Companions", 10)
if not templates then
	warn("[Companions] Missing ServerStorage folder 'Companions'. Companions disabled.")
	return
end
if #templates:GetChildren() == 0 then
	warn("[Companions] ServerStorage.Companions is empty. Add rigs named '1', '2', '3'... (see PRE-FLIGHT.md).")
end

local squads = {} -- player -> list of companion models

local PhysicsService = game:GetService("PhysicsService")
local COMPANION_GROUP = "Companions"
local PLAYER_GROUP = "Players"
for _, group in ipairs({ COMPANION_GROUP, PLAYER_GROUP }) do
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end
PhysicsService:CollisionGroupSetCollidable(COMPANION_GROUP, PLAYER_GROUP, false)
PhysicsService:CollisionGroupSetCollidable(COMPANION_GROUP, COMPANION_GROUP, false)

local function setPlayerGroup(character)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = PLAYER_GROUP
		end
	end
	character.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = PLAYER_GROUP
		end
	end)
end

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

	template.Archivable = true -- Clone() returns nil if this is off
	local model = template:Clone()
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root or not model:FindFirstChildOfClass("Humanoid") then
		warn("[Companions] Rig '" .. template.Name .. "' needs a Humanoid and a HumanoidRootPart. Skipped.")
		if model then model:Destroy() end
		return
	end
	model.Name = player.Name .. "_Companion" .. number
	model:PivotTo(character.HumanoidRootPart.CFrame * CFrame.new(3, 0, 3))
	model.Parent = Workspace

	-- Companions don't collide with players or each other, so they never block a jump.
	-- (Turning CanCollide off instead would make them fall through the floor.)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = COMPANION_GROUP
			part.Anchored = false -- anchored rigs can't walk
		end
	end
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil) -- the server moves them, so the server owns them
	end

	table.insert(squads[player], model)
end

local function rebuildSquad(player)
	clearSquad(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local stage = stats.Stage.Value
	for i = 1, stage - 1 do -- stage 1 = no companions yet
		spawnCompanion(player, i)
	end
end

local function setupPlayer(player)
	squads[player] = {}
	local stats = player:WaitForChild("leaderstats", 15)
	local stage = stats and stats:WaitForChild("Stage", 5)
	if not stage then
		warn("[Companions] '" .. player.Name .. "' has no leaderstats.Stage. Is GameManager running?")
		return
	end

	stage.Changed:Connect(function()
		rebuildSquad(player)
	end)
	if player.Character then
		setPlayerGroup(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		setPlayerGroup(character)
		task.wait(1)
		rebuildSquad(player)
	end)
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do -- players who joined before this script ran
	task.spawn(setupPlayer, player)
end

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
