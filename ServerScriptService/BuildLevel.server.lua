-- BuildLevel (Script) -> put in ServerScriptService
-- SCAFFOLD — bake-in after F5.
-- Reads ReplicatedStorage.Levels and generates the course on server start:
--   Workspace: Checkpoints, KillBricks, Coins, Course folders, the course, ChipmasterSpot
--   ServerStorage: Companions folder
-- Idempotent: existing folders/parts are left alone; the course is built only when
-- Workspace.Checkpoints is empty, so a course you baked in or built by hand is never touched.
-- To bake in: during F5, select Course/Checkpoints/KillBricks/Coins in the Server view,
-- copy, stop, paste into Workspace, then disable this script.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

print("[BuildLevel] SCAFFOLD — bake-in after F5.")

local function ensureFolder(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Folders other scripts wait for come first, so they exist even if Levels fails to load
local checkpoints = ensureFolder(Workspace, "Checkpoints")
local killBricks = ensureFolder(Workspace, "KillBricks")
local coins = ensureFolder(Workspace, "Coins")
ensureFolder(ServerStorage, "Companions")

-- Startup guard
local levelsModule = ReplicatedStorage:WaitForChild("Levels", 10)
if not levelsModule then
	warn("[BuildLevel] Missing ReplicatedStorage ModuleScript 'Levels'. Course not built.")
	return
end
local ok, Levels = pcall(require, levelsModule)
if not ok or type(Levels) ~= "table" or #Levels == 0 then
	warn("[BuildLevel] ReplicatedStorage.Levels failed to load: " .. tostring(Levels))
	return
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent -- parent last, so scripts see the finished part
	return p
end

local RED = Color3.fromRGB(255, 40, 40)
local spinners = {}

if #checkpoints:GetChildren() == 0 then
	local course = ensureFolder(Workspace, "Course")

	for i, level in ipairs(Levels) do
		local floor = level.Theme:Lerp(Color3.new(0, 0, 0), 0.45)

		part({ Name = tostring(i), Size = Vector3.new(12, 1, 12), Position = level.CheckpointPos,
			Color = level.Theme, Material = Enum.Material.Neon, Parent = checkpoints })

		for n, p in ipairs(level.Platforms) do
			part({ Name = ("L%d_Platform%d"):format(i, n), Size = p.Size, Position = p.Pos, Color = floor, Parent = course })
		end

		for n, o in ipairs(level.Obstacles) do
			local name = ("L%d_%s%d"):format(i, o.Type, n)
			if o.Type == "lava" or o.Type == "kill" then
				part({ Name = name, Size = o.Size, Position = o.Pos, Color = RED, Material = Enum.Material.Neon, Parent = killBricks })
			elseif o.Type == "spinner" then
				local bar = part({ Name = name, Size = o.Size, Position = o.Pos, Color = RED, Material = Enum.Material.Neon, Parent = killBricks })
				table.insert(spinners, { Part = bar, Center = o.Pos, Speed = math.rad(o.Speed), Angle = 0 })
			elseif o.Type == "moving" then
				local plat = part({ Name = name, Size = o.Size, Position = o.Pos, Color = level.Theme, Parent = course })
				plat.CFrame = plat.CFrame * CFrame.new(-o.Range, 0, 0)
				TweenService:Create(plat, TweenInfo.new(o.Period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
					{ CFrame = CFrame.new(o.Pos) * CFrame.new(o.Range, 0, 0) }):Play()
			elseif o.Type == "conveyor" then
				local belt = part({ Name = name, Size = o.Size, Position = o.Pos, Color = Color3.fromRGB(60, 60, 70),
					Material = Enum.Material.DiamondPlate, Parent = course })
				belt.AssemblyLinearVelocity = Vector3.new(0, 0, -o.Speed) -- pushes players back toward the start
			end
			-- "gap" is just a wider jump; nothing to build
		end

		for n, pos in ipairs(level.CoinPositions) do
			part({ Name = ("L%d_Coin%d"):format(i, n), Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(255, 215, 0), Material = Enum.Material.Neon, CanCollide = false, Parent = coins })
		end
	end

	-- Finish pad and the abyss (falling anywhere sends you back to your checkpoint)
	local finish = Levels.Finish
	part({ Name = "FinishPad", Size = finish.PadSize, Position = finish.PadPos,
		Color = Color3.fromRGB(118, 255, 3), Material = Enum.Material.Neon, Parent = course })
	local zone = Levels.AbyssZ
	part({ Name = "Abyss", Size = Vector3.new(160, 1, zone.Max - zone.Min),
		Position = Vector3.new(0, 0.5, (zone.Min + zone.Max) / 2),
		Color = Color3.fromRGB(90, 0, 140), Material = Enum.Material.Neon, Transparency = 0.25, Parent = killBricks })
end

if not Workspace:FindFirstChild("ChipmasterSpot") and Levels.Finish then
	part({ Name = "ChipmasterSpot", Size = Vector3.new(4, 1, 4), CFrame = Levels.Finish.SpotCFrame,
		Transparency = 1, CanCollide = false, Parent = Workspace })
end

if #spinners > 0 then
	RunService.Heartbeat:Connect(function(dt)
		for _, s in ipairs(spinners) do
			s.Angle += s.Speed * dt
			s.Part.CFrame = CFrame.new(s.Center) * CFrame.Angles(0, s.Angle, 0)
		end
	end)
end
