-- CoinSpin (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Makes every coin (Floor 1 Workspace.Coins, Floor 2 F2Coin_*) stand on its edge, spin and bob.
-- Visual only: the server's coin parts stay where they were built, so pickup (Touched, Insider
-- magnet distance) is unchanged. Collected coins are invisible (Transparency 1) and are skipped.
-- UNTESTED until someone plays it.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SPIN_PERIOD = 2.4 -- seconds per full turn
local BOB_HEIGHT = 0.45 -- studs up and down from the build height
local BOB_PERIOD = 2.0 -- seconds per bob
local MAX_DIST = 220 -- coins farther than this from the camera aren't moved

local coins = {} -- part -> { base = Vector3, phase = number }

local function track(part)
	if not part:IsA("BasePart") or coins[part] then return end
	local p = part.Position
	coins[part] = { base = p, phase = (p.X * 0.13 + p.Z * 0.07) % (2 * math.pi) }
end
local function watch(folder, pattern)
	for _, d in ipairs(folder:GetDescendants()) do
		if d.Name:match(pattern) then track(d) end
	end
	folder.DescendantAdded:Connect(function(d)
		if d.Name:match(pattern) then track(d) end
	end)
	folder.DescendantRemoving:Connect(function(d) coins[d] = nil end)
end

task.spawn(function()
	local f1 = Workspace:WaitForChild("Coins", 30)
	if f1 then watch(f1, "^Coin_") end
end)
task.spawn(function()
	local course = Workspace:WaitForChild("Course", 30)
	local f2 = course and course:WaitForChild("Floor2", 60)
	if f2 then watch(f2, "^F2Coin_") end
end)

local spinRate = 2 * math.pi / SPIN_PERIOD
local bobRate = 2 * math.pi / BOB_PERIOD
local parts, cframes = {}, {}

RunService.RenderStepped:Connect(function()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	local n = 0
	for part, c in pairs(coins) do
		if part.Transparency < 1 and (c.base - camPos).Magnitude < MAX_DIST then
			n += 1
			parts[n] = part
			-- cylinder axis is X; turning about Y keeps the face upright and spins it
			cframes[n] = CFrame.new(c.base + Vector3.new(0, BOB_HEIGHT * math.sin(t * bobRate + c.phase), 0))
				* CFrame.Angles(0, t * spinRate + c.phase, 0)
		end
	end
	for i = n + 1, #parts do parts[i], cframes[i] = nil, nil end
	if n > 0 then Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged) end
end)
