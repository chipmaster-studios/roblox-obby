-- MovingPlatform (Script) -> optional: put inside an Anchored Part to make it slide back and forth
local TweenService = game:GetService("TweenService")
local part = script.Parent
part.Anchored = true

local DISTANCE = 20   -- studs to move
local SECONDS = 3     -- time for one direction

local goal = { CFrame = part.CFrame * CFrame.new(DISTANCE, 0, 0) }
local info = TweenInfo.new(SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
TweenService:Create(part, info, goal):Play()
