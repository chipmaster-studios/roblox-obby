-- OwnerTools (LocalScript) -> StarterPlayerScripts
-- Shared floor and level navigator. Server validates each request and performs the teleport.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local navigate = ReplicatedStorage:WaitForChild("NavigateLevel", 30)
if not navigate then return end

local playerGui = player:WaitForChild("PlayerGui")
local obbyUI = playerGui:WaitForChild("ObbyUI", 30)
if not obbyUI then return end

local towerLabel = obbyUI:WaitForChild("TowerLabel", 10)
local levelLabel = obbyUI:WaitForChild("LevelLabel", 10)
if not towerLabel or not levelLabel then return end

-- Keep the existing floor / level text centered, with an arrow on each side.
towerLabel.AnchorPoint = Vector2.new(0.5, 0)
towerLabel.Position = UDim2.new(0.5, 0, 0.01, 0)
towerLabel.Size = UDim2.new(0.3, 0, 0.06, 0)
levelLabel.AnchorPoint = Vector2.new(0.5, 0)
levelLabel.Position = UDim2.new(0.5, 0, 0.07, 0)
levelLabel.Size = UDim2.new(0.24, 0, 0.035, 0)

local function makeArrow(name, glyph, position, step)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(42, 42)
	button.Position = position
	button.BackgroundColor3 = Color3.fromRGB(15, 20, 26)
	button.BackgroundTransparency = 0.2
	button.TextColor3 = Color3.fromRGB(118, 255, 3)
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.Text = glyph
	button.AutoButtonColor = true
	button.ZIndex = 20
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(118, 255, 3)
	stroke.Transparency = 0.55
	stroke.Parent = button
	button.Activated:Connect(function() navigate:FireServer(step) end)
	button.Parent = obbyUI
end

makeArrow("PreviousLevel", "◀", UDim2.new(0.35, -50, 0, 12), -1)
makeArrow("NextLevel", "▶", UDim2.new(0.65, 8, 0, 12), 1)
