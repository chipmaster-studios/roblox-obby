-- OwnerTools (LocalScript) -> StarterPlayerScripts
-- Two small buttons, shown only to the game's owner (and in Studio): step back or forward one
-- checkpoint. The server checks ownership again (GameManager / Floor2), so other players can't use it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local isOwner = RunService:IsStudio()
	or (function()
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function() return player:GetRankInGroup(game.CreatorId) end)
		if ok and rank == 255 then return true end
		local ok2, role = pcall(function() return player:GetRoleInGroup(game.CreatorId) end)
		return ok2 and role == "Admin"
	end
	return player.UserId == game.CreatorId
end)()
if not isOwner then return end

local ev = ReplicatedStorage:WaitForChild("OwnerCheckpoint", 30)
if not ev then return end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "OwnerTools", false
local function button(text, x, step)
	local b = Instance.new("TextButton")
	b.Size, b.Position = UDim2.fromOffset(70, 34), UDim2.new(0, x, 1, -150)
	b.BackgroundColor3, b.BackgroundTransparency, b.TextColor3 = Color3.new(0, 0, 0), 0.35, Color3.fromRGB(118, 255, 3)
	b.Font, b.TextScaled, b.Text = Enum.Font.GothamBold, true, text
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.25, 0)
	b.Activated:Connect(function() ev:FireServer(step) end)
	b.Parent = gui
end
button("◀ CP", 12, -1)
button("CP ▶", 88, 1)
gui.Parent = player:WaitForChild("PlayerGui")
