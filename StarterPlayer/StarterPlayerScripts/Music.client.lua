-- Music (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Background music, per player (local only):
--   CALM   plays in Towers 1-2 (and the spawn)
--   DRIVE  takes over from Tower 3 and the boss (leaderstats.Tower >= 3), 2 s crossfade
-- Tracks are from Roblox's own licensed library (creator APMOfficial), free for any experience.
-- A small music button (top right) and the M key toggle mute; the choice lasts the session.
-- Volume is kept low so checkpoint/coin cues and hazard warnings stay audible.
-- UNTESTED until someone plays it.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CALM_ID = "rbxassetid://1837463238" -- "Heist Time" (APMOfficial): restrained synth pulse
local DRIVE_ID = "rbxassetid://9045939292" -- "Code Heist" (APMOfficial): drums + low brass
local VOLUME = 0.22
local FADE = TweenInfo.new(2, Enum.EasingStyle.Sine)

local player = Players.LocalPlayer

local function track(name, id)
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Looped, s.Volume = name, id, true, 0
	s.Parent = SoundService
	return s
end
local calm = track("MusicCalm", CALM_ID)
local drive = track("MusicDrive", DRIVE_ID)

local muted = false
local current = nil

local function fadeTo(s, vol)
	TweenService:Create(s, FADE, { Volume = vol }):Play()
end

local function pick()
	local stats = player:FindFirstChild("leaderstats")
	local tower = stats and stats:FindFirstChild("Tower")
	local want = (tower and tower.Value >= 3) and drive or calm
	if want == current then return end
	local old = current
	current = want
	if not want.IsPlaying then want:Play() end
	fadeTo(want, muted and 0 or VOLUME)
	if old then fadeTo(old, 0) end
end

-- mute button: small, top right, under Roblox's own top bar buttons
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "MusicToggle", false
gui.Parent = player:WaitForChild("PlayerGui")
local btn = Instance.new("TextButton")
btn.Name = "Toggle"
btn.AnchorPoint = Vector2.new(1, 0)
btn.Position, btn.Size = UDim2.new(1, -12, 0, 56), UDim2.fromOffset(40, 40)
btn.BackgroundColor3, btn.BackgroundTransparency = Color3.fromRGB(20, 22, 30), 0.35
btn.Font, btn.TextScaled, btn.TextColor3 = Enum.Font.GothamBold, true, Color3.fromRGB(255, 170, 40)
btn.Text = "♪"
Instance.new("UICorner", btn).CornerRadius = UDim.new(0.5, 0)
btn.Parent = gui

local function setMuted(m)
	muted = m
	btn.Text = m and "×" or "♪"
	btn.TextColor3 = m and Color3.fromRGB(160, 160, 170) or Color3.fromRGB(255, 170, 40)
	if current then fadeTo(current, m and 0 or VOLUME) end
end
btn.Activated:Connect(function() setMuted(not muted) end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.M then setMuted(not muted) end
end)

-- follow the player's tower
local stats = player:WaitForChild("leaderstats", 30)
local tower = stats and stats:WaitForChild("Tower", 30)
if tower then tower.Changed:Connect(pick) end
pick()
