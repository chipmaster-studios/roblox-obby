-- BuildLevel (Script) -> put in ServerScriptService
-- SCAFFOLD — bake-in after F5.
-- Reads ReplicatedStorage.Levels and builds the 3 towers + boss run on server start:
--   Workspace.Checkpoints: tower start pads "1", "2", "3" and the boss arena pad "4"
--   Workspace.Course:      every platform (attribute Level = 1..18, boss run = 19)
--   Workspace.Coins:       3 coins per level
--   Workspace.ChipmasterSpot
-- Built only when Workspace.Checkpoints is empty, so a baked-in course is never touched.
--
-- Core mechanics (one per level):
--   rotating_platform  plank spinning around its centre (TweenService, continuous)
--   conveyor_reverse   belt that flips direction every 3 seconds
--   disappearing_tile  visible -> warning flash -> gone -> back, 2 second cycle
--   narrow_beam        1-stud beam ending at a wall you must wall-jump (TowerClient handles the jump)

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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
ensureFolder(Workspace, "KillBricks") -- kept for compatibility; falling is handled by DeathY now
local coins = ensureFolder(Workspace, "Coins")
ensureFolder(ServerStorage, "Companions")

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
		if k ~= "Parent" and k ~= "Attributes" then
			p[k] = v
		end
	end
	for k, v in pairs(props.Attributes or {}) do
		p:SetAttribute(k, v)
	end
	p.Parent = props.Parent
	return p
end

local function addLight(p, color, range)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 12
	light.Brightness = 1.5
	light.Parent = p
end

local function dim(color)
	return color:Lerp(Color3.new(0, 0, 0), 0.55)
end

-- Mechanics -----------------------------------------------------------------
local conveyors = {}

local function makeRotating(p, speed)
	local base = p.CFrame
	local angle = Instance.new("NumberValue")
	angle.Name = "Angle"
	angle.Parent = p
	angle.Changed:Connect(function(deg)
		p.CFrame = base * CFrame.Angles(0, math.rad(deg), 0)
	end)
	TweenService:Create(angle, TweenInfo.new(360 / speed, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Value = 360 }):Play()
end

local function makeConveyor(p, dir, speed)
	p.Material = Enum.Material.DiamondPlate
	table.insert(conveyors, { Part = p, Dir = dir, Speed = speed, Color = p.Color })
	p.AssemblyLinearVelocity = dir * speed
end

local function makeDisappearing(p, phase)
	local color = p.Color
	task.spawn(function()
		task.wait(phase % 2)
		while p.Parent do
			-- 2 s cycle: visible 1.2 s, warning flash 0.4 s, gone 0.4 s
			p.Transparency, p.CanCollide, p.Color = 0, true, color
			task.wait(1.2)
			for _ = 1, 2 do
				p.Transparency, p.Color = 0.6, Color3.new(1, 1, 1)
				task.wait(0.1)
				p.Transparency, p.Color = 0, color
				task.wait(0.1)
			end
			p.Transparency, p.CanCollide = 0.9, false
			task.wait(0.4)
		end
	end)
end

-- Safe levels: low see-through rails on both sides of every platform, so nobody can fall off.
local function addRails(level, course, g)
	for _, plat in ipairs(level.Platforms) do
		local F = plat.Dir
		local right = Vector3.new(F.Z, 0, -F.X)
		local across = (F.Z ~= 0) and plat.Size.X or plat.Size.Z
		local along = (F.Z ~= 0) and plat.Size.Z or plat.Size.X
		for _, side in ipairs({ -1, 1 }) do
			part({ Name = "Rail", Size = (F.Z ~= 0) and Vector3.new(0.4, 4, along) or Vector3.new(along, 4, 0.4),
				Position = plat.Pos + right * side * (across / 2 + 0.2) + Vector3.new(0, plat.Size.Y / 2 + 2, 0),
				Color = level.Theme, Material = Enum.Material.Glass, Transparency = 0.6, Parent = course,
				Attributes = { Level = g } })
		end
	end
end

-- Starter coin: a low block on the Tower 1 pad with a coin on top, plus a burst for the first pickup
local function buildStartCoin()
	local sc = Levels.StartCoin
	if not sc or coins:FindFirstChild("Coin_Start") then return end
	-- rails on the start pad's back and sides (the front, +Z, leads into Level 1)
	local pad = checkpoints:FindFirstChild("1")
	if pad then
		local half, top = pad.Size.X / 2, pad.Position.Y + pad.Size.Y / 2
		for _, r in ipairs({
			{ Vector3.new(pad.Size.X, 4, 0.4), Vector3.new(0, 0, -half - 0.2) },
			{ Vector3.new(0.4, 4, pad.Size.Z), Vector3.new(half + 0.2, 0, 0) },
			{ Vector3.new(0.4, 4, pad.Size.Z), Vector3.new(-half - 0.2, 0, 0) },
		}) do
			part({ Name = "PadRail", Size = r[1], Position = Vector3.new(pad.Position.X, top + 2, pad.Position.Z) + r[2],
				Color = pad.Color, Material = Enum.Material.Glass, Transparency = 0.6, Parent = Workspace })
		end
	end
	part({ Name = "StartBlock", Size = Vector3.new(4, 2, 4), Position = sc.Block,
		Color = Color3.fromRGB(150, 110, 60), Material = Enum.Material.WoodPlanks, Parent = Workspace })
	local coin = part({ Name = "Coin_Start", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3),
		CFrame = CFrame.new(sc.Coin) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 215, 0), Material = Enum.Material.Neon, CanCollide = false, Parent = coins })
	local burst = Instance.new("ParticleEmitter") -- default texture, built into Roblox
	burst.Name = "Burst"
	burst.Enabled = false
	burst.Color = ColorSequence.new(Color3.fromRGB(255, 215, 0))
	burst.LightEmission = 1
	burst.Size = NumberSequence.new(0.6, 0)
	burst.Lifetime = NumberRange.new(0.4, 0.8)
	burst.Speed = NumberRange.new(12, 20)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Parent = coin
	addLight(coin, Color3.fromRGB(255, 215, 0), 10)
end

-- Course --------------------------------------------------------------------
if #checkpoints:GetChildren() == 0 then
	local course = ensureFolder(Workspace, "Course")

	for t, pos in ipairs(Levels.TowerPads) do
		local color = Levels[(t - 1) * Levels.LevelsPerTower + 1].Theme
		local pad = part({ Name = tostring(t), Size = Vector3.new(14, 1, 14), Position = pos, Color = color,
			Material = Enum.Material.Neon, Parent = checkpoints, Attributes = { Level = (t - 1) * Levels.LevelsPerTower + 1 } })
		addLight(pad, color, 24)
	end

	for g, level in ipairs(Levels) do
		local theme = level.Theme
		for _, plat in ipairs(level.Platforms) do
			local name = ("T%dL%d_%s%d"):format(level.TowerIndex, level.LevelIndex, plat.Kind, plat.Index)
			local p = part({ Name = name, Size = plat.Size, Position = plat.Pos, Color = dim(theme),
				Material = Enum.Material.Metal, Parent = course, Attributes = { Level = g } })
			if plat.Kind == "m" then
				p.Material = Enum.Material.Neon
				p.Color = theme
				local mech = level.CoreMechanic
				if mech == "rotating_platform" then
					makeRotating(p, level.Params.Speed)
				elseif mech == "conveyor_reverse" then
					makeConveyor(p, plat.Dir, level.Params.Speed)
				elseif mech == "disappearing_tile" then
					makeDisappearing(p, (plat.Index - 1) * level.Params.Phase)
				end
				-- narrow_beam: the beam itself is just a 1-stud neon part
			elseif plat.Kind == "wall" then
				p.Color = theme
				p:SetAttribute("WallJump", true)
				-- neon strip on the wall face so players can see where to jump
				local strip = part({ Name = name .. "_Strip", Size = (plat.Dir.Z ~= 0) and Vector3.new(plat.Size.X, 0.4, 0.2) or Vector3.new(0.2, 0.4, plat.Size.Z),
					Position = plat.Pos - plat.Dir * (((plat.Dir.Z ~= 0) and plat.Size.Z or plat.Size.X) / 2 + 0.1),
					Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CanCollide = false, Parent = course })
				addLight(strip, theme, 10)
			end
		end
		if level.Safe then
			addRails(level, course, g)
		end
		for n, pos in ipairs(level.CoinPositions) do
			part({ Name = ("Coin_%d_%d"):format(g, n), Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3),
				CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(255, 215, 0), Material = Enum.Material.Neon, CanCollide = false, Parent = coins })
		end
	end

	-- Boss arena: dark with green neon accents
	local boss = Levels.Boss
	local arena = part({ Name = "4", Size = boss.StartSize, Position = boss.StartPos, Color = boss.Color,
		Material = Enum.Material.Metal, Parent = checkpoints, Attributes = { Level = 19 } })
	for _, side in ipairs({ -1, 1 }) do -- green edge strips
		local strip = part({ Name = "ArenaStrip", Size = Vector3.new(boss.StartSize.X, 0.3, 0.6),
			Position = boss.StartPos + Vector3.new(0, 0.65, side * (boss.StartSize.Z / 2 - 0.3)),
			Color = boss.Accent, Material = Enum.Material.Neon, CanCollide = false, Parent = course,
			Attributes = { BossAccent = true } })
		addLight(strip, boss.Accent, 16)
	end
	addLight(arena, boss.Accent, 20)

	for _, plat in ipairs(boss.Platforms) do
		local p = part({ Name = ("Boss_%s%d"):format(plat.Kind, plat.Index), Size = plat.Size, Position = plat.Pos,
			Color = boss.Accent, Material = Enum.Material.Neon, Parent = course,
			Attributes = { Level = 19, BossAccent = true } })
		if plat.Kind == "rot" then
			p.Color = boss.Color
			p.Material = Enum.Material.Metal
			p:SetAttribute("BossAccent", nil)
			makeRotating(p, boss.Params.RotSpeed)
		elseif plat.Kind == "tile" then
			p:SetAttribute("OpensJaw", true) -- GiantMouth opens the jaw when a player lands here
			makeDisappearing(p, 0)
		end
	end
end

buildStartCoin()

if not Workspace:FindFirstChild("ChipmasterSpot") and Levels.Boss then
	part({ Name = "ChipmasterSpot", Size = Vector3.new(4, 1, 4), CFrame = Levels.Boss.SpotCFrame,
		Transparency = 1, CanCollide = false, Parent = Workspace })
end

-- The prototype: a glowing green chip hovering inside The Chipmaster's mouth, the goal of the
-- whole climb. Its light spills out of the open mouth so it reads from Tower 3. GiantMouth
-- handles touching it (only counts after a player has jumped into the mouth).
if not Workspace:FindFirstChild("PrototypeChip") and Levels.Boss then
	local chip = part({ Name = "PrototypeChip", Size = Vector3.new(8, 1.5, 6),
		CFrame = Levels.Boss.SpotCFrame * CFrame.new(0, 26, -6),
		Color = Color3.fromRGB(118, 255, 3), Material = Enum.Material.Neon,
		CanCollide = false, Parent = Workspace })
	part({ Name = "PrototypeChipCore", Size = Vector3.new(3, 1.7, 3), CFrame = chip.CFrame,
		Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.Metal, CanCollide = false, Parent = chip })
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(118, 255, 3)
	glow.Range = 60
	glow.Brightness = 5
	glow.Shadows = false
	glow.Parent = chip
	local beacon = Instance.new("BillboardGui") -- small marker so it reads from far below
	beacon.Size = UDim2.fromOffset(40, 40)
	beacon.LightInfluence = 0
	beacon.AlwaysOnTop = true -- visible from the spawn pad: this is where you're headed
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromScale(1, 1)
	dot.BackgroundColor3 = Color3.fromRGB(118, 255, 3)
	dot.BackgroundTransparency = 0.3
	Instance.new("UICorner", dot).CornerRadius = UDim.new(0.5, 0)
	dot.Parent = beacon
	beacon.Parent = chip
end

-- Spawn players right on the Tower 1 pad, so even if the start teleport is lost they
-- never appear on the ground under the tower.
local pad1 = checkpoints:FindFirstChild("1")
if pad1 then
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("SpawnLocation") then
			d.Anchored = true
			d.Size = Vector3.new(6, 1, 6)
			d.CFrame = pad1.CFrame + Vector3.new(0, pad1.Size.Y / 2 + 0.5, 0)
			d.Transparency = 1
			d.CanCollide = false
			d.Neutral = true
			local decal = d:FindFirstChildOfClass("Decal")
			if decal then decal:Destroy() end
		end
	end
end

-- Conveyors flip direction every 3 seconds (colour shifts so players can read it)
if #conveyors > 0 then
	task.spawn(function()
		local forward = true
		while true do
			task.wait(3)
			forward = not forward
			for _, c in ipairs(conveyors) do
				c.Part.AssemblyLinearVelocity = c.Dir * c.Speed * (forward and 1 or -1)
				c.Part.Color = forward and c.Color or dim(c.Color)
			end
		end
	end)
end
