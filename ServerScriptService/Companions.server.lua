-- Companions (Script) -> put in ServerScriptService
-- Companions are visual rewards: they stand at tower starts (and the boss arena) and wave you on.
-- They don't follow you, so they never get in the way of hardcore jumps.
-- Setup (optional): ServerStorage > Folder "Companions" with character models named "1".."5".
-- If the folder is empty, a default squad of 5 is generated.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- Where each companion stands: Tower = checkpoint pad number (4 = boss arena)
local PLACES = {
	{ Tower = 2, Name = "Pixel" },
	{ Tower = 2, Name = "Volt" },
	{ Tower = 3, Name = "Byte" },
	{ Tower = 3, Name = "Glitch" },
	{ Tower = 4, Name = "Cache" },
}
do
	local storyModule = game:GetService("ReplicatedStorage"):WaitForChild("Story", 10)
	local ok, Story = pcall(function() return storyModule and require(storyModule) end)
	if ok and type(Story) == "table" and type(Story.Companions) == "table" then
		PLACES = Story.Companions
	end
end

local templates = ServerStorage:WaitForChild("Companions", 10)
local checkpoints = Workspace:WaitForChild("Checkpoints", 10)
if not templates or not checkpoints then
	warn("[Companions] Missing ServerStorage.Companions or Workspace.Checkpoints. Companions disabled.")
	return
end

if #templates:GetChildren() == 0 then
	local looks = {
		{ skin = Color3.fromRGB(255, 204, 153), shirt = Color3.fromRGB(0, 170, 255),  pants = Color3.fromRGB(40, 40, 60) },
		{ skin = Color3.fromRGB(160, 110, 80),  shirt = Color3.fromRGB(118, 255, 3),  pants = Color3.fromRGB(30, 30, 30) },
		{ skin = Color3.fromRGB(234, 192, 150), shirt = Color3.fromRGB(255, 85, 170), pants = Color3.fromRGB(60, 40, 90) },
		{ skin = Color3.fromRGB(120, 80, 60),   shirt = Color3.fromRGB(170, 85, 255), pants = Color3.fromRGB(20, 20, 40) },
		{ skin = Color3.fromRGB(255, 220, 180), shirt = Color3.fromRGB(255, 170, 0),  pants = Color3.fromRGB(50, 50, 50) },
	}
	for i, look in ipairs(looks) do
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
			rig.Parent = templates
		else
			warn("[Companions] Could not generate default rig " .. i .. ": " .. tostring(rig))
		end
	end
end

-- Stand each companion on a corner of its pad, facing the pad's centre
local perPad = {}
for i, place in ipairs(PLACES) do
	local pad = checkpoints:WaitForChild(tostring(place.Tower), 10)
	local template = templates:FindFirstChild(tostring(i))
	if pad and template then
		perPad[pad] = (perPad[pad] or 0) + 1
		local corner = perPad[pad] == 1 and Vector3.new(-1, 0, -1) or Vector3.new(1, 0, -1)
		local offset = corner * (pad.Size.X / 2 - 2)
		local feet = pad.Position + offset + Vector3.new(0, pad.Size.Y / 2 + 3, 0)
		template.Archivable = true
		local model = template:Clone()
		model.Name = "Companion_" .. place.Name
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayName = place.Name
		end
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true -- statues: they stay put
				part.CanCollide = false
			end
		end
		model:PivotTo(CFrame.lookAt(feet, Vector3.new(pad.Position.X, feet.Y, pad.Position.Z)))
		model.Parent = Workspace
	end
end
