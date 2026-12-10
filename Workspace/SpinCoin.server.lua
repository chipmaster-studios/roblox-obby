-- SpinCoin (Script) -> optional: put inside each coin Part to make it spin
local RunService = game:GetService("RunService")

local coin = script.Parent
if not coin:IsA("BasePart") then
	warn("[SpinCoin] Parent '" .. coin:GetFullName() .. "' is not a Part. Put this Script inside a coin Part.")
	return
end

coin.Anchored = true
RunService.Heartbeat:Connect(function(dt)
	coin.CFrame = coin.CFrame * CFrame.Angles(0, math.rad(180) * dt, 0) -- half a turn per second
end)
