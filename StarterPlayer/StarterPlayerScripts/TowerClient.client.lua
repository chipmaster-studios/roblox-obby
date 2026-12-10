-- TowerClient (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Client-side parts of the tower obby:
--   1. Wall-jump: in the air next to a wall with attribute WallJump, press jump (Space / ButtonA / tap)
--      to kick off it upward. Uses JumpRequest, so it works on keyboard, controller and touch.
--   2. Hides coins this player has already collected (they never come back for you).
--   3. Darkens the lighting in the boss arena (Tower 4).
--   4. All coins collected -> the Chipmaster arena's neon accents turn gold for you.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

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
			return hit.Normal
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
	local normal = findWall(root)
	if normal then
		lastKick = os.clock()
		root.AssemblyLinearVelocity = Vector3.new(normal.X * WALL_PUSH, WALL_UP, normal.Z * WALL_PUSH)
	end
end)

-- 2. Hide collected coins ---------------------------------------------------
local coins = Workspace:WaitForChild("Coins", 15)
local function hideCoin(name)
	local coin = coins and coins:FindFirstChild(name)
	if coin then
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

-- 3 + 4. Boss arena lighting and the gold reward -----------------------------
local stats = player:WaitForChild("leaderstats", 30)
if not stats then return end
local tower = stats:WaitForChild("Tower")
local coinCount = stats:WaitForChild("Coins")

local normalLight = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime }
local function updateLighting()
	local goal = (tower.Value >= 4) and { Brightness = 0.3, ClockTime = 0 } or normalLight
	TweenService:Create(Lighting, TweenInfo.new(2), goal):Play()
end
tower.Changed:Connect(updateLighting)
updateLighting()

local GOLD = Color3.fromRGB(255, 200, 40)
local function updateAccents()
	local total = player:GetAttribute("TotalCoins") or 54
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
