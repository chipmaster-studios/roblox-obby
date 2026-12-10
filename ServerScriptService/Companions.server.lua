-- Companions (Script) -> put in ServerScriptService
-- Every time a player's Stage goes up, a new companion joins their squad and follows them.
-- Setup: ServerStorage > Folder "Companions" with character models named "1", "2", "3"...
-- (Avatar tab > Rig Builder makes a rig; dress it up, name it, drag it into the folder.)

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- Unlock map: companion N (rig named "N") joins at UNLOCKS[N].Stage.
-- Read from ReplicatedStorage.Story; this fallback is used if Story is missing.
local UNLOCKS = {
	{ Stage = 3, Name = "Pixel" },
	{ Stage = 6, Name = "Volt" },
	{ Stage = 9, Name = "Byte" },
	{ Stage = 12, Name = "Glitch" },
	{ Stage = 15, Name = "Cache" },
}
do
	local storyModule = game:GetService("ReplicatedStorage"):WaitForChild("Story", 10)
	local ok, Story = pcall(function() return storyModule and require(storyModule) end)
	if ok and type(Story) == "table" and type(Story.Companions) == "table" then
		UNLOCKS = Story.Companions
	end
end

-- Startup guard: BuildLevel creates the folder, so give it a few seconds
local templates = ServerStorage:WaitForChild("Companions", 10)
if not templates then
	warn("[Companions] Missing ServerStorage folder 'Companions'. Companions disabled.")
	return
end
-- No rigs added in Studio? Generate a default squad of 5 so companions work out of the box.
if #templates:GetChildren() == 0 then
	local squadLooks = {
		{ name = "Pixel",  skin = Color3.fromRGB(255, 204, 153), shirt = Color3.fromRGB(0, 170, 255),  pants = Color3.fromRGB(40, 40, 60) },
		{ name = "Volt",   skin = Color3.fromRGB(160, 110, 80),  shirt = Color3.fromRGB(118, 255, 3),  pants = Color3.fromRGB(30, 30, 30) },
		{ name = "Byte",   skin = Color3.fromRGB(234, 192, 150), shirt = Color3.fromRGB(255, 85, 170), pants = Color3.fromRGB(60, 40, 90) },
		{ name = "Glitch", skin = Color3.fromRGB(120, 80, 60),   shirt = Color3.fromRGB(170, 85, 255), pants = Color3.fromRGB(20, 20, 40) },
		{ name = "Cache",  skin = Color3.fromRGB(255, 220, 180), shirt = Color3.fromRGB(255, 170, 0),  pants = Color3.fromRGB(50, 50, 50) },
	}
	for i, look in ipairs(squadLooks) do
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = look.skin
		desc.LeftArmColor = look.skin
		desc.RightArmColor = look.skin
		desc.TorsoColor = look.shirt
		desc.LeftLegColor = look.pants
		desc.RightLegColor = look.pants
		local ok, rig = pcall(Players.CreateHumanoidModelFromDescription, Players, desc, Enum.HumanoidRigType.R15)
		if ok and rig then
			rig.Name = tostring(i)
			rig:FindFirstChildOfClass("Humanoid").DisplayName = (UNLOCKS[i] and UNLOCKS[i].Name) or look.name
			rig.Parent = templates
		else
			warn("[Companions] Could not generate default rig " .. i .. ": " .. tostring(rig))
		end
	end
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
	local count, lastName = 0, nil
	for i, unlock in ipairs(UNLOCKS) do
		if stage >= unlock.Stage then
			spawnCompanion(player, i)
			count += 1
			lastName = unlock.Name
		end
	end
	player:SetAttribute("LastCompanion", lastName) -- read by GameManager for the "joined" toast
	local squad = stats:FindFirstChild("Squad")
	if squad then
		squad.Value = count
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
