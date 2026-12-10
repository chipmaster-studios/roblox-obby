-- TrussFlick (LocalScript) -> StarterPlayer > StarterPlayerScripts
-- On a truss tagged "TrussFlick": press jump (Space / ButtonA / tap) while climbing to kick
-- off forward along the truss's FlickDir. JumpRequest covers keyboard, controller and touch.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local player = Players.LocalPlayer
local last = 0

UserInputService.JumpRequest:Connect(function()
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or not root or os.clock() - last < 0.4 then return end
	if hum:GetState() ~= Enum.HumanoidStateType.Climbing then return end
	for _, truss in ipairs(CollectionService:GetTagged("TrussFlick")) do
		local rel = truss.CFrame:PointToObjectSpace(root.Position)
		if math.abs(rel.X) < 3 and math.abs(rel.Z) < 3 and math.abs(rel.Y) < truss.Size.Y / 2 + 3 then
			local dir = truss:GetAttribute("FlickDir") or root.CFrame.LookVector
			last = os.clock()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
			root.AssemblyLinearVelocity = dir * 22 + Vector3.new(0, 40, 0)
			return
		end
	end
end)
