-- PlazaFX (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Calm idle motion for the spawn plaza, run locally so the server does no per-frame work:
--   * companion statues: slow look-around sway (+-8 deg) and a small breathing bob
--   * amber path chevrons: a soft pulse travelling front-to-back toward the arch (1.8 s loop)
--   * arch trim + plinth glows + beacon lens: gentle breathing glow
-- Uses the FX attributes SpawnPlaza sets. Only animates while the camera is within 220 studs of
-- the plaza, so it costs nothing once you're climbing. Nothing frantic: every cycle is >= 1.8 s.
-- UNTESTED until someone plays it.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local plaza = Workspace:WaitForChild("SpawnPlaza", 60)
if not plaza then return end

local statues, chevrons, breathers = {}, {}, {}
local function collect(inst)
	local fx = inst:GetAttribute("FX")
	if not fx then return end
	if fx == "statue" and inst:IsA("Model") then
		table.insert(statues, { model = inst, home = inst:GetPivot(), phase = #statues * 1.3 })
	elseif fx:sub(1, 7) == "chevron" and inst:IsA("BasePart") then
		table.insert(chevrons, { part = inst, index = tonumber(fx:sub(8)) or 1 })
	elseif (fx == "trim" or fx == "plinth" or fx == "lens") and inst:IsA("BasePart") then
		table.insert(breathers, { part = inst, base = inst.Transparency, phase = #breathers * 0.7 })
	end
end
collect(plaza)
for _, d in ipairs(plaza:GetDescendants()) do collect(d) end

local centre = plaza:GetPivot().Position
local camera = Workspace.CurrentCamera

-- First view: when your character appears on the Tower 1 pad, start the camera behind you looking
-- down the path (arch title framed, squad on both sides). Once per character; you can orbit freely.
local Players = game:GetService("Players")
local pad = Workspace:WaitForChild("Checkpoints"):FindFirstChild("1")
local function frame(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not pad then return end
	for _ = 1, 20 do -- wait out the server's spawn teleport (up to ~2 s)
		task.wait(0.1)
		if (root.Position - pad.Position).Magnitude < pad.Size.X / 2 + 5 then
			task.wait(0.35)
			camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 7, -15), root.Position + Vector3.new(0, 12, 25)) -- slight upward look: title + path in frame
			return
		end
	end
end
Players.LocalPlayer.CharacterAdded:Connect(frame)
if Players.LocalPlayer.Character then task.spawn(frame, Players.LocalPlayer.Character) end

RunService.RenderStepped:Connect(function()
	if not camera or (camera.CFrame.Position - centre).Magnitude > 220 then return end
	local t = os.clock()
	for _, s in ipairs(statues) do
		local yaw = math.rad(8) * math.sin(t * 0.55 + s.phase)
		local bob = 0.12 * math.sin(t * 1.4 + s.phase)
		s.model:PivotTo(s.home * CFrame.new(0, bob, 0) * CFrame.Angles(0, yaw, 0))
	end
	for _, c in ipairs(chevrons) do
		-- pulse travels 1 -> 2 -> 3 (toward the arch); transparency 0 (bright) .. 0.65 (dim)
		local k = 0.5 + 0.5 * math.cos(2 * math.pi * (t / 1.8 - (c.index - 1) / 3))
		c.part.Transparency = 0.35 * (1 - k) -- never fades enough to blend into the blue pad
	end
	for _, b in ipairs(breathers) do
		b.part.Transparency = math.clamp(b.base + 0.25 * (0.5 + 0.5 * math.sin(t * 1.2 + b.phase)), 0, 0.9)
	end
end)
