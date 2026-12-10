-- BuildLevel (Script) -> put in ServerScriptService
-- SCAFFOLD — bake-in after F5.
-- Reads ReplicatedStorage.Levels and builds the 3 towers + boss run on server start:
--   Workspace.Checkpoints: tower start pads "1", "2", "3" and the boss arena pad "4"
--   Workspace.Course:      every platform (attribute Level = 1..18, boss run = 19)
--   Workspace.Coins:       3 coins per level
--   Workspace.ChipmasterSpot
-- Built only when Workspace.Checkpoints is empty, so a baked-in course is never touched.
--
-- Obstacles (see ReplicatedStorage.Levels for the list of kinds). Every dangerous one warns first:
--   conveyors flash white 0.5 s before flipping, vanishing tiles and falling platforms jitter 0.5 s
--   before they go, the laser floor flashes red 0.5 s before each sweep, and wall-jump strips glow
--   as you get close (TowerClient). Jump pads launch on the client (TowerClient, attribute Launch).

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
	return color:Lerp(Color3.new(0, 0, 0), 0.35) -- lighter than before so platforms read against the sky
end

-- One danger colour for everything that can send you back: lasers, vanishing tiles, falling platforms
local DANGER = Color3.fromRGB(255, 35, 35)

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

local function makeDisappearing(p, phase, solid)
	solid = solid or 1.1
	local color, base = p.Color, p.CFrame
	task.spawn(function()
		task.wait(phase % (solid + 0.9))
		while p.Parent do
			-- cycle: solid (from the level's TimingWindow), jitter + flash 0.5 s (the warning), gone 0.4 s
			p.Transparency, p.CanCollide, p.Color, p.CFrame = 0, true, color, base
			task.wait(solid)
			for i = 1, 5 do
				p.CFrame = base * CFrame.new((i % 2 == 0) and 0.15 or -0.15, 0, 0)
				p.Color = (i % 2 == 0) and color or Color3.new(1, 1, 1)
				task.wait(0.1)
			end
			p.CFrame = base
			p.Transparency, p.CanCollide = 0.9, false
			task.wait(0.4)
		end
	end)
end

-- Falling platform: land on it, it jitters 0.5 s (the warning), drops away for 2.5 s, comes back
local function makeFalling(p, hold)
	local color, base, busy = p.Color, p.CFrame, false
	p.Touched:Connect(function(hit)
		if busy or not hit.Parent or not hit.Parent:FindFirstChildOfClass("Humanoid") then return end
		busy = true
		task.wait(hold or 0) -- the level's TimingWindow, then the 0.5 s warning
		for i = 1, 5 do
			p.CFrame = base * CFrame.new((i % 2 == 0) and 0.15 or -0.15, 0, (i % 2 == 0) and -0.15 or 0.15)
			p.Color = (i % 2 == 0) and color or Color3.fromRGB(255, 120, 60)
			task.wait(0.1)
		end
		p.CFrame, p.Color = base, color
		p.Transparency, p.CanCollide = 0.85, false
		task.wait(2.5)
		p.Transparency, p.CanCollide = 0, true
		busy = false
	end)
end

-- Sliding platform: moves side to side; its velocity is set too, so players ride along
local sliders = {}
local function makeSlide(p, right, amp, period, phase)
	table.insert(sliders, { Part = p, Base = p.CFrame, Right = right, Amp = amp, W = 2 * math.pi / period, Phase = phase })
end

-- Truss ladder on the near face of a tall block
local function makeTruss(p, plat, parent)
	local F = plat.Dir
	local height = plat.Top - plat.PrevTop
	local along = (F.Z ~= 0) and plat.Size.Z or plat.Size.X
	local truss = Instance.new("TrussPart")
	truss.Name = p.Name .. "_Truss"
	truss.Anchored = true
	truss.Size = Vector3.new(2, math.max(2, height), 2)
	truss.CFrame = CFrame.new(Vector3.new(plat.Pos.X, plat.PrevTop + height / 2, plat.Pos.Z) - F * (along / 2 + 1))
	truss.Color = Color3.fromRGB(200, 200, 210)
	truss:SetAttribute("Level", p:GetAttribute("Level"))
	truss.Parent = parent
end

-- Laser: a red bar sweeping along a wide platform, jump over it. Floor flashes red 0.5 s first.
local function makeLaser(p, plat, speed, g, safe, parent, pause)
	local F = plat.Dir
	local right = Vector3.new(F.Z, 0, -F.X)
	local across = (F.Z ~= 0) and plat.Size.X or plat.Size.Z
	local along = (F.Z ~= 0) and plat.Size.Z or plat.Size.X
	local y = plat.Top + 1.4
	local a = Vector3.new(plat.Pos.X, y, plat.Pos.Z) - F * (along / 2 - 1)
	local b = Vector3.new(plat.Pos.X, y, plat.Pos.Z) + F * (along / 2 - 1)
	local look = CFrame.lookAt(Vector3.zero, right)
	local bar = Instance.new("Part")
	bar.Name = p.Name .. "_Laser"
	bar.Anchored, bar.CanCollide = true, false
	bar.Size = Vector3.new(0.6, 0.6, across + 1)
	bar.Color, bar.Material = DANGER, Enum.Material.Neon
	bar.CFrame = look.Rotation + a
	bar:SetAttribute("Laser", true)
	bar:SetAttribute("Level", g)
	bar:SetAttribute("Safe", safe)
	bar.Parent = parent
	local floorColor = p.Color
	task.spawn(function()
		local to = b
		while bar.Parent do
			task.wait(pause or 0.7)
			for _ = 1, 2 do -- warning: floor flashes red for 0.5 s
				p.Color = Color3.fromRGB(255, 40, 40)
				task.wait(0.15)
				p.Color = floorColor
				task.wait(0.1)
			end
			local t = TweenService:Create(bar, TweenInfo.new((along - 2) / speed, Enum.EasingStyle.Linear), { CFrame = look.Rotation + to })
			t:Play()
			t.Completed:Wait()
			to = (to == b) and a or b
		end
	end)
end

-- Catch floor under slide/fall platforms in Safe levels: miss, land here, climb back
local function makeNet(plat, amp, color, parent, g)
	local F = plat.Dir
	local across = ((F.Z ~= 0) and plat.Size.X or plat.Size.Z) + 2 * amp + 6
	local along = ((F.Z ~= 0) and plat.Size.Z or plat.Size.X) + 2 * (plat.Gap or 2) + 2
	part({ Name = "Net", Size = (F.Z ~= 0) and Vector3.new(across, 1, along) or Vector3.new(along, 1, across),
		Position = plat.Pos - Vector3.new(0, 4, 0), Color = color, Material = Enum.Material.ForceField,
		Parent = parent, Attributes = { Level = g } })
end

-- Theme decor beside each level (never on the path, never solid)
local function addDecor(level, parent)
	local plat = level.Platforms[1]
	if not plat then return end
	local F = plat.Dir
	local right = Vector3.new(F.Z, 0, -F.X)
	local across = (F.Z ~= 0) and plat.Size.X or plat.Size.Z
	for _, side in ipairs({ -1, 1 }) do
		local base = Vector3.new(plat.Pos.X, plat.Top, plat.Pos.Z) + right * side * (across / 2 + 4)
		if level.TowerIndex == 1 then -- factory crates
			for k = 0, 1 do
				part({ Name = "Crate", Size = Vector3.new(3, 3, 3), Position = base + Vector3.new(0, 1.5 + 3 * k, 0) + F * k * 0.6,
					Color = Color3.fromRGB(150, 110, 60), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = parent })
			end
		elseif level.TowerIndex == 2 then -- server rack with blinking lights
			local rack = part({ Name = "Rack", Size = Vector3.new(3, 9, 3), Position = base + Vector3.new(0, 4.5, 0),
				Color = Color3.fromRGB(25, 22, 35), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
			for k = 1, 4 do
				part({ Name = "RackLight", Size = Vector3.new(0.4, 0.4, 0.4), Position = rack.Position + Vector3.new(0, k * 2 - 5, 0) - right * side * 1.6,
					Color = Color3.fromRGB(160, 60, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = parent,
					Attributes = { Blink = k } })
			end
		else -- steam vent
			local vent = part({ Name = "Vent", Size = Vector3.new(3, 1, 3), Position = base + Vector3.new(0, 0.5, 0),
				Color = Color3.fromRGB(60, 20, 20), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
			local steam = Instance.new("ParticleEmitter")
			steam.Color = ColorSequence.new(Color3.fromRGB(230, 230, 230))
			steam.Transparency = NumberSequence.new(0.4, 1)
			steam.Size = NumberSequence.new(1, 4)
			steam.Lifetime = NumberRange.new(1.5, 2.5)
			steam.Speed = NumberRange.new(6, 10)
			steam.Rate = 8
			steam.EmissionDirection = Enum.NormalId.Top
			steam.Parent = vent
		end
	end
end

-- Safe levels: low see-through rails on both sides of every platform, so nobody can fall off.
local function addRails(level, course, g)
	local nextLevel = Levels[g + 1]
	local nextDir = nextLevel and nextLevel.Platforms[1] and nextLevel.Platforms[1].Dir
	local function rail(size, pos)
		part({ Name = "Rail", Size = size, Position = pos, Color = level.Theme, Material = Enum.Material.Glass,
			Transparency = 0.6, Parent = course, Attributes = { Level = g } })
	end
	for i, plat in ipairs(level.Platforms) do
		if plat.Kind == "slide" or plat.Kind == "fall" then continue end -- moving platforms get a catch floor instead
		local F = plat.Dir
		local right = Vector3.new(F.Z, 0, -F.X)
		local across = (F.Z ~= 0) and plat.Size.X or plat.Size.Z
		local along = (F.Z ~= 0) and plat.Size.Z or plat.Size.X
		local up = Vector3.new(0, plat.Size.Y / 2 + 2, 0)
		local isLast = (i == #level.Platforms)
		for _, side in ipairs({ -1, 1 }) do
			-- the last platform stays open on the side where the next level turns off
			local opensNext = isLast and nextDir and (right * side):Dot(nextDir) > 0.5
			if not opensNext then
				rail((F.Z ~= 0) and Vector3.new(0.4, 4, along) or Vector3.new(along, 4, 0.4),
					plat.Pos + right * side * (across / 2 + 0.2) + up)
			end
		end
		if isLast then -- cap the far end: the path turns here
			rail((F.Z ~= 0) and Vector3.new(across, 4, 0.4) or Vector3.new(0.4, 4, across),
				plat.Pos + F * (along / 2 + 0.2) + up)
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

-- Teaching rule (hardcoded): every level must run
--   start -> intro (new technique, safe) -> practice (new technique) -> test (previous level's
--   technique, then the new one) -> run -> end,
-- use only techniques it or an earlier level introduced, and introduce exactly one.
-- A level that breaks this is reported in Output so it gets fixed before publishing.
local function checkTeaching()
	local order = { start = 1, intro = 2, practice = 3, test = 4, run = 5, checkpoint = 5, ["end"] = 6 }
	local known = {}
	for g, level in ipairs(Levels) do
		local rank, problems, newOnes = 0, {}, {}
		local prev = Levels.Techniques and Levels.Techniques[math.max(1, g - 1)]
		for _, plat in ipairs(level.Platforms) do
			local r = order[plat.Role] or 0
			if r < rank then table.insert(problems, "role '" .. tostring(plat.Role) .. "' out of order") end
			rank = math.max(rank, r)
			if plat.Role == "intro" or plat.Role == "practice" then
				if plat.Tech ~= level.NewTechnique then table.insert(problems, plat.Role .. " is not the new technique") end
			end
			if plat.Tech and plat.Tech ~= level.NewTechnique and not known[plat.Tech] and plat.Tech ~= prev then
				table.insert(problems, "uses '" .. plat.Tech .. "' before it was introduced")
			end
		end
		known[level.NewTechnique or ""] = true
		for t in pairs(known) do newOnes[t] = true end
		if #problems > 0 then
			warn(("[BuildLevel] Level %d breaks the teaching rule: %s"):format(g, table.concat(problems, "; ")))
		end
	end
end
checkTeaching()

-- Course --------------------------------------------------------------------
if #checkpoints:GetChildren() == 0 then
	local course = ensureFolder(Workspace, "Course")

	for t, pos in ipairs(Levels.TowerPads) do
		local color = Levels[(t - 1) * Levels.LevelsPerTower + 1].Theme
		local pad = part({ Name = tostring(t), Size = Vector3.new(14, 1, 14), Position = pos, Color = color,
			Material = Enum.Material.Neon, Parent = checkpoints,
			Attributes = { Level = (t - 1) * Levels.LevelsPerTower + 1, CP = Levels.TowerPadCP and Levels.TowerPadCP[t] } })
		addLight(pad, color, 24)
	end

	for g, level in ipairs(Levels) do
		-- each level in a tower gets its own shade so neighbouring stages don't blur together
		local theme = level.Theme:Lerp(Color3.new(1, 1, 1), ((level.LevelIndex - 1) % 3) * 0.18)
		for _, plat in ipairs(level.Platforms) do
			-- every timed mechanic uses this platform's TimingWindow (intro steps get a slow one)
			local tn = Levels.Tune(plat.Timing or level.TimingWindow or 1.2)
			local name = ("T%dL%d_%s%d"):format(level.TowerIndex, level.LevelIndex, plat.Kind, plat.Index)
			local p = part({ Name = name, Size = plat.Size, Position = plat.Pos, Color = dim(theme),
				Material = Enum.Material.Metal, Parent = course, Attributes = { Level = g } })
			local kind = plat.Kind
			local right = Vector3.new(plat.Dir.Z, 0, -plat.Dir.X)
			if kind ~= "s" and kind ~= "truss" then
				p.Material, p.Color = Enum.Material.Neon, theme
			end
			if kind == "conv" then
				makeConveyor(p, plat.Dir, tn.Conv)
			elseif kind == "tile" then
				p.Color = DANGER
				makeDisappearing(p, plat.PhaseOffset or 0, tn.TileSolid)
			elseif kind == "rot" then
				makeRotating(p, tn.Rot)
			elseif kind == "pad" then
				p.Color = Color3.fromRGB(255, 220, 40)
				p:SetAttribute("Launch", plat.Launch)
				addLight(p, p.Color, 14)
			elseif kind == "truss" then
				makeTruss(p, plat, course)
			elseif kind == "slide" then
				makeSlide(p, right, tn.SlideAmp, tn.SlideTime, plat.Index * 0.7)
			elseif kind == "fall" then
				p.Color = DANGER
				makeFalling(p, tn.FallDelay)
			elseif kind == "laser" then
				p.Material, p.Color = Enum.Material.Metal, dim(theme)
				makeLaser(p, plat, tn.Laser, g, plat.Safe or false, course, tn.LaserPause)
			end
			-- level checkpoint (start / middle / thirds): green stripe across the platform
			if plat.CP then
				p:SetAttribute("CP", plat.CP)
				local across = (plat.Dir.Z ~= 0) and plat.Size.X or plat.Size.Z
				part({ Name = name .. "_CPStripe", Size = (plat.Dir.Z ~= 0) and Vector3.new(across, 0.2, 1.2) or Vector3.new(1.2, 0.2, across),
					Position = Vector3.new(plat.Pos.X, plat.Top + 0.1, plat.Pos.Z), Color = Color3.fromRGB(118, 255, 3),
					Material = Enum.Material.Neon, CanCollide = false, Parent = course })
			end
			-- safe introduction: a catch floor under (and before) every intro step
			if plat.Safe and kind ~= "wall" and kind ~= "truss" then
				makeNet(plat, (kind == "slide") and tn.SlideAmp or 0, theme, course, g)
			end
			if kind == "wall" then
				p.Color = theme
				p:SetAttribute("WallJump", true)
				-- white strip on the wall face; TowerClient makes it glow as you get close
				local strip = part({ Name = name .. "_Strip", Size = (plat.Dir.Z ~= 0) and Vector3.new(plat.Size.X, 0.4, 0.2) or Vector3.new(0.2, 0.4, plat.Size.Z),
					Position = plat.Pos - plat.Dir * (((plat.Dir.Z ~= 0) and plat.Size.Z or plat.Size.X) / 2 + 0.1),
					Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CanCollide = false, Parent = course,
					Attributes = { WallStrip = true } })
				addLight(strip, theme, 10)
			end
			-- "beam" is just a 1-stud neon part
		end
		addDecor(level, course)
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
		Material = Enum.Material.Metal, Parent = checkpoints,
		Attributes = { Level = 19, CP = Levels.TowerPadCP and Levels.TowerPadCP[4] } })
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

-- Background: haze, clouds, dark factory ground and a ring of distant city towers with
-- glowing windows. All built-in Roblox effects and plain parts, no uploaded assets.
local function buildBackground()
	if Workspace:FindFirstChild("Skyline") then return end
	local Lighting = game:GetService("Lighting")
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.22 -- light haze: distant skyline fades, the course stays sharp
		atmo.Offset = 0.25
		atmo.Color = Color3.fromRGB(190, 200, 230)
		atmo.Decay = Color3.fromRGB(90, 80, 130)
		atmo.Glare = 0.3
		atmo.Haze = 0.6
		atmo.Parent = Lighting
	end
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Color = Color3.fromRGB(35, 36, 42)
		baseplate.Material = Enum.Material.Concrete
		local tex = baseplate:FindFirstChildOfClass("Texture")
		if tex then tex:Destroy() end
	end

	local skyline = Instance.new("Folder")
	skyline.Name = "Skyline"
	skyline.Parent = Workspace
	-- ring sits outside the whole course (long levels spiral far out)
	local minP, maxP = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
	for _, level in ipairs(Levels) do
		for _, p in ipairs(level.PlatformPositions) do
			minP = Vector3.new(math.min(minP.X, p.X), 0, math.min(minP.Z, p.Z))
			maxP = Vector3.new(math.max(maxP.X, p.X), 0, math.max(maxP.Z, p.Z))
		end
	end
	local center = (minP + maxP) / 2
	local reach = math.max((maxP - minP).Magnitude / 2, 200)
	local glows = { Color3.fromRGB(0, 140, 255), Color3.fromRGB(160, 60, 255), Color3.fromRGB(255, 40, 60), Color3.fromRGB(118, 255, 3) }
	local rng = Random.new(7) -- fixed seed: same skyline every server
	local COUNT = 28
	for i = 1, COUNT do
		local angle = (i / COUNT) * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local dist = reach + rng:NextNumber(130, 220)
		local w, d = rng:NextNumber(24, 50), rng:NextNumber(24, 50)
		local h = rng:NextNumber(80, 260)
		local pos = center + Vector3.new(math.cos(angle) * dist, h / 2, math.sin(angle) * dist)
		local tower = part({ Name = "Building", Size = Vector3.new(w, h, d), CFrame = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z)),
			Color = Color3.fromRGB(28, 28, 36), Material = Enum.Material.Metal, CanCollide = false, CastShadow = false, Parent = skyline })
		local glow = glows[rng:NextInteger(1, #glows)]
		-- window strips on the face looking at the course
		for k = 1, math.floor(h / 22) do
			part({ Name = "Windows", Size = Vector3.new(w * 0.8, 1.2, 0.4),
				CFrame = tower.CFrame * CFrame.new(0, -h / 2 + k * 22, -d / 2 - 0.2),
				Color = glow, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = skyline })
		end
		-- antenna light on top
		part({ Name = "Beacon", Size = Vector3.new(2, 2, 2), Position = pos + Vector3.new(0, h / 2 + 1, 0),
			Color = glow, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = skyline })
	end
end
buildBackground()

-- Conveyors flip direction every 3 seconds; they flash white for 0.5 s first (the warning)
if #conveyors > 0 then
	task.spawn(function()
		local forward = true
		while true do
			task.wait(2.5)
			for _, c in ipairs(conveyors) do c.Part.Color = Color3.new(1, 1, 1) end
			task.wait(0.5)
			forward = not forward
			for _, c in ipairs(conveyors) do
				c.Part.AssemblyLinearVelocity = c.Dir * c.Speed * (forward and 1 or -1)
				c.Part.Color = forward and c.Color or dim(c.Color)
			end
		end
	end)
end

-- Sliding platforms: move every frame and carry their riders
if #sliders > 0 then
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, s in ipairs(sliders) do
			local x = math.sin(s.W * t + s.Phase)
			s.Part.CFrame = s.Base + s.Right * s.Amp * x
			s.Part.AssemblyLinearVelocity = s.Right * s.Amp * s.W * math.cos(s.W * t + s.Phase)
		end
	end)
end

-- Server room rack lights blink
local course = Workspace:FindFirstChild("Course")
if course then
	local lights = {}
	for _, d in ipairs(course:GetChildren()) do
		if d:GetAttribute("Blink") then table.insert(lights, d) end
	end
	if #lights > 0 then
		task.spawn(function()
			local tick = 0
			while true do
				tick += 1
				for _, l in ipairs(lights) do
					local on = ((tick + l:GetAttribute("Blink")) % 3) ~= 0
					l.Color = on and Color3.fromRGB(160, 60, 255) or Color3.fromRGB(40, 255, 120)
				end
				task.wait(0.4)
			end
		end)
	end
end
