-- SpinCoin (Script) -> optional: put inside each coin Part to make it spin
local coin = script.Parent
coin.Anchored = true
while true do
	coin.CFrame = coin.CFrame * CFrame.Angles(0, math.rad(3), 0)
	task.wait()
end
