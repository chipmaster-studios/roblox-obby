-- RespawnClient (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Your client owns your character, so when the server sends you back to a checkpoint
-- (GameManager / Floor2 fire ObbyRespawn) the client makes the move itself. That stops the
-- server and client fighting over your position after a fall.
-- UNTESTED until someone plays it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local respawnEvent = ReplicatedStorage:WaitForChild("ObbyRespawn", 30)
if not respawnEvent then return end

respawnEvent.OnClientEvent:Connect(function(target)
	if typeof(target) ~= "CFrame" then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(target)
end)
