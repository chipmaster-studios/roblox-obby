local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local config = require(ReplicatedStorage:WaitForChild("ChipConfig"))
local intent = ReplicatedStorage:WaitForChild("ChipIntent")
local arena = workspace:WaitForChild("StealAChipArena")

local gui = Instance.new("ScreenGui")
gui.Name = "ChipHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Position = UDim2.fromOffset(12, 12)
panel.Size = UDim2.fromOffset(218, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = Color3.fromRGB(23, 31, 42)
panel.BackgroundTransparency = 0.12
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local padding = Instance.new("UIPadding")
padding.PaddingLeft = UDim.new(0, 12)
padding.PaddingRight = UDim.new(0, 12)
padding.PaddingTop = UDim.new(0, 10)
padding.PaddingBottom = UDim.new(0, 10)
padding.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 3)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = panel

local order = 0
local function line(content, color, size)
	local label = Instance.new("TextLabel")
	order += 1
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	label.TextColor3 = color
	label.TextSize = size
	label.Font = Enum.Font.GothamMedium
	label.Text = content
	label.Parent = panel
	return label
end

local white = Color3.fromRGB(239, 247, 250)
local muted = Color3.fromRGB(187, 207, 219)
local amber = Color3.fromRGB(255, 194, 90)
local cash = line("Loading foundry...", white, 20)
local income = line("", muted, 14)
local gate = line("", amber, 14)
line("Foundry odds", white, 14)
for _, rarity in ipairs(config.Rarities) do
	line(string.format("%s  %d%%", rarity.Name, rarity.Odds), rarity.Color, 13)
end
local tip = line("", white, 13)
tip.Visible = false
local notice, noticeUntil = "", 0
intent.OnClientEvent:Connect(function(message)
	notice = message
	noticeUntil = workspace:GetServerTimeNow() + 3
end)

local prompts = {}
local holds = {}

local function updatePrompt(prompt)
	local kind = prompt:GetAttribute("Kind")
	local owner = prompt:GetAttribute("Owner")
	local plot = prompt:FindFirstAncestorWhichIsA("Folder")
	local carrying = player:GetAttribute("ChipCarrying")
	local enabled = player:GetAttribute("ChipCash") ~= nil
	if kind == "Lock" then
		local ready = player:GetAttribute("ChipLockReadyAt") or math.huge
		enabled = enabled and owner == player.UserId and workspace:GetServerTimeNow() >= ready
	elseif kind == "Steal" then
		enabled = enabled and owner ~= player.UserId and not carrying and not (plot and plot:GetAttribute("Locked"))
	elseif kind == "Tag" then
		enabled = enabled and owner == player.UserId
	elseif kind == "Buy" then
		enabled = enabled and not carrying
	end
	prompt.Enabled = enabled
end

local function track(instance)
	if instance:IsA("ProximityPrompt") and instance.Name == "ChipAction" then
		prompts[instance] = true
		updatePrompt(instance)
	end
end

arena.DescendantAdded:Connect(track)
arena.DescendantRemoving:Connect(function(instance)
	prompts[instance] = nil
	holds[instance] = nil
end)
for _, instance in ipairs(arena:GetDescendants()) do
	track(instance)
end

Prompts.PromptButtonHoldBegan:Connect(function(prompt)
	if prompts[prompt] and prompt:GetAttribute("Kind") == "Steal" then
		holds[prompt] = {}
		intent:FireServer("Begin", prompt)
	end
end)

Prompts.PromptButtonHoldEnded:Connect(function(prompt)
	local hold = holds[prompt]
	if hold then
		task.defer(function()
			if holds[prompt] == hold then
				holds[prompt] = nil
				intent:FireServer("Cancel", prompt)
			end
		end)
	end
end)

Prompts.PromptTriggered:Connect(function(prompt)
	if prompts[prompt] then
		holds[prompt] = nil
		intent:FireServer("Finish", prompt)
	end
end)

while gui.Parent do
	local t = workspace:GetServerTimeNow()
	local balance = player:GetAttribute("ChipCash")
	if balance then
		local locked = (player:GetAttribute("ChipLockedUntil") or 0) - t
		local ready = (player:GetAttribute("ChipLockReadyAt") or 0) - t
		cash.Text = string.format("$%.0f Cash", balance)
		income.Text = string.format("+%d Cash / sec", player:GetAttribute("ChipIncome") or 0)
		if locked > 0 then
			gate.Text = string.format("Gate locked  %ds", math.ceil(locked))
		elseif ready > 0 then
			gate.Text = string.format("Gate cooldown  %ds", math.ceil(ready))
		else
			gate.Text = "Gate ready"
		end
		if t < noticeUntil then
			tip.Text = notice
		elseif player:GetAttribute("ChipCarrying") then
			tip.Text = "Deliver to an empty pad at your base."
		elseif balance == config.StartingCash and player:GetAttribute("ChipIncome") == 0 then
			tip.Text = "Visit the foundry to buy your first chip."
		else
			tip.Text = ""
		end
		tip.Visible = tip.Text ~= ""
	end
	for prompt in pairs(prompts) do
		updatePrompt(prompt)
	end
	task.wait(0.2)
end
