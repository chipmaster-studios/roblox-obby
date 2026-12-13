-- ObstacleLibrary (ModuleScript) -> put in ReplicatedStorage
-- Shared obstacle modules. Levels.lua lists module NAMES + params; BuildLevel calls
-- Library[Name].BuildFunction(params) and parents the returned Model.
--
-- Entry: { Name, Category, BuildFunction, DefaultParams, DifficultyTier (1-5), TeachSafe, Footprint }
--   Footprint(params) -> { Length, Rise, MinRise, ExitWidth } so Levels.lua can lay out a level
--   (and place coins/checkpoints) without building anything.
--
-- Every module is built in a local frame at params.Origin (a CFrame on the top surface of the
-- previous platform's far edge + the gap, LookVector = forward), and ends with a 6-stud exit pad.
-- Common params: Origin, Width, Timing (s), Gap (studs, internal gaps never exceed it or 4-5),
-- Safe (teach mode: hazards send you back to the level start instead of killing), SafeReturn
-- (CFrame), Color (theme), CP (checkpoint index).
--
-- Rules every module follows: all parts anchored server-side (exceptions: the spinning bar's
-- invisible hitbox, welded to the anchored bar, and pushable_block, which is meant to be pushed). Plain Parts only (CollisionFidelity applies to meshes/unions, so there is none to set).
-- Lethal parts are bright red neon (DANGER). Every timed hazard flashes/jitters for 0.5 s first.
-- Gaps stay inside jump physics: flat/up to +2 <= 7 studs, +3 <= 6 studs.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DANGER = Color3.fromRGB(255, 35, 35)
local FLASH = Color3.new(1, 1, 1)
local G = 196.2

local Lib = {}
Lib.DANGER = DANGER

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function model(name)
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function P(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Metal
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- local frame: `along` metres forward, `up` above the origin's top surface, `side` to the right
local function at(o, along, up, side)
	return o * CFrame.new(side or 0, up, -along)
end

-- flat platform whose TOP is at `top`, spanning along a..b
local function slab(parent, o, a, b, top, width, props)
	props = props or {}
	props.Size = Vector3.new(width, 1, b - a)
	props.CFrame = at(o, (a + b) / 2, top - 0.5, props.Side or 0)
	props.Side = nil
	props.Color = props.Color or Color3.fromRGB(120, 120, 130)
	return P(parent, props)
end

local function exitPad(m, o, L, top, width, p)
	return slab(m, o, L - 6, L, top, width, { Name = "Exit", Color = p.Color })
end

local function charOf(hit)
	local c = hit and hit.Parent
	if c and Players:GetPlayerFromCharacter(c) then
		return c
	end
end

-- Hazard hit: teach mode sends you back to the level start, otherwise it is lethal.
local recent = setmetatable({}, { __mode = "k" })
local function hurt(character, p)
	if recent[character] and os.clock() - recent[character] < 1 then return end
	recent[character] = os.clock()
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	if p.Safe and p.SafeReturn then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then root.AssemblyLinearVelocity = Vector3.zero end
		character:PivotTo(p.SafeReturn)
	else
		hum.Health = 0
	end
end
local function lethal(part, p)
	part.Color, part.Material = DANGER, Enum.Material.Neon
	part.Touched:Connect(function(hit)
		local c = charOf(hit)
		if c then hurt(c, p) end
	end)
end

-- 0.5 s warning: flash between white and the part's colour (5 x 0.1 s), optional jitter
local function warn05(part, jitter)
	local color, base = part.Color, part.CFrame
	for i = 1, 5 do
		part.Color = (i % 2 == 1) and FLASH or color
		if jitter then
			part.CFrame = base * CFrame.new((i % 2 == 0) and 0.15 or -0.15, 0, 0)
		end
		task.wait(0.1)
	end
	part.Color = color
	if jitter then part.CFrame = base end
end

local function loop(m, fn)
	task.spawn(function()
		while m.Parent == nil do task.wait(0.2) end -- start once built into the world
		while m.Parent do fn() end
	end)
end

local function gapOf(p, cap) return math.min(p.Gap or 4, cap or 4) end
local function width(p, min) return math.max(p.Width or 8, min or 4) end

local entries = {}
local function def(name, category, tier, defaults, footprint, build)
	local entry = {
		Name = name,
		Category = category,
		DifficultyTier = tier,
		TeachSafe = true, -- every module has a teach mode (Safe = true)
		DefaultParams = defaults,
		Footprint = footprint,
	}
	entry.BuildFunction = function(params)
		local p = {}
		for k, v in pairs(defaults) do p[k] = v end
		for k, v in pairs(params or {}) do p[k] = v end
		p.Origin = p.Origin or CFrame.new()
		local m = model(name)
		build(m, p.Origin, p)
		return m
	end
	Lib[name] = entry
	table.insert(entries, entry)
end
local D = { Width = 8, Timing = 1.2, Gap = 4, Safe = false }

-- wall_jump: a full-width wall must be cleared by kicking off its side and rounding an end
def("wall_jump", "MOVEMENT", 2, { Width = 10, Timing = 1.2, Gap = 4, Safe = false, WallDepth = 4 },
	function(p)
		local depth = math.clamp(p.WallDepth or 4, 4, 5)
		return { Length = 12 + depth, Rise = 0, MinRise = 0, ExitWidth = math.max(p.Width or 8, 6) }
	end,
	function(m, o, p)
		local w = math.max(p.Width or 8, 6)
		local depth = math.clamp(p.WallDepth or 4, 4, 5)
		local start, wallEnd = 6, 6 + depth
		local wallKey = game:GetService("HttpService"):GenerateGUID(false)
		slab(m, o, 0, 12 + depth, 0, w, { Color = p.Color, Name = "WallJumpFloor" })

		-- It spans exactly the path width, with its side faces flush to the path edges. Its height prevents a
		-- normal jump over the top; the route is around an end, using the side face to wall-jump.
		local wall = P(m, { Name = "JumpWall", Size = Vector3.new(w, 12, depth),
			CFrame = at(o, start + depth / 2, 6, 0),
			Color = Color3.fromRGB(255, 190, 45), Material = Enum.Material.Metal })
		wall:SetAttribute("WallJump", true)
		wall:SetAttribute("WallJumpKey", wallKey)

		-- Crossing the far side without first wall-jumping from this wall sends the player back.
		local gate = P(m, { Name = "WallJumpGate", Size = Vector3.new(w + 4, 12, 0.25),
			CFrame = at(o, wallEnd + 1, 6, 0),
			Color = Color3.fromRGB(0, 220, 255), Material = Enum.Material.Neon,
			Transparency = 1, CanCollide = false })
		gate:SetAttribute("WallJumpKey", wallKey)
		local passed = setmetatable({}, { __mode = "k" })
		local crossing = setmetatable({}, { __mode = "k" })
		local function returnToEntry(character)
			local root = character:FindFirstChild("HumanoidRootPart")
			if not root then return end
			local target = at(o, start - 2, 3, 0)
			task.spawn(function()
				for _ = 1, 4 do
					if not character.Parent or not root.Parent then return end
					root.AssemblyLinearVelocity = Vector3.zero
					character:PivotTo(target)
					task.wait(0.15)
				end
			end)
		end
		gate.Touched:Connect(function(hit)
			local character = charOf(hit)
			local player = character and Players:GetPlayerFromCharacter(character)
			if not player or crossing[character] or (passed[character] and os.clock() - passed[character] < 1) then return end
			crossing[character] = true
			-- Give the server's wall-jump report time to arrive before deciding whether the
			-- player cleared this wall. A failed check returns them to the approach safely.
			task.delay(0.5, function()
				crossing[character] = nil
				if not character.Parent then return end
				if player:GetAttribute("WallJumpPass") == wallKey then
					player:SetAttribute("WallJumpPass", nil)
					passed[character] = os.clock()
				else
					returnToEntry(character) -- never kill a player at the wall-jump gate
				end
			end)
		end)

		exitPad(m, o, 12 + depth, 0, w, p)
	end)

---------------------------------------------------------------------------
-- MOVEMENT
---------------------------------------------------------------------------
-- wraparound: the path ends at a glowing portal; step in and you come out on the far side
def("wraparound", "MOVEMENT", 2, D,
	function(p) return { Length = 38, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 8, 0, w, { Color = p.Color })
		local portal = P(m, { Name = "PortalIn", Size = Vector3.new(w - 1, 6, 0.6), CFrame = at(o, 7.5, 3, 0),
			Color = Color3.fromRGB(0, 220, 255), Material = Enum.Material.Neon, Transparency = 0.35, CanCollide = false })
		P(m, { Name = "PortalOut", Size = Vector3.new(w - 1, 6, 0.6), CFrame = at(o, 28.5, 3, 0),
			Color = Color3.fromRGB(0, 220, 255), Material = Enum.Material.Neon, Transparency = 0.7, CanCollide = false })
		slab(m, o, 28, 38, 0, w, { Color = p.Color })
		local target = at(o, 31, 3, 0)
		portal.Touched:Connect(function(hit)
			local c = charOf(hit)
			if c then c:PivotTo(target) end
		end)
	end)

-- truss_flick: climb a truss, then flick-jump forward off its top onto a ledge
def("truss_flick", "MOVEMENT", 3, D,
	function(p) return { Length = 17, Rise = 10, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		local truss = Instance.new("TrussPart")
		truss.Anchored = true
		truss.Size = Vector3.new(2, 10, 2)
		truss.CFrame = at(o, 7, 5, 0)
		truss.Color = Color3.fromRGB(200, 200, 210)
		truss:SetAttribute("FlickDir", o.LookVector) -- TrussFlick client script pushes this way on jump
		truss:AddTag("TrussFlick")
		truss.Parent = m
		slab(m, o, 8 + (p.Safe and 2 or 3), 17, 10, w, { Name = "Exit", Color = p.Color })
	end)

-- head_hitter: two short hops under a low ceiling that cuts your jump short
def("head_hitter", "MOVEMENT", 4, D,
	function(p)
		local g = gapOf(p, 3)
		return { Length = 18 + 2 * g, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local w, g = width(p, 6), gapOf(p, 3)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		slab(m, o, 6 + g, 12 + g, 0, w, { Color = p.Color })
		exitPad(m, o, 18 + 2 * g, 0, w, p)
		for _, mid in ipairs({ 6 + g / 2, 12 + g * 1.5 }) do
			P(m, { Name = "Ceiling", Size = Vector3.new(w, 1, g + 4), CFrame = at(o, mid, 9.5, 0),
				Color = Color3.fromRGB(60, 60, 70) })
		end
	end)

-- slide: slippery down-ramp; jumping is switched off while you're on it
def("slide", "MOVEMENT", 2, D,
	function(p) return { Length = 26, Rise = -3, MinRise = -3, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 4, 0, w, { Color = p.Color, Name = "SlideStart" })
		local run, drop = 16, 3
		local angle = math.atan2(drop, run)
		local ramp = P(m, { Name = "Ramp", Size = Vector3.new(w, 1, math.sqrt(run * run + drop * drop)),
			CFrame = at(o, 4 + run / 2, -drop / 2, 0) * CFrame.Angles(-angle, 0, 0) * CFrame.new(0, -0.5, 0),
			Color = Color3.fromRGB(170, 220, 255), Material = Enum.Material.Ice,
			CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1) })
		local exit = exitPad(m, o, 26, -drop, w, p)
		local function setJump(hit, on)
			local c = charOf(hit)
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.UseJumpPower = false
				hum.JumpHeight = on and 7.2 or 0
			end
		end
		ramp.Touched:Connect(function(hit) setJump(hit, false) end)
		exit.Touched:Connect(function(hit) setJump(hit, true) end)
		m:FindFirstChild("SlideStart").Touched:Connect(function(hit) setJump(hit, true) end)
	end)

---------------------------------------------------------------------------
-- TIMING
---------------------------------------------------------------------------
-- beat_block: two sets of blocks swap solid/gone on a beat; the leaving set flashes 0.5 s first
def("beat_block", "TIMING", 3, D,
	function(p)
		local g, w = gapOf(p, 4), width(p, 5)
		return { Length = 6 + 4 * (w + g) + g + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g, w = gapOf(p, 4), width(p, 5)
		slab(m, o, 0, 6, 0, width(p, 6), { Color = p.Color })
		local sets = { {}, {} }
		local x = 6
		for i = 1, 4 do
			local b = slab(m, o, x + g, x + g + w, 0, w, { Name = "Beat" .. i,
				Color = (i % 2 == 1) and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(40, 200, 255), Material = Enum.Material.Neon })
			table.insert(sets[(i % 2) + 1], b)
			x += g + w
		end
		exitPad(m, o, x + g + 6, 0, width(p, 6), p)
		local beat = 1 + (p.Timing or 1.2)
		local on = 1
		local function show(set, solid)
			for _, b in ipairs(set) do
				b.CanCollide, b.Transparency = solid, solid and 0 or 0.8
			end
		end
		show(sets[1], true)
		show(sets[2], false)
		loop(m, function()
			task.wait(math.max(0.1, beat - 0.5))
			local leaving = sets[on]
			local threads = {}
			for _, b in ipairs(leaving) do table.insert(threads, task.spawn(warn05, b, false)) end
			task.wait(0.5)
			show(leaving, false)
			on = 3 - on
			show(sets[on], true)
		end)
	end)

-- vanishing_tile: three tiles that go away on a cycle (solid, 0.5 s jitter warning, gone 0.4 s)
def("vanishing_tile", "TIMING", 2, D,
	function(p)
		local g, w = gapOf(p, 4), width(p, 4)
		return { Length = 6 + 3 * (g + w) + g + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g, w = gapOf(p, 4), width(p, 4)
		slab(m, o, 0, 6, 0, width(p, 6), { Color = p.Color })
		local x = 6
		local solid = 0.6 + (p.Timing or 1.2)
		for i = 1, 3 do
			local t = slab(m, o, x + g, x + g + w, 0, w, { Name = "Tile" .. i, Color = DANGER, Material = Enum.Material.Neon })
			x += g + w
			local offset = (i - 1) * 0.4
			loop(m, function()
				if offset > 0 then task.wait(offset) offset = 0 end
				t.Transparency, t.CanCollide = 0, true
				task.wait(solid)
				warn05(t, true)
				t.Transparency, t.CanCollide = 0.9, false
				task.wait(0.4)
			end)
		end
		exitPad(m, o, x + g + 6, 0, width(p, 6), p)
	end)

-- falling_platform: land, it holds for Timing, jitters 0.5 s, unanchors and drops; resets 3 s later
def("falling_platform", "TIMING", 3, D,
	function(p)
		local g, w = gapOf(p, 4), width(p, 4)
		return { Length = 6 + 3 * (g + w) + g + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g, w = gapOf(p, 4), width(p, 4)
		slab(m, o, 0, 6, 0, width(p, 6), { Color = p.Color })
		local x = 6
		for i = 1, 3 do
			local f = slab(m, o, x + g, x + g + w, 0, w, { Name = "Fall" .. i, Color = DANGER, Material = Enum.Material.Neon })
			x += g + w
			local base, busy = f.CFrame, false
			f.Touched:Connect(function(hit)
				if busy or not charOf(hit) then return end
				busy = true
				task.wait(p.Timing or 1.2)
				warn05(f, true)
				f.Anchored = false
				pcall(function() f:SetNetworkOwner(nil) end)
				task.wait(3)
				f.Anchored = true
				f.AssemblyLinearVelocity, f.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
				f.CFrame = base -- reset
				busy = false
			end)
		end
		exitPad(m, o, x + g + 6, 0, width(p, 6), p)
	end)

---------------------------------------------------------------------------
-- HAZARD
---------------------------------------------------------------------------
-- killbrick_wall: low red lethal strips across the path; jump over them
def("killbrick_wall", "HAZARD", 2, D,
	function(p) return { Length = 22, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 22, 0, w, { Color = p.Color, Name = "Floor" })
		for _, a in ipairs({ 7, 15 }) do
			local k = P(m, { Name = "KillBrick", Size = Vector3.new(w, p.Safe and 1 or 1.5, 1), CFrame = at(o, a, (p.Safe and 1 or 1.5) / 2, 0) })
			lethal(k, p)
		end
	end)

-- laser_sweep: a red bar sweeps along a wide floor; the floor flashes 0.5 s before each sweep
def("laser_sweep", "HAZARD", 4, D,
	function(p) return { Length = 16 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w, g = width(p, 6), gapOf(p, 4)
		local floor = slab(m, o, 0, 16, 0, w, { Color = p.Color, Name = "LaserFloor" })
		exitPad(m, o, 16 + g + 6, 0, w, p)
		local bar = P(m, { Name = "LaserBar", Size = Vector3.new(w + 1, 0.6, 0.6), CFrame = at(o, 1, 1.4, 0), CanCollide = false })
		lethal(bar, p)
		local A, B = at(o, 1, 1.4, 0), at(o, 15, 1.4, 0)
		local speed = math.min(22, 9 / (p.Timing or 1.2))
		local to = B
		loop(m, function()
			task.wait(p.Timing or 1.2)
			warn05(floor, false)
			local tw = TweenService:Create(bar, TweenInfo.new(14 / speed, Enum.EasingStyle.Linear), { CFrame = to })
			tw:Play()
			tw.Completed:Wait()
			to = (to == B) and A or B
		end)
		-- tweened parts don't fire Touched reliably: also check positions
		loop(m, function()
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr.Character
				local root = c and c:FindFirstChild("HumanoidRootPart")
				if root then
					local rel = bar.CFrame:PointToObjectSpace(root.Position)
					if math.abs(rel.Z) < 1.2 and rel.Y < 2 and rel.Y > -3.2 and math.abs(rel.X) < bar.Size.X / 2 then
						hurt(c, p)
					end
				end
			end
			task.wait(0.05)
		end)
	end)

-- spinning_bar: an anchored red bar turned by Heartbeat (no physics, so it can't fling anyone).
-- A welded, non-colliding hitbox does the kill on touch; a position check backs it up.
def("spinning_bar", "HAZARD", 5, D,
	function(p) return { Length = 6 + 16 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w, g = width(p, 8), gapOf(p, 4)
		slab(m, o, 0, 22, 0, w, { Color = p.Color, Name = "BarFloor" })
		exitPad(m, o, 22 + g + 6, 0, width(p, 6), p)
		P(m, { Name = "Hub", Size = Vector3.new(1, 1.5, 1), CFrame = at(o, 14, 0.75, 0), Color = Color3.fromRGB(40, 40, 45) })
		local center = at(o, 14, 1.6, 0)
		local len = w - 1
		local bar = P(m, { Name = "SpinBar", Size = Vector3.new(len, 0.6, 0.6), CFrame = center, CanCollide = false,
			CanTouch = false, Color = DANGER, Material = Enum.Material.Neon })
		local hitbox = P(m, { Name = "SpinHitbox", Size = Vector3.new(len, 1, 1), CFrame = center, Anchored = false,
			Massless = true, CanCollide = false, Transparency = 1 })
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = bar, hitbox
		weld.Parent = bar
		lethal(hitbox, p)
		hitbox.Transparency = 1
		local omega = (2 * math.pi) / (2 + 3 * (p.Timing or 1.2)) * (p.Safe and 0.6 or 1)
		task.spawn(function()
			while m.Parent == nil do task.wait(0.2) end
			local t0 = os.clock()
			while m.Parent do
				RunService.Heartbeat:Wait()
				bar.CFrame = center * CFrame.Angles(0, omega * (os.clock() - t0), 0)
				for _, plr in ipairs(Players:GetPlayers()) do -- backup for Touched on moved parts
					local c = plr.Character
					local root = c and c:FindFirstChild("HumanoidRootPart")
					if root then
						local rel = bar.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) < len / 2 and math.abs(rel.Z) < 1.3 and rel.Y < 2 and rel.Y > -3.2 then
							hurt(c, p)
						end
					end
				end
			end
		end)
	end)

---------------------------------------------------------------------------
-- PLATFORM
---------------------------------------------------------------------------
-- shoving_platform: every few seconds the floor shoves you sideways (white flash 0.5 s first)
def("shoving_platform", "PLATFORM", 3, D,
	function(p) return { Length = 14 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w, g = width(p, 6), gapOf(p, 4)
		local floor = slab(m, o, 0, 14, 0, w, { Name = "Shover", Color = Color3.fromRGB(255, 150, 40), Material = Enum.Material.DiamondPlate })
		exitPad(m, o, 14 + g + 6, 0, w, p)
		local push = o.RightVector * (p.Safe and 8 or 14)
		local side = 1
		loop(m, function()
			task.wait(1 + (p.Timing or 1.2))
			warn05(floor, false)
			floor.AssemblyLinearVelocity = push * side
			task.wait(1)
			floor.AssemblyLinearVelocity = Vector3.zero
			side = -side
		end)
	end)

-- conveyor: moving floor; Direction = 1 carries you forward, -1 pushes you back
def("conveyor", "PLATFORM", 1, { Width = 8, Timing = 1.2, Gap = 4, Direction = 1 },
	function(p) return { Length = 14 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w, g = width(p, 6), gapOf(p, 4)
		local belt = slab(m, o, 0, 14, 0, w, { Name = "Conveyor", Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.DiamondPlate })
		local speed = math.min(18, 7 / (p.Timing or 1.2)) * (p.Safe and 0.6 or 1)
		belt.AssemblyLinearVelocity = o.LookVector * speed * (p.Direction or 1)
		local arrow = P(m, { Name = "Arrow", Size = Vector3.new(1, 0.2, 4), CFrame = at(o, 7, 0.1, 0),
			Color = Color3.fromRGB(255, 220, 40), Material = Enum.Material.Neon, CanCollide = false })
		if (p.Direction or 1) < 0 then arrow.Color = Color3.fromRGB(255, 120, 40) end
		exitPad(m, o, 14 + g + 6, 0, w, p)
	end)

-- slippery_part: near-zero-friction ice strip
def("slippery_part", "PLATFORM", 3, D,
	function(p) return { Length = 14 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local g = gapOf(p, 4)
		slab(m, o, 0, 14, 0, math.max(width(p, 4) - 2, 3), { Name = "Ice", Color = Color3.fromRGB(190, 235, 255),
			Material = Enum.Material.Ice, CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1) })
		exitPad(m, o, 14 + g + 6, 0, width(p, 6), p)
	end)

-- rotating_ring: six pads orbit a hub; ride one from the near side to the far side
def("rotating_ring", "PLATFORM", 4, D,
	function(p) return { Length = 36, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 4, 0, w, { Color = p.Color })
		exitPad(m, o, 36, 0, w, p)
		local R, center = 8, 17
		local ring = model("Ring")
		local hub = P(ring, { Name = "Hub", Size = Vector3.new(2, 1, 2), CFrame = at(o, center, -0.5, 0), Transparency = 1, CanCollide = false })
		ring.PrimaryPart = hub
		local pads = {}
		for k = 0, 5 do
			local a = k * math.pi / 3
			table.insert(pads, P(ring, { Name = "RingPad", Size = Vector3.new(4, 1, 4),
				CFrame = hub.CFrame * CFrame.new(math.cos(a) * R, 0, math.sin(a) * R),
				Color = Color3.fromRGB(80, 255, 180), Material = Enum.Material.Neon }))
		end
		ring.Parent = m
		local base = hub.CFrame
		local omega = (2 * math.pi) / (6 + 6 * (p.Timing or 1.2)) * (p.Safe and 0.6 or 1)
		local last = {}
		task.spawn(function()
			while m.Parent == nil do task.wait(0.2) end
			local t0 = os.clock()
			while m.Parent do
				local dt = RunService.Heartbeat:Wait()
				for i, pad in ipairs(pads) do last[i] = pad.Position end
				ring:PivotTo(base * CFrame.Angles(0, omega * (os.clock() - t0), 0)) -- the "SetPrimaryPartCFrame" loop
				for i, pad in ipairs(pads) do
					pad.AssemblyLinearVelocity = (pad.Position - last[i]) / math.max(dt, 1 / 240) -- carry riders
				end
			end
		end)
	end)

---------------------------------------------------------------------------
-- VERTICALITY
---------------------------------------------------------------------------
-- thin_platform: three 2-stud-wide strips
def("thin_platform", "VERTICALITY", 2, D,
	function(p)
		local g = gapOf(p, 4)
		return { Length = 6 + 3 * (g + 8) + g + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g = gapOf(p, 4)
		slab(m, o, 0, 6, 0, width(p, 6), { Color = p.Color })
		local x = 6
		for i = 1, 3 do
			slab(m, o, x + g, x + g + 8, 0, 2, { Name = "Thin" .. i, Color = p.Color, Material = Enum.Material.Neon })
			x += g + 8
		end
		exitPad(m, o, x + g + 6, 0, width(p, 6), p)
	end)

-- transparent_pathway: invisible but solid tiles; small glowing corner studs show where they are
def("transparent_pathway", "VERTICALITY", 3, D,
	function(p)
		local g = gapOf(p, 3)
		return { Length = 6 + 4 * (g + 5) + g + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g = gapOf(p, 3)
		slab(m, o, 0, 6, 0, width(p, 6), { Color = p.Color })
		local x = 6
		for i = 1, 4 do
			slab(m, o, x + g, x + g + 5, 0, 5, { Name = "Hidden" .. i, Transparency = p.Safe and 0.8 or 1, CanCollide = true })
			for _, c in ipairs({ { -2.3, x + g + 0.3 }, { 2.3, x + g + 4.7 } }) do
				P(m, { Name = "Hint", Size = Vector3.new(0.4, 0.4, 0.4), CFrame = at(o, c[2], 0.2, c[1]),
					Color = Color3.fromRGB(200, 255, 255), Material = Enum.Material.Neon, CanCollide = false })
			end
			x += g + 5
		end
		exitPad(m, o, x + g + 6, 0, width(p, 6), p)
	end)

-- ladder: plain truss climb straight up onto the next ledge (no script)
def("ladder", "VERTICALITY", 1, D,
	function(p) return { Length = 14, Rise = 10, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		local truss = Instance.new("TrussPart")
		truss.Anchored = true
		truss.Size = Vector3.new(2, 10, 2)
		truss.CFrame = at(o, 7, 5, 0)
		truss.Color = Color3.fromRGB(200, 200, 210)
		truss.Parent = m
		slab(m, o, 8, 14, 10, w, { Name = "Exit", Color = p.Color })
	end)

---------------------------------------------------------------------------
-- UTILITY
---------------------------------------------------------------------------
-- jump_pad: yellow pad launches you up onto a ledge 7 studs higher (launch runs on the client)
def("jump_pad", "UTILITY", 1, D,
	function(p) return { Length = 14, Rise = 7, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		local pad = slab(m, o, 0, 6, 0, w, { Name = "JumpPad", Color = Color3.fromRGB(255, 220, 40), Material = Enum.Material.Neon })
		pad:SetAttribute("Launch", math.sqrt(2 * G * (7 + 4)))
		slab(m, o, 8, 14, 7, w, { Name = "Exit", Color = p.Color })
	end)

-- speed_booster: green pad sets WalkSpeed 30 for 4 s, then a backward-moving runway
def("speed_booster", "UTILITY", 2, D,
	function(p) return { Length = 24 + gapOf(p, 4) + 6, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w, g = width(p, 6), gapOf(p, 4)
		local boost = slab(m, o, 0, 4, 0, w, { Name = "Booster", Color = Color3.fromRGB(40, 255, 120), Material = Enum.Material.Neon })
		local runway = slab(m, o, 4, 24, 0, w, { Name = "Runway", Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.DiamondPlate })
		runway.AssemblyLinearVelocity = -o.LookVector * (p.Safe and 6 or 10)
		exitPad(m, o, 24 + g + 6, 0, w, p)
		local boosted = setmetatable({}, { __mode = "k" })
		boost.Touched:Connect(function(hit)
			local c = charOf(hit)
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if not hum or boosted[hum] then return end
			boosted[hum] = true
			hum.WalkSpeed = 30
			task.delay(4, function()
				if hum.Parent then hum.WalkSpeed = 16 end
				boosted[hum] = nil
			end)
		end)
	end)

-- button: press the button (click/tap it or step on it) to open the gate for a few seconds
def("button", "UTILITY", 1, D,
	function(p) return { Length = 16, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 9, 0, w, { Color = p.Color })
		local button = P(m, { Name = "Button", Size = Vector3.new(2, 0.6, 2), CFrame = at(o, 4, 0.3, 0),
			Color = Color3.fromRGB(40, 255, 120), Material = Enum.Material.Neon })
		local gate = P(m, { Name = "Gate", Size = Vector3.new(w, 8, 1), CFrame = at(o, 9.5, 4, 0),
			Color = Color3.fromRGB(255, 150, 40), Material = Enum.Material.ForceField })
		slab(m, o, 10, 16, 0, w, { Name = "Exit", Color = p.Color })
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 24
		click.Parent = button
		local openUntil = 0
		local openFor = 4 + 4 * (p.Timing or 1.2)
		local function press()
			if os.clock() < openUntil then return end
			openUntil = os.clock() + openFor -- gate state lives on the server
			gate.CanCollide, gate.Transparency = false, 0.85
			button.Color = Color3.fromRGB(255, 255, 255)
			task.delay(openFor - 0.5, function()
				warn05(gate, false) -- 0.5 s warning before it shuts
				gate.CanCollide, gate.Transparency = true, 0
				button.Color = Color3.fromRGB(40, 255, 120)
			end)
		end
		click.MouseClick:Connect(press)
		button.Touched:Connect(function(hit) if charOf(hit) then press() end end)
	end)

-- checkpoint: wide pad with a green stripe; GameManager validates sequence + distance
def("checkpoint", "UTILITY", 1, { Width = 10, Rise = 1 },
	function(p) return { Length = 10, Rise = 0, MinRise = 0, ExitWidth = 10 } end,
	function(m, o, p)
		local pad = slab(m, o, 0, 10, 0, 10, { Name = "CheckpointPad", Color = p.Color })
		if p.CP then pad:SetAttribute("CP", p.CP) end
		P(m, { Name = "CPStripe", Size = Vector3.new(10, 0.2, 1.2), CFrame = at(o, 5, 0.1, 0),
			Color = Color3.fromRGB(118, 255, 3), Material = Enum.Material.Neon, CanCollide = false })
	end)

---------------------------------------------------------------------------
-- PENDULUMS (Timing). Motion is a pure function of server time (sine on Heartbeat), so every
-- player sees the same phase.
-- Carries player: HingeConstraint motor, unanchored platform.
-- If jitter exceeds 0.5 studs at the rider position, fall back to
-- anchored platform + per-frame HumanoidRootPart velocity match.
-- -> FALLBACK IN USE: a Heartbeat sine can't drive a free hinge motor deterministically, and the
--    earlier unanchored spinning bar was unstable, so platforms are ANCHORED, moved by CFrame each
--    frame, and their AssemblyLinearVelocity is set to the frame's motion so riders are carried
--    (same method as the slides/rotating ring). Platforms stay level; the arm shows the swing.
---------------------------------------------------------------------------
local function serverTime()
	return workspace:GetServerTimeNow()
end

-- Builds one pendulum: anchored pivot + arm + level platform. swingDir = unit vector of the swing.
-- Returns an update(angleRadians, dt) function and the platform.
local function pendulum(m, pivotCF, armLength, swingDir, platSize, color)
	local pivot = P(m, { Name = "Pivot", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = pivotCF,
		Color = Color3.fromRGB(90, 90, 100), Material = Enum.Material.Neon, CanCollide = false })
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 14, 0.5, Color3.fromRGB(255, 200, 120)
	light.Parent = pivot
	local arm = P(m, { Name = "Arm", Size = Vector3.new(0.4, armLength, 0.4), CFrame = pivotCF * CFrame.new(0, -armLength / 2, 0),
		Color = Color3.fromRGB(60, 60, 70), CanCollide = false, CanTouch = false })
	local plat = P(m, { Name = "PendulumPlatform", Size = platSize, CFrame = pivotCF * CFrame.new(0, -armLength - 0.5, 0),
		Color = color, Material = Enum.Material.Metal })
	local pivotPos = pivotCF.Position
	local rotation = pivotCF.Rotation
	local armRotation = CFrame.Angles(math.rad(90), 0, 0)
	local previousPos
	local function update(theta, dt)
		local offset = swingDir * (math.sin(theta) * armLength) - Vector3.new(0, math.cos(theta) * armLength + 0.5, 0)
		local newPos = pivotPos + offset
		plat.CFrame = CFrame.new(newPos) * rotation -- stays level
		plat.AssemblyLinearVelocity = dt > 0 and previousPos
			and (newPos - previousPos) / math.max(dt, 1 / 240) or Vector3.zero
		previousPos = newPos
		arm.CFrame = CFrame.lookAt(pivotPos + offset / 2, newPos) * armRotation
	end
	return update, plat, light
end

local function proximityCheck(origin)
	local nextCheck, nearby = 0, false
	return function(now)
		if now >= nextCheck then
			nextCheck = now + 0.25
			nearby = false
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and (root.Position - origin).Magnitude <= 150 then
					nearby = true
					break
				end
			end
		end
		return nearby
	end
end

-- Opt in with an origin when the update can resume directly at the current phase.
local function running(m, fn, origin)
	local isNearby = origin and proximityCheck(origin)
	local heartbeat
	local function updateConnection()
		if m:IsDescendantOf(workspace) then
			if heartbeat then return end
			local updatedLastFrame = false
			heartbeat = RunService.Heartbeat:Connect(function(dt)
				if not m:IsDescendantOf(workspace) then
					updateConnection()
					return
				end
				local t = serverTime()
				if isNearby and not isNearby(t) then
					updatedLastFrame = false
					return
				end
				fn(t, (not isNearby or updatedLastFrame) and dt or 0)
				updatedLastFrame = true
			end)
		elseif heartbeat then
			heartbeat:Disconnect()
			heartbeat = nil
		end
	end
	m.AncestryChanged:Connect(updateConnection)
	updateConnection()
end

-- Mesh skins: Blender models imported into ServerStorage.Models (see tools/blender/). A skin is
-- visual only (no collision, no touch); the plain Parts underneath still do all the gameplay. If
-- the model isn't there (fresh place, client require), skin() returns nil and the module keeps
-- its plain-Part look. Imported meshes lie along their model's -X axis; SKIN_R turns that onto
-- the obstacle's forward (-Z of `o`). `keep` lists the part names to use, the rest are dropped.
-- `anchorFn(clone)` returns the model-space CFrame that will sit on the obstacle's frame.
local ServerStorage = game:GetService("ServerStorage")
local SKIN_R = CFrame.Angles(0, -math.pi / 2, 0)
local function skin(m, modelName, keep, scale, anchorFn)
	if not RunService:IsServer() then return nil end
	local folder = ServerStorage:FindFirstChild("Models")
	local src = folder and folder:FindFirstChild(modelName)
	if not src then return nil end
	local clone = src:Clone()
	if scale and math.abs(scale - 1) > 1e-3 then clone:ScaleTo(scale) end
	local anchor = anchorFn(clone)
	local out = {}
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			if keep[d.Name] then
				d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = true, false, false, false, true
				out[d.Name] = { part = d, rel = anchor:ToObjectSpace(d.CFrame) }
			else
				d:Destroy()
			end
		end
	end
	if next(out) == nil then clone:Destroy() return nil end
	clone.Name = "Skin_" .. modelName
	clone.Parent = m
	return out
end
local function placeSkin(entry, frame)
	entry.part.CFrame = frame * SKIN_R * entry.rel
end
-- y of a part's top face, relative to its model's pivot
local function topOf(model, partName)
	local part = model:FindFirstChild(partName, true)
	return part and (part.Position.Y - model:GetPivot().Position.Y + part.Size.Y / 2) or 0
end

-- pendulum_chain: 3-5 pendulums across a gap, same period, each 0.35 s behind the last
-- (a travelling wave). Hop at each crest; an orb under each platform brightens at its crest.
def("pendulum_chain", "TIMING", 4,
	{ Width = 6, Gap = 4, Count = 4, Period = 2, PhaseOffset = 0.35, ArmLength = 10, Amplitude = 30 },
	function(p)
		local n = math.clamp(p.Count or 4, 3, 5)
		return { Length = 30 + 11 * (n - 1), Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local n = math.clamp(p.Count or 4, 3, 5)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 30 + 11 * (n - 1), 0, w, p)
		local L = p.ArmLength
		local amp = math.rad(p.Safe and 22 or p.Amplitude)
		local items = {}
		local orbOffset = CFrame.new(0, -1, 0)
		for i = 1, n do
			local update, plat = pendulum(m, at(o, 15 + 11 * (i - 1), L + 0.5, 0), L, o.LookVector, Vector3.new(w, 1, 4), p.Color)
			local orb = P(m, { Name = "CrestOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1),
				CFrame = plat.CFrame * orbOffset, Color = Color3.fromRGB(255, 220, 40),
				Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
			table.insert(items, { update = update, plat = plat, orb = orb, lag = (i - 1) * p.PhaseOffset,
				transparency = orb.Transparency })
		end
		running(m, function(t, dt)
			for _, it in ipairs(items) do
				local s = math.sin(2 * math.pi * (t - it.lag) / p.Period)
				it.update(amp * s, dt)
				it.orb.CFrame = it.plat.CFrame * orbOffset
				local transparency = 0.8 - 0.8 * math.abs(s) -- bright at a crest
				if math.abs(transparency - it.transparency) > 0.02 then
					it.orb.Transparency = transparency
					it.transparency = transparency
				end
			end
		end, o.Position)
	end)

-- pendulum_drift: two 4-wide pendulums swinging SIDEWAYS, periods 2.0 s and 2.5 s (they line up
-- about every 10 s). Both turn green when their phase difference is under 0.2 s: cross then.
def("pendulum_drift", "TIMING", 5,
	{ Width = 6, Gap = 3, PeriodA = 2, PeriodB = 2.5, ArmLength = 10, PlatformWidth = 4, Amplitude = 30 },
	function(p) return { Length = 29, Rise = 0, MinRise = 0, ExitWidth = 12 } end,
	function(m, o, p)
		slab(m, o, 0, 6, 0, 12, { Color = p.Color })
		exitPad(m, o, 29, 0, 12, p)
		local L, pw = p.ArmLength, p.PlatformWidth
		local amp = math.rad(p.Amplitude)
		local GREY, GREEN = Color3.fromRGB(130, 130, 140), Color3.fromRGB(60, 255, 90)
		local upA, platA = pendulum(m, at(o, 11, L + 0.5, 0), L, o.RightVector, Vector3.new(pw, 1, 4), GREY)
		local upB, platB = pendulum(m, at(o, 18, L + 0.5, 0), L, o.RightVector, Vector3.new(pw, 1, 4), GREY)
		local aligned = false
		running(m, function(t, dt)
			upA(amp * math.sin(2 * math.pi * t / p.PeriodA), dt)
			upB(amp * math.sin(2 * math.pi * t / p.PeriodB), dt)
			-- phase difference in seconds (phase fraction gap x the mean period)
			local d = math.abs((t / p.PeriodA) % 1 - (t / p.PeriodB) % 1)
			d = math.min(d, 1 - d) * (p.PeriodA + p.PeriodB) / 2
			if (d < 0.2) ~= aligned then
				aligned = d < 0.2
				local color = aligned and GREEN or GREY
				local material = aligned and Enum.Material.Neon or Enum.Material.Metal
				platA.Color, platB.Color = color, color
				platA.Material, platB.Material = material, material
			end
		end, o.Position)
	end)

-- drift has no safe teaching mode (spec: TeachSafe false)
Lib.pendulum_drift.TeachSafe = false

---------------------------------------------------------------------------
-- NEW AXES: CHASE, ENVIRONMENT, PHYSICS, MEMORY, VISION
-- Region effects that act on a player's own character (wind, low gravity, sticky, bounce,
-- darkness) run in the ZoneEffects LocalScript: the client owns its character's physics, so a
-- server-side force would lag or fight it. The server builds the regions, tags them and sets
-- attributes; everything about WHERE and HOW STRONG is fixed server-side.
---------------------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")

local function region(m, cf, size, tag, attrs)
	local r = P(m, { Name = tag .. "Region", Size = size, CFrame = cf, Transparency = 1,
		CanCollide = false, CanTouch = false, CanQuery = false })
	for k, v in pairs(attrs or {}) do r:SetAttribute(k, v) end
	CollectionService:AddTag(r, tag)
	return r
end

local function playersIn(cf, size)
	local out = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			local rel = cf:PointToObjectSpace(root.Position)
			if math.abs(rel.X) <= size.X / 2 and math.abs(rel.Y) <= size.Y / 2 and math.abs(rel.Z) <= size.Z / 2 then
				table.insert(out, plr)
			end
		end
	end
	return out
end

-- Calls fn() whenever a player dies inside the box (used to reset per-level props).
local function onDeathIn(m, cf, size, fn)
	local function hook(plr)
		plr.CharacterAdded:Connect(function(c)
			local hum = c:WaitForChild("Humanoid", 10)
			if not hum then return end
			hum.Died:Connect(function()
				local root = c:FindFirstChild("HumanoidRootPart")
				if root and m.Parent then
					local rel = cf:PointToObjectSpace(root.Position)
					if math.abs(rel.X) <= size.X / 2 and math.abs(rel.Z) <= size.Z / 2 then fn() end
				end
			end)
		end)
	end
	for _, plr in ipairs(Players:GetPlayers()) do hook(plr) end
	Players.PlayerAdded:Connect(hook)
end

-- rising_lava (CHASE): a 5-step climb over a lava floor. While a player is in the section the
-- lava rises 1 stud/s (0.6 in teach mode). It flashes for 0.5 s before it starts rising, pauses
-- 0.5 s when anyone reaches a step pad (each step acts as a mini-checkpoint), and resets to its
-- base height when the section is empty or someone in it dies (they respawn at their checkpoint).
def("rising_lava", "CHASE", 4, { Width = 8, Gap = 4, Rate = 1 },
	function(p) return { Length = 42, Rise = 15, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		for i = 1, 5 do -- steps: 4 forward, 3 up each (inside jump limits)
			local step = slab(m, o, 6 + (i - 1) * 6 + 2, 6 + i * 6, 3 * i, w, { Name = "LavaStep", Color = p.Color })
			step.Touched:Connect(function(hit)
				if charOf(hit) then step:SetAttribute("PausedUntil", os.clock() + 0.5) end
			end)
		end
		exitPad(m, o, 42, 15, w, p)
		local BASE = -4
		local lava = P(m, { Name = "Lava", Size = Vector3.new(w + 6, 1, 38), CFrame = at(o, 21, BASE, 0),
			Color = DANGER, Material = Enum.Material.Neon, CanCollide = false })
		lethal(lava, p)
		local boxCF, boxSize = at(o, 21, 10, 0), Vector3.new(w + 10, 40, 44)
		local h, active = BASE, false
		local function reset()
			h, active = BASE, false
			lava.CFrame = at(o, 21, BASE, 0)
		end
		onDeathIn(m, boxCF, boxSize, reset)
		local rate = (p.Rate or 1) * (p.Safe and 0.6 or 1)
		loop(m, function()
			local dt = RunService.Heartbeat:Wait()
			local inside = #playersIn(boxCF, boxSize) > 0
			if not inside then
				if active or h ~= BASE then reset() end
				return
			end
			if not active then
				warn05(lava, false) -- 0.5 s warning before it starts to rise
				active = true
				return
			end
			for _, d in ipairs(m:GetChildren()) do
				if d.Name == "LavaStep" and (d:GetAttribute("PausedUntil") or 0) > os.clock() then return end
			end
			h = math.min(h + rate * dt, 14)
			lava.CFrame = at(o, 21, h, 0)
			-- standing in it doesn't re-fire Touched: check by position too
			for _, plr in ipairs(Players:GetPlayers()) do
				local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local rel = lava.CFrame:PointToObjectSpace(root.Position)
					if math.abs(rel.X) < lava.Size.X / 2 and math.abs(rel.Z) < lava.Size.Z / 2 and rel.Y < 3 then
						hurt(plr.Character, p)
					end
				end
			end
		end)
	end)

-- wind_zone (ENVIRONMENT): a long walkway inside a wind region pushing sideways (direction fixed
-- per level by params.WindSide = 1 or -1). Floating particles drift with the wind.
def("wind_zone", "ENVIRONMENT", 2, { Width = 8, Gap = 4, Strength = 30, WindSide = 1 },
	function(p) return { Length = 30, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = math.max(width(p, 6), 6)
		slab(m, o, 0, 30, 0, w, { Color = p.Color })
		exitPad(m, o, 30, 0, w, p)
		local dir = o.RightVector * (p.WindSide or 1)
		local strength = (p.Strength or 30) * (p.Safe and 0.6 or 1)
		local r = region(m, at(o, 15, 5, 0), Vector3.new(w + 8, 10, 18), "WindZone",
			{ WindDir = dir, Strength = strength })
		local att = Instance.new("Attachment", r)
		local fx = Instance.new("ParticleEmitter")
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Rate, fx.Lifetime = 25, NumberRange.new(1.5, 2.5)
		fx.Speed = NumberRange.new(0)
		fx.Acceleration = dir * 18
		fx.Size = NumberSequence.new(0.3)
		fx.Transparency = NumberSequence.new(0.4)
		fx.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
		fx.Shape = Enum.ParticleEmitterShape.Box
		fx.Parent = r
	end)

-- low_gravity (ENVIRONMENT): a 12-stud ledge you can only reach inside the blue region, where the
-- client halves gravity and multiplies jump power by 1.6 (restored on exit) and tints the screen.
def("low_gravity", "ENVIRONMENT", 2, { Width = 8, Gap = 4 },
	function(p) return { Length = 26, Rise = 12, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 14, 0, w, { Color = p.Color })
		P(m, { Name = "Ledge", Size = Vector3.new(w, 12, 6), CFrame = at(o, 17, 6, 0), Color = p.Color })
		exitPad(m, o, 26, 12, w, p)
		local r = region(m, at(o, 12, 9, 0), Vector3.new(w + 4, 22, 18), "LowGravity", {})
		r.Transparency, r.Color, r.Material = 0.85, Color3.fromRGB(90, 160, 255), Enum.Material.ForceField
	end)

-- pushable_block (PHYSICS): a 10-stud wall you can't jump; push the 5-stud block against it and
-- climb. The block is the only unanchored part in the library. It resets when someone dies in
-- the section or it falls off.
def("pushable_block", "PHYSICS", 2, { Width = 10, Gap = 4 },
	function(p) return { Length = 30, Rise = 10, MinRise = 0, ExitWidth = width(p, 8) } end,
	function(m, o, p)
		local w = width(p, 10)
		slab(m, o, 0, 20, 0, w, { Color = p.Color })
		P(m, { Name = "Wall", Size = Vector3.new(w, 10, 4), CFrame = at(o, 22, 5, 0), Color = p.Color })
		exitPad(m, o, 30, 10, w, p)
		local home = at(o, 8, 2.5, 0)
		local block = P(m, { Name = "PushBlock", Size = Vector3.new(5, 5, 5), CFrame = home,
			Color = Color3.fromRGB(230, 180, 60), Material = Enum.Material.WoodPlanks, Anchored = false,
			CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.3, 0) })
		local function reset()
			block.AssemblyLinearVelocity, block.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			block.CFrame = home
		end
		onDeathIn(m, at(o, 15, 5, 0), Vector3.new(w + 10, 30, 34), reset)
		loop(m, function()
			task.wait(1)
			if (block.Position - home.Position).Magnitude > 40 then reset() end
		end)
	end)

-- bouncy_surface (PHYSICS): drop from a high ledge onto a bounce pad; the client converts your
-- fall speed into an upward launch (faster fall = higher bounce), carrying you to a high exit.
def("bouncy_surface", "PHYSICS", 2, { Width = 8, Gap = 4 },
	function(p) return { Length = 30, Rise = 6, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		slab(m, o, 6, 8, 4, w, { Name = "LedgeStep", Color = p.Color })
		slab(m, o, 8, 12, 8, w, { Name = "DropLedge", Color = p.Color })
		local pad = slab(m, o, 13, 21, -6, w + 2, { Name = "Bouncy", Color = Color3.fromRGB(255, 90, 200),
			Material = Enum.Material.SmoothPlastic })
		pad.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 1, 1, 1)
		CollectionService:AddTag(pad, "Bouncy")
		exitPad(m, o, 30, 6, w, p)
		slab(m, o, 21, 24, 6, w, { Name = "Lip", Color = p.Color })
	end)

-- sticky_floor (PHYSICS): a patch with friction 1.0 where your jump power is halved (client), so
-- you walk off the far side instead of jumping. The patch ends flush with the next platform.
def("sticky_floor", "PHYSICS", 1, { Width = 8, Gap = 4 },
	function(p) return { Length = 24, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 4, 0, w, { Color = p.Color })
		local goo = slab(m, o, 4, 18, 0, w, { Name = "Sticky", Color = Color3.fromRGB(150, 220, 60),
			Material = Enum.Material.Sand })
		goo.CustomPhysicalProperties = PhysicalProperties.new(1, 1, 0, 100, 1)
		CollectionService:AddTag(goo, "Sticky")
		-- low beams over the patch: you can't jump them with half jump power, so you walk under
		for i = 0, 1 do
			P(m, { Name = "Beam", Size = Vector3.new(w, 1, 1), CFrame = at(o, 8 + i * 5, 6, 0), Color = Color3.fromRGB(80, 80, 90) })
		end
		exitPad(m, o, 24, 0, w, p)
	end)

-- button_sequence (MEMORY): 3 buttons; the order flashes when someone steps on the start pad
-- (once per approach). Pressing them in that order opens the gate for everyone for 8 s; a wrong
-- press flashes red and resets to the first button. The order is fixed per level (params.Order).
def("button_sequence", "MEMORY", 2, { Width = 12, Gap = 4, Order = { 2, 3, 1 } },
	function(p) return { Length = 26, Rise = 0, MinRise = 0, ExitWidth = width(p, 8) } end,
	function(m, o, p)
		local w = math.max(width(p, 12), 12)
		slab(m, o, 0, 18, 0, w, { Color = p.Color })
		local start = slab(m, o, 0, 4, 0.05, w, { Name = "ShowPad", Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon, Transparency = 0.6 })
		local COLORS = { Color3.fromRGB(60, 140, 255), Color3.fromRGB(255, 220, 40), Color3.fromRGB(200, 80, 255) }
		local buttons = {}
		for i = 1, 3 do
			buttons[i] = P(m, { Name = "SeqButton" .. i, Size = Vector3.new(2.5, 0.6, 2.5),
				CFrame = at(o, 11, 0.3, (i - 2) * 4), Color = COLORS[i], Material = Enum.Material.SmoothPlastic })
		end
		local gate = P(m, { Name = "Gate", Size = Vector3.new(w, 8, 1), CFrame = at(o, 18.5, 4, 0),
			Color = Color3.fromRGB(255, 150, 40), Material = Enum.Material.ForceField })
		slab(m, o, 19, 26, 0, w, { Name = "Exit", Color = p.Color })
		local order = p.Order or { 2, 3, 1 }
		local step, showing, lastShow, openUntil = 1, false, 0, 0
		local function show()
			if showing then return end
			showing = true
			task.wait(0.4)
			for _, idx in ipairs(order) do
				local b = buttons[idx]
				b.Material, b.Size = Enum.Material.Neon, Vector3.new(3, 1.2, 3)
				task.wait(0.6)
				b.Material, b.Size = Enum.Material.SmoothPlastic, Vector3.new(2.5, 0.6, 2.5)
				task.wait(0.25)
			end
			showing = false
		end
		start.Touched:Connect(function(hit)
			if charOf(hit) and os.clock() - lastShow > 8 then
				lastShow = os.clock()
				task.spawn(show)
			end
		end)
		for i, b in ipairs(buttons) do
			local db = 0
			b.Touched:Connect(function(hit)
				if not charOf(hit) or showing or os.clock() < db or os.clock() < openUntil then return end
				db = os.clock() + 0.6
				if order[step] == i then
					b.Material = Enum.Material.Neon
					step += 1
					if step > 3 then
						step = 1
						openUntil = os.clock() + 8
						gate.CanCollide, gate.Transparency = false, 0.85
						task.delay(7.5, function()
							warn05(gate, false)
							gate.CanCollide, gate.Transparency = true, 0
							for _, bb in ipairs(buttons) do bb.Material = Enum.Material.SmoothPlastic end
						end)
					end
				else
					step = 1
					for _, bb in ipairs(buttons) do
						bb.Material, bb.Color = Enum.Material.Neon, DANGER
					end
					task.wait(0.5)
					for k, bb in ipairs(buttons) do
						bb.Material, bb.Color = Enum.Material.SmoothPlastic, COLORS[k]
					end
				end
			end)
		end
	end)

-- darkness_zone (VISION): a winding stepping-stone path in a darkness region. Inside, the client
-- blacks out lighting and adds close fog, so you see ~15 studs. Touch the lamp post at the entry
-- to switch on the light every character carries (the server adds it, off, on spawn).
local lampHooked = false
local function hookLamps()
	if lampHooked then return end
	lampHooked = true
	local function give(c)
		local root = c:WaitForChild("HumanoidRootPart", 10)
		if root and not root:FindFirstChild("CarryLight") then
			local l = Instance.new("PointLight")
			l.Name, l.Range, l.Brightness, l.Enabled = "CarryLight", 15, 2, false
			l.Color = Color3.fromRGB(255, 230, 180)
			l.Parent = root
		end
	end
	local function hook(plr)
		plr.CharacterAdded:Connect(give)
		if plr.Character then task.spawn(give, plr.Character) end
	end
	for _, plr in ipairs(Players:GetPlayers()) do hook(plr) end
	Players.PlayerAdded:Connect(hook)
end
def("darkness_zone", "VISION", 4, { Width = 8, Gap = 4 },
	function(p) return { Length = 44, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		hookLamps()
		local w = width(p, 6)
		slab(m, o, 0, 8, 0, w, { Color = p.Color })
		local post = P(m, { Name = "LampPost", Size = Vector3.new(1.5, 5, 1.5), CFrame = at(o, 4, 2.5, w / 2 - 1),
			Color = Color3.fromRGB(255, 220, 120), Material = Enum.Material.Neon })
		local pl = Instance.new("PointLight", post)
		pl.Range, pl.Brightness = 12, 1.5
		post.Touched:Connect(function(hit)
			local c = charOf(hit)
			local l = c and c:FindFirstChild("HumanoidRootPart") and c.HumanoidRootPart:FindFirstChild("CarryLight")
			if l then l.Enabled = true end
		end)
		local stones = p.Safe and 4 or 6
		local gap = math.min(p.Gap or 4, 4)
		local span = (36 - 2) / stones
		for i = 1, stones do
			local side = ((i % 2 == 0) and 1 or -1) * (p.Safe and 1 or 2)
			P(m, { Name = "Stone", Size = Vector3.new(4, 1, math.max(3, span - gap)),
				CFrame = at(o, 8 + (i - 0.5) * span, -0.5, side), Color = Color3.fromRGB(140, 150, 170) })
		end
		exitPad(m, o, 44, 0, w, p)
		region(m, at(o, 22, 6, 0), Vector3.new(w + 16, 30, 36), "Darkness", {})
	end)

-- First clamped-free bending mode and its derivative with respect to normalized length s.
local function cantileverMode(s)
	local b, sigma = 1.8751, 0.7341
	local x = b * s
	local tip = math.cosh(b) - math.cos(b) - sigma * (math.sinh(b) - math.sin(b))
	local shape = math.cosh(x) - math.cos(x) - sigma * (math.sinh(x) - math.sin(x))
	local slope = b * (math.sinh(x) + math.sin(x) - sigma * (math.cosh(x) - math.cos(x)))
	return shape / tip, slope / tip
end

local function moveBridgePart(seg, cf, dt)
	local part, old = seg.deck, seg.previousCF
	if dt > 0 then
		local axis, angle = (cf.Rotation * old.Rotation:Inverse()):ToAxisAngle()
		part.AssemblyLinearVelocity = (cf.Position - old.Position) / dt
		part.AssemblyAngularVelocity = angle > 0 and axis * (angle / dt) or Vector3.zero
	else
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end
	seg.previousCF = cf
end

-- galloping_bridge: an entry-clamped deck with quarter-cycle torsion and flexible hangers.
def("galloping_bridge", "ENVIRONMENT", 5,
	{ Width = 8, Gap = 4, SegmentCount = 10, SpanStuds = 36, DeckWidthStuds = 4,
		BendAmplitude = 1.45, TwistDegrees = 10, DeckPeriod = 3.8, HangerAmplitude = 0.3, HangerPeriod = 1.4,
		CableSag = 6.5, CableMidHeight = 2.6, CableSway = 0.35,
		PendulumCount = 4, PendulumSwingDegrees = 40, PendulumPeriod = 3.5, EdgeColor = Color3.fromRGB(255, 140, 0) },
	function(p)
		local span = math.clamp(p.SpanStuds or 36, 30, 40)
		return { Length = span + 12, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local n = math.clamp(math.round(p.SegmentCount), 8, 12)
		local span = math.clamp(p.SpanStuds, 30, 40)
		local dw, w = p.DeckWidthStuds, width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, span + 12, 0, w, p)

		local soft = p.Safe and 0.6 or 1
		local deckRate = 2 * math.pi / math.max(p.DeckPeriod, 3)
		local bend = math.clamp(p.BendAmplitude, 0, 1.5) * soft
		-- Reserve room for twist at the exit and cap the deck edge's vertical speed.
		local edgeRadius = dw / 2
		local twist = math.min(math.rad(math.clamp(p.TwistDegrees, 0, 12)) * soft,
			(2 - bend) / edgeRadius, (5 / deckRate - bend) / edgeRadius)
		local hangerRate = 2 * math.pi / math.max(p.HangerPeriod, 0.8)
		local hangerAmplitude = math.clamp(p.HangerAmplitude, 0, 0.5)
		local segLen = span / n
		-- Main cables: a parabola over the deck edges, lowest at midspan.
		local function cableHeight(s)
			return math.max(p.CableMidHeight, 1.8) + math.clamp(p.CableSag, 0, 9) * (2 * s - 1) ^ 2
		end
		local cableSway = math.clamp(p.CableSway, 0, 0.6)
		local hangerColor = Color3.fromRGB(115, 140, 155)
		local deckOffset = CFrame.new(0, -0.5, 0)
		local parts, cframes = table.create(n * 9 + 6), table.create(n * 9 + 6)
		local function addMovingPart(part)
			table.insert(parts, part)
			return #parts
		end
		local segs = {}
		for i = 1, n do
			local s = (i - 0.5) / n
			local home = at(o, 6 + s * span, 0, 0)
			local shape, slope = cantileverMode(s)
			local deck = P(m, { Name = "BridgeDeck", Size = Vector3.new(dw, 1, segLen + 0.16),
				CFrame = home * deckOffset,
				Color = Color3.fromRGB(110, 90, 70), Material = Enum.Material.WoodPlanks })
			local seg = { deck = deck, index = addMovingPart(deck), home = home, s = s, shape = shape, slope = slope,
				trim = {}, hangers = {} }
			table.insert(segs, seg)
			for _, side in ipairs({ -1, 1 }) do
				local offset = CFrame.new(side * (dw / 2 - 0.15), 0.15, 0)
				local strip = P(m, { Name = "EdgeStrip", Size = Vector3.new(0.3, 0.3, segLen),
					CFrame = home * offset, Color = p.EdgeColor, Material = Enum.Material.Neon,
					CanCollide = false, CanTouch = false })
				table.insert(seg.trim, { index = addMovingPart(strip), offset = offset })
				-- Vertical hanger: deck edge up to the main cable, 3 pieces so it can bow.
				local hangerLen = cableHeight(s)
				local foot = CFrame.new(side * (edgeRadius - 0.1), 0, 0)
				local pieces = {}
				for j = 1, 3 do
					local part = P(m, { Name = "BridgeHanger", Size = Vector3.new(0.22, 0.22, hangerLen / 3 + 0.06),
						CFrame = home * foot * CFrame.new(0, (j - 0.5) * hangerLen / 3, 0), Color = hangerColor,
						CanCollide = false, CanTouch = false, CanQuery = false })
					pieces[j] = addMovingPart(part)
				end
				table.insert(seg.hangers, { side = side, foot = foot, length = hangerLen, pieces = pieces,
					phase = i * 0.6 + side * 0.35 })
			end
		end
		-- Cable pieces between neighbouring hanger tops, one run per side.
		local cableRuns = {}
		for i = 1, n - 1 do
			for k = 1, 2 do
				local part = P(m, { Name = "BridgeCable", Size = Vector3.new(0.35, 0.35, segLen + 0.15),
					CFrame = segs[i].home, Color = Color3.fromRGB(70, 78, 88), Material = Enum.Material.Metal,
					CanCollide = false, CanTouch = false, CanQuery = false })
				table.insert(cableRuns, { a = i, k = k, index = addMovingPart(part) })
			end
		end

		-- The imported cable mesh includes baked hangers. Use the moving Parts for those details.
		local dress = skin(m, "galloping_bridge", { Bridge_Towers = true, Bridge_Towers_Neon = true },
			span / 40, function(c) return c:GetPivot() * CFrame.new(0, topOf(c, "Deck_1"), 0) end)
		if dress then
			for _, e in pairs(dress) do placeSkin(e, at(o, 6 + span / 2, 0, 0)) end
		end

		local warningTime = 0.5
		local halfPeriod = math.max(p.PendulumPeriod, 3.2) / 2
		local pendulumCount = math.clamp(math.round(p.PendulumCount or 3), 1, 5)
		local swingArc = math.rad(math.clamp(p.PendulumSwingDegrees, 30, 45) * (p.Safe and 0.9 or 1))
		local armLen = math.max(7, (edgeRadius + 1.4) / math.sin(swingArc))
		local armOffset = CFrame.new(0, -armLen / 2, 0)
		local bobOffset = CFrame.new(0, -armLen, 0)
		local amber = Color3.fromRGB(255, 180, 45)
		local pendulums = {}
		local overlap = OverlapParams.new()
		overlap.FilterDescendantsInstances = { m }
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		for i = 1, pendulumCount do
			local pivot = at(o, 6 + span * i / (pendulumCount + 1), armLen + 1.65, 0)
			local arm = P(m, { Name = "PendulumArm", Size = Vector3.new(0.22, armLen, 0.22),
				CFrame = pivot, Color = hangerColor, CanCollide = false, CanTouch = false })
			local bob = P(m, { Name = "PendulumBob", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8),
				CFrame = pivot, Color = amber, Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
			table.insert(pendulums, { pivot = pivot, armIndex = addMovingPart(arm), bobIndex = addMovingPart(bob),
				bob = bob, color = amber, delay = (i - 1) * halfPeriod / pendulumCount })
		end

		local function updateBridge(t, dt, inWorkspace)
			local phase = t * deckRate
			local lift = bend * math.sin(phase)
			local roll = twist * math.cos(phase)
			for _, seg in ipairs(segs) do
				local pitch = math.atan(lift * seg.slope / span)
				local frame = seg.home * CFrame.new(0, lift * seg.shape, 0)
					* CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll * seg.s)
				cframes[seg.index] = frame * deckOffset
				for _, trim in ipairs(seg.trim) do
					cframes[trim.index] = frame * trim.offset
				end
				-- Hangers are near-inextensible, so the cable node rides the deck edge (bending lifts both
				-- cables, twist moves them opposite ways). The cable lags sideways, and the hanger bows in
				-- its first string mode, harder while the deck moves fastest.
				local up, out, along = seg.home.UpVector, seg.home.RightVector, seg.home.LookVector
				local deckSpeed = math.abs(math.cos(phase))
				seg.tops = seg.tops or {}
				for _, h in ipairs(seg.hangers) do
					local foot = (frame * h.foot).Position
					local sway = cableSway * math.sin(phase - 0.9 + seg.s * 1.2)
					local top = foot + up * h.length + out * (h.side * sway)
					seg.tops[h.side] = top
					local bow = hangerAmplitude * (0.35 + 0.65 * deckSpeed) * math.sin(t * hangerRate + h.phase)
					local prev = foot
					for j = 1, 3 do
						local u = j / 3
						local node = foot:Lerp(top, u) + along * (bow * math.sin(math.pi * u))
						cframes[h.pieces[j]] = CFrame.lookAt((prev + node) / 2, node)
						prev = node
					end
				end
			end
			for _, run in ipairs(cableRuns) do
				local side = run.k == 1 and -1 or 1
				local a, b = segs[run.a].tops[side], segs[run.a + 1].tops[side]
				cframes[run.index] = CFrame.lookAt((a + b) / 2, b)
			end
			for _, swing in ipairs(pendulums) do
				local elapsed = t - swing.delay
				local sweep = math.floor(math.max(elapsed, 0) / halfPeriod)
				local clock = math.max(elapsed, 0) % halfPeriod
				local progress = math.max(0, (clock - warningTime) / (halfPeriod - warningTime))
				local direction = sweep % 2 == 0 and 1 or -1
				local angle = direction * swingArc * math.cos(math.pi * progress)
				local frame = swing.pivot * CFrame.Angles(0, 0, angle)
				cframes[swing.armIndex] = frame * armOffset
				cframes[swing.bobIndex] = frame * bobOffset

				local active = clock >= warningTime
				swing.active = active
				local flash = elapsed >= 0 and math.floor(clock / 0.1) % 2 == 0
				local color = (active and not p.Safe) and DANGER or ((not active and flash) and FLASH or amber)
				if color ~= swing.color then
					swing.bob.Color = color
					swing.color = color
				end
			end
			if inWorkspace then
				workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
			else
				-- Set the initial pose before the builder parents the model.
				for i, part in ipairs(parts) do
					part.CFrame = cframes[i]
				end
			end
			for _, seg in ipairs(segs) do
				moveBridgePart(seg, cframes[seg.index], dt)
			end
			if not inWorkspace then return end
			for _, swing in ipairs(pendulums) do
				-- CFrame-driven hazards can enter a character without firing Touched.
				if swing.active then
					for _, hit in ipairs(workspace:GetPartsInPart(swing.bob, overlap)) do
						local character = charOf(hit)
						if character then hurt(character, p) end
					end
				end
			end
		end

		local elapsed = 0
		updateBridge(elapsed, 0, false)
		local isNearby = proximityCheck(o.Position)
		local heartbeat
		local function updateConnection()
			if m:IsDescendantOf(workspace) then
				if heartbeat then return end
				local updatedLastFrame = false
				heartbeat = RunService.Heartbeat:Connect(function(dt)
					if not m:IsDescendantOf(workspace) then
						updateConnection()
						return
					end
					elapsed += dt
					if not isNearby(elapsed) then
						updatedLastFrame = false
						return
					end
					updateBridge(elapsed, updatedLastFrame and dt or 0, true)
					updatedLastFrame = true
				end)
			elseif heartbeat then
				heartbeat:Disconnect()
				heartbeat = nil
			end
		end
		m.AncestryChanged:Connect(updateConnection)
		updateConnection()
	end)

-- cantilever_resonator (ENVIRONMENT, tier 5): a 24-stud beam pivoting at its base. A pedestal
-- ProximityPrompt steps the driving frequency through FreqValues. Amplitude follows a driven
-- damped oscillator's response:
--   amplification(f) = 1 / sqrt((1 - (f/fn)^2)^2 + (2*zeta*f/fn)^2)
--   angle(t) [deg]   = A_static * amplification(f) * sin(2*pi*f*t)       (t = server time)
-- The beam pitches tip-up/tip-down around its base (anchored, CFrame set every Heartbeat, velocity
-- matched like pendulum_chain). No HingeConstraint.
-- Launch: the beam is tagged "Resonator". ZoneEffects (client: your own character's physics)
-- launches you once per life, if you stand on the beam while peak amplitude > LaunchThreshold and
-- the beam is swinging up: +LaunchVelocity up and +15 studs/s forward, onto the exit pad (the
-- next obstacle starts right after it). The frequency resets to the first value when a player
-- dies in the section, so a retry starts the same way. The beam keeps swinging at the current
-- frequency for everyone to see.
def("cantilever_resonator", "ENVIRONMENT", 5,
	{ Width = 8, Gap = 4, BeamLength = 24, BeamWidth = 4, NaturalFreq = 2.0, DampingRatio = 0.05, A_static = 2,
		FreqValues = { 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.4, 2.6 }, LaunchThresholdDegrees = 12, LaunchVelocity = 120 },
	function(p) return { Length = 6 + (p.BeamLength or 24) + 12 + 14, Rise = 0, MinRise = 0, ExitWidth = 14 } end,
	function(m, o, p)
		local L, bw = p.BeamLength, p.BeamWidth
		local w = width(p, 8)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		local landStart = 6 + L + 12
		slab(m, o, landStart, landStart + 14, 0, 14, { Name = "Exit", Color = p.Color }) -- wide landing
		local pivot = at(o, 6, -0.25, 0)
		local beam = P(m, { Name = "ResonatorBeam", Size = Vector3.new(bw, 0.5, L), CFrame = pivot * CFrame.new(0, 0, -L / 2),
			Color = Color3.fromRGB(170, 180, 195), Material = Enum.Material.DiamondPlate })
		CollectionService:AddTag(beam, "Resonator")
		beam:SetAttribute("LaunchDir", o.LookVector)
		beam:SetAttribute("LaunchVelocity", p.LaunchVelocity)
		beam:SetAttribute("Threshold", p.LaunchThresholdDegrees)
		local strobe = P(m, { Name = "Strobe", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2),
			CFrame = at(o, 4, 1.5, -(w / 2 - 1)), Material = Enum.Material.Neon, CanCollide = false, Color = FLASH })
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.AlwaysOnTop = UDim2.fromOffset(120, 40), Vector3.new(0, 2.5, 0), false
		gui.Parent = strobe
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.TextColor3, label.TextStrokeTransparency, label.TextScaled = Color3.new(1, 1, 1), 0, true
		label.Font = Enum.Font.GothamBold
		label.Parent = gui
		local pedestal = P(m, { Name = "Pedestal", Size = Vector3.new(1.5, 3.5, 1.5), CFrame = at(o, 3, 1.75, w / 2 - 1),
			Color = Color3.fromRGB(60, 200, 255), Material = Enum.Material.Neon })
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Sweep Frequency", "Resonator"
		prompt.RequiresLineOfSight, prompt.Style = false, Enum.ProximityPromptStyle.Default
		prompt.MaxActivationDistance = 12
		prompt.Parent = pedestal

		local values = p.FreqValues
		local idx = 1
		local function amplitudeDeg(f)
			local r = f / p.NaturalFreq
			return p.A_static / math.sqrt((1 - r * r) ^ 2 + (2 * p.DampingRatio * r) ^ 2)
		end
		local function apply()
			local f = values[idx]
			beam:SetAttribute("Freq", f)
			beam:SetAttribute("AmpDeg", amplitudeDeg(f))
			label.Text = string.format("%.1f Hz", f)
		end
		apply()
		prompt.Triggered:Connect(function()
			idx = idx % #values + 1
			apply()
		end)
		onDeathIn(m, at(o, (landStart + 14) / 2, -10, 0), Vector3.new(40, 80, landStart + 20), function()
			idx = 1
			apply()
		end)
		-- Blender beam (I-beam, truss, tip pad) rides on the hidden collision beam. The wall mount
		-- is left out: it would sit on the start pad.
		local look = skin(m, "cantilever_resonator", { CR_Beam = true, CR_Beam_Neon = true }, L / 30,
			function(c) return c:GetPivot() * CFrame.new(0, topOf(c, "CR_Beam"), 0) end)
		if look then beam.Transparency = 1 end
		local CYAN = Color3.fromRGB(0, 230, 255)
		running(m, function(t, dt)
			local f = values[idx]
			local deg = amplitudeDeg(f) * math.sin(2 * math.pi * f * t)
			local a = math.rad(deg)
			if look then
				local top = pivot * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0.2, 0) -- mesh top 0.05 under the beam's
				for _, e in pairs(look) do placeSkin(e, top) end
			end
			local cf = pivot * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -L / 2)
			local old = beam.Position
			beam.CFrame = cf
			-- carry riders: linear velocity of the beam centre + angular velocity about the pivot axis
			beam.AssemblyLinearVelocity = (cf.Position - old) / math.max(dt, 1 / 240)
			local omega = math.rad(amplitudeDeg(f)) * 2 * math.pi * f * math.cos(2 * math.pi * f * t)
			beam.AssemblyAngularVelocity = pivot.RightVector * omega
			-- strobe: white <-> cyan at 2x the applied frequency
			local s = 0.5 + 0.5 * math.sin(2 * math.pi * f * 2 * t)
			strobe.Color = FLASH:Lerp(CYAN, s)
		end)
	end)

-- thermal_bar (PHYSICS, tier 4): a bar fixed at one end whose length follows temperature:
--   L(T) = L0 * (1 + Alpha * (T - T_ambient))
--   dT/dt = HeatRate during a Heat burst, CoolRate during a Cool burst (each press = BurstSeconds,
--           pressing again refreshes it), otherwise -sign(T - T_ambient) * DecayRate.
--   T is clamped to [T_cold, T_hot]. Temperature lives on the server, so everyone sees one bar.
-- Mode "extend": at ambient the bar ends 8 studs short of the far platform (unjumpable); heat it
--   until it reaches across. Mode "contract": the bar hangs overhead from the far side and pokes
--   3 studs out over the jump gap, so your jump hits it; cool it until it pulls back.
-- Alpha default is 0.002 (not 0.00075): an unjumpable >7-stud gap needs more than the 3 studs of
-- travel 0.00075 gives. Anchored, Size/CFrame updated on Heartbeat. Grows <= ~1.6 studs/s, so
-- no rider carrying. Never lethal. A player dying in the section, or nobody touching the bar for
-- 10 s (with no burst running), returns it to ambient over 1 s.
def("thermal_bar", "PHYSICS", 4,
	{ Width = 8, Gap = 4, L0 = 20, Alpha = 0.002, T_ambient = 20, T_hot = 220, T_cold = -180,
		HeatRate = 40, CoolRate = -40, DecayRate = 10, BurstSeconds = 5, Mode = "extend", BarWidth = 4, BarThickness = 0.5 },
	function(p)
		return { Length = (p.Mode == "contract") and 30 or 40, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local w = width(p, 6)
		local contract = p.Mode == "contract"
		local barCF, dirSign -- pivot (fixed end, centre of the end face) and growth direction
		if contract then
			slab(m, o, 0, 6, 0, w, { Color = p.Color })
			slab(m, o, 12, 30, 0, w, { Color = p.Color })
			P(m, { Name = "BarPost", Size = Vector3.new(1.5, 6.5, 1.5), CFrame = at(o, 29.25, 3.25, 0), Color = Color3.fromRGB(70, 70, 80) })
			barCF = at(o, 29, 5.5 + p.BarThickness / 2, 0) -- bottom of the bar 5.5 studs up
			dirSign = 1 -- grows back toward the start (towards smaller `along`)
		else
			slab(m, o, 0, 6, 0, w, { Color = p.Color })
			exitPad(m, o, 40, 0, w, p) -- far platform 34..40: 8 studs past the ambient bar end
			barCF = at(o, 6, -p.BarThickness / 2, 0)
			dirSign = -1 -- grows forward
		end
		local bar = P(m, { Name = "ThermalBar", Size = Vector3.new(p.BarWidth, p.BarThickness, p.L0), CFrame = barCF,
			Color = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Metal })
		-- Blender support pedestals under the bar (extend mode only; static). The heater housing and
		-- clamp are left out: they'd stand in the walking path.
		if not contract then
			local stand = skin(m, "thermal_bar", { Supports = true }, 1, function(c) return c:GetPivot() end)
			if stand then
				for _, e in pairs(stand) do placeSkin(e, barCF) end
			end
		end
		local function pedestal(side, text, color)
			local ped = P(m, { Name = text .. "Pedestal", Size = Vector3.new(1.5, 3.5, 1.5), CFrame = at(o, 3, 1.75, side),
				Color = color, Material = Enum.Material.Neon })
			local pr = Instance.new("ProximityPrompt")
			pr.ActionText, pr.ObjectText = text, "Thermal bar"
			pr.RequiresLineOfSight, pr.MaxActivationDistance = false, 12
			pr.Parent = ped
			return ped, pr
		end
		local heatPed, heatPrompt = pedestal(w / 2 - 0.75, "Heat", Color3.fromRGB(255, 110, 30))
		local _, coolPrompt = pedestal(-(w / 2 - 0.75), "Cool", Color3.fromRGB(60, 140, 255))
		local gui = Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset = UDim2.fromOffset(110, 36), Vector3.new(0, 3, 0)
		gui.Parent = heatPed
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.TextColor3, label.TextStrokeTransparency, label.TextScaled = Color3.new(1, 1, 1), 0, true
		label.Font = Enum.Font.GothamBold
		label.Parent = gui

		local T = p.T_ambient
		local heatUntil, coolUntil, resetUntil, lastTouch = 0, 0, 0, os.clock()
		heatPrompt.Triggered:Connect(function() heatUntil, coolUntil = os.clock() + p.BurstSeconds, 0 end)
		coolPrompt.Triggered:Connect(function() coolUntil, heatUntil = os.clock() + p.BurstSeconds, 0 end)
		bar.Touched:Connect(function(hit) if charOf(hit) then lastTouch = os.clock() end end)
		local function startReset()
			heatUntil, coolUntil, resetUntil = 0, 0, os.clock() + 1
		end
		onDeathIn(m, at(o, 20, -10, 0), Vector3.new(w + 20, 80, 50), startReset)

		local COLD, AMB, HOT = Color3.fromRGB(60, 140, 255), Color3.fromRGB(150, 150, 160), Color3.fromRGB(255, 110, 30)
		running(m, function(_, dt)
			local now = os.clock()
			if now < resetUntil then
				T += (p.T_ambient - T) * math.min(1, dt / math.max(resetUntil - now, dt))
			elseif now < heatUntil then
				T += p.HeatRate * dt
			elseif now < coolUntil then
				T += p.CoolRate * dt
			else
				if now - lastTouch > 10 and math.abs(T - p.T_ambient) > 1 then startReset() end
				local d = p.T_ambient - T
				T += math.sign(d) * math.min(math.abs(d), p.DecayRate * dt)
			end
			T = math.clamp(T, p.T_cold, p.T_hot)
			local L = p.L0 * (1 + p.Alpha * (T - p.T_ambient))
			bar.Size = Vector3.new(p.BarWidth, p.BarThickness, L)
			bar.CFrame = barCF * CFrame.new(0, 0, dirSign * L / 2)
			if T >= p.T_ambient then
				local k = (T - p.T_ambient) / (p.T_hot - p.T_ambient)
				bar.Color = AMB:Lerp(HOT, k)
				bar.Material = (k > 0.75) and Enum.Material.Neon or Enum.Material.Metal
			else
				local k = (p.T_ambient - T) / (p.T_ambient - p.T_cold)
				bar.Color = AMB:Lerp(COLD, k)
				bar.Material = (k > 0.75) and Enum.Material.Neon or Enum.Material.Metal
			end
			label.Text = string.format("%d °C", math.floor(T + 0.5))
		end)
	end)

-- bloxorz_shrine (decor, not an obstacle): a homage to the 2007 puzzle game. Built beside a
-- level's start pad (Levels.lua `Decor`), off the path. Only the pedestal collides.
def("bloxorz_shrine", "DECOR", 1, {},
	function() return { Length = 0, Rise = 0, MinRise = 0, ExitWidth = 0 } end,
	function(m, o, p)
		local RUST = Color3.fromRGB(150, 80, 45)
		P(m, { Name = "ShrinePedestal", Size = Vector3.new(6, 1, 6), CFrame = o * CFrame.new(0, -0.5, 0),
			Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.Slate })
		P(m, { Name = "BloxBlock", Size = Vector3.new(1, 2, 1), CFrame = o * CFrame.new(-1.2, 1, 0),
			Color = RUST, Material = Enum.Material.CorrodedMetal, CanCollide = false, CanTouch = false })
		P(m, { Name = "GoalHole", Size = Vector3.new(1, 0.05, 1), CFrame = o * CFrame.new(1.5, 0.03, 0),
			Color = Color3.new(0, 0, 0), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanTouch = false })
		for _, e in ipairs({ { 0, 0.6, 1.2, 0.1 }, { 0, -0.6, 1.2, 0.1 }, { 0.6, 0, 0.1, 1.2 }, { -0.6, 0, 0.1, 1.2 } }) do
			P(m, { Name = "HoleRim", Size = Vector3.new(e[3], 0.1, e[4]), CFrame = o * CFrame.new(1.5 + e[1], 0.05, e[2]),
				Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
		end
		local function text(cf, size, str, h)
			local anchor = P(m, { Name = "ShrineText", Size = Vector3.new(0.2, 0.2, 0.2), CFrame = cf, Transparency = 1,
				CanCollide = false, CanTouch = false, CanQuery = false })
			local g = Instance.new("BillboardGui")
			g.Size, g.MaxDistance = size, 80
			g.Parent = anchor
			local l = Instance.new("TextLabel")
			l.Size, l.BackgroundTransparency, l.TextScaled = UDim2.fromScale(1, 1), 1, true
			l.TextColor3, l.TextStrokeTransparency, l.Font = h and Color3.fromRGB(255, 210, 90) or Color3.new(1, 1, 1), 0, Enum.Font.GothamBold
			l.Text = str
			l.Parent = g
		end
		text(o * CFrame.new(0, 5, 0), UDim2.fromOffset(260, 40), "BLOXORZ · COOLMATH · 2007", true)
		text(o * CFrame.new(0, 3, 0), UDim2.fromOffset(260, 28), "Roll the block. Stand it upright. Drop it in.", false)
	end)

---------------------------------------------------------------------------
-- FLOOR 2 — STORM HARBOR (see FLOOR2-DESIGN.md). Same rules: anything that carries a player is
-- anchored, moved by CFrame every frame from server time, with its velocity matched. Red = danger,
-- every timed hazard warns 0.5 s first. Client-side parts (rope grab, gravity flip, double jump)
-- run in Floor2Client; the server only tags parts and sets attributes.
---------------------------------------------------------------------------
local SEA = Color3.fromRGB(40, 90, 120)
local WOOD = Color3.fromRGB(120, 90, 60)
local HELPER = Color3.fromRGB(0, 200, 180)

-- decorative sea surface under a gap (never collides, never touched)
local function sea(m, o, a, b, w, up)
	return P(m, { Name = "Sea", Size = Vector3.new(w + 10, 0.4, b - a), CFrame = at(o, (a + b) / 2, up or -7, 0),
		Color = SEA, Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false, CanTouch = false, CanQuery = false })
end

-- teach mode catch floor under a gap, with a truss back up to the start ledge at along a
local function catchNet(m, o, a, b, w)
	P(m, { Name = "Net", Size = Vector3.new(w + 6, 1, b - a + 2), CFrame = at(o, (a + b) / 2, -6.5, 0),
		Color = Color3.fromRGB(0, 200, 180), Material = Enum.Material.ForceField })
	local truss = Instance.new("TrussPart")
	truss.Anchored = true
	truss.Size = Vector3.new(2, 6, 2)
	truss.CFrame = at(o, a + 1, -3, 0)
	truss.Color = Color3.fromRGB(200, 200, 210)
	truss.Parent = m
end

local function moveTo(part, cf, dt)
	local old = part.Position
	part.CFrame = cf
	part.AssemblyLinearVelocity = (cf.Position - old) / math.max(dt, 1 / 240)
end

-- a small anchored helper robot (plain parts, no likeness of anyone)
local function helperBot(m, cf, name)
	local bot = Instance.new("Model")
	bot.Name = name or "Helper"
	local body = P(bot, { Name = "Body", Size = Vector3.new(2, 2.6, 1.4), CFrame = cf * CFrame.new(0, 1.3, 0),
		Color = HELPER, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	P(bot, { Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = cf * CFrame.new(0, 3.4, 0),
		Color = Color3.fromRGB(230, 240, 240), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	P(bot, { Name = "Eye", Size = Vector3.new(1, 0.3, 0.2), CFrame = cf * CFrame.new(0, 3.5, -0.75),
		Color = HELPER, Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
	bot.PrimaryPart = body
	bot.Parent = m
	return bot, body
end

local function tweenModel(bot, toCF, seconds)
	local v = Instance.new("CFrameValue")
	v.Value = bot:GetPivot()
	v.Changed:Connect(function(cf) bot:PivotTo(cf) end)
	local tw = TweenService:Create(v, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Value = toCF })
	tw:Play()
	tw.Completed:Wait()
	v:Destroy()
end

local function billboard(parent, text, color)
	local g = Instance.new("BillboardGui")
	g.Size, g.StudsOffset, g.MaxDistance = UDim2.fromOffset(160, 36), Vector3.new(0, 3, 0), 90
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.TextScaled = UDim2.fromScale(1, 1), 1, true
	l.Font, l.TextStrokeTransparency, l.TextColor3 = Enum.Font.GothamBold, 0, color or Color3.new(1, 1, 1)
	l.Text = text
	l.Parent = g
	g.Parent = parent
	return l
end

-- buoy_hop (MOVEMENT 2): hop across 4 buoys bobbing on the swell, each a different phase
def("buoy_hop", "MOVEMENT", 2, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p)
		local g = gapOf(p, 4)
		return { Length = 6 + 4 * (4 + g) + g + 6, Rise = 0, MinRise = -2, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g, w = gapOf(p, 4), width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		local L = 6 + 4 * (4 + g) + g + 6
		exitPad(m, o, L, 0, w, p)
		sea(m, o, 6, L - 6, w)
		local amp, period = p.Safe and 1 or 1.5, 1.8 + (p.Timing or 1.2)
		local buoys = {}
		for i = 1, 4 do
			local along = 6 + g + 2 + (i - 1) * (4 + g)
			local b = P(m, { Name = "Buoy", Size = Vector3.new(math.min(w, 6), 1, 4), CFrame = at(o, along, -0.5, 0),
				Color = Color3.fromRGB(255, 150, 40), Material = Enum.Material.SmoothPlastic })
			table.insert(buoys, { part = b, along = along, phase = i * 0.6 })
		end
		running(m, function(t, dt)
			for _, b in ipairs(buoys) do
				moveTo(b.part, at(o, b.along, -0.5 + amp * math.sin(2 * math.pi * t / period + b.phase), 0), dt)
			end
		end)
	end)

-- water_pool (MOVEMENT 2): Terrain water you swim across (Roblox's own swimming), climb out on a truss
def("water_pool", "MOVEMENT", 2, { Width = 8, Gap = 4 },
	function(p) return { Length = 36, Rise = 0, MinRise = -9, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 36, 0, w, p)
		P(m, { Name = "PoolFloor", Size = Vector3.new(w + 6, 1, 24), CFrame = at(o, 18, -9.5, 0), Color = Color3.fromRGB(70, 80, 85), Material = Enum.Material.Slate })
		for _, s in ipairs({ -1, 1 }) do
			P(m, { Name = "PoolWall", Size = Vector3.new(1, 10, 24), CFrame = at(o, 18, -4.5, s * ((w + 6) / 2 + 0.5)), Color = Color3.fromRGB(70, 80, 85), Material = Enum.Material.Slate })
		end
		local truss = Instance.new("TrussPart")
		truss.Anchored, truss.Size, truss.CFrame = true, Vector3.new(2, 10, 2), at(o, 29, -5, 0)
		truss.Color = Color3.fromRGB(200, 200, 210)
		truss.Parent = m
		task.defer(function()
			workspace.Terrain:FillBlock(at(o, 18, -5, 0), Vector3.new(w + 6, 8, 24), Enum.Material.Water)
		end)
	end)

-- elevator_lift (VERTICALITY 2): a platform rising and falling 12 studs on a sine; ride it up
def("elevator_lift", "VERTICALITY", 2, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p)
		local g = gapOf(p, 4)
		return { Length = 18 + 2 * g, Rise = 12, MinRise = 0, ExitWidth = width(p, 6) }
	end,
	function(m, o, p)
		local g, w = gapOf(p, 4), width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		slab(m, o, 12 + 2 * g, 18 + 2 * g, 12, w, { Name = "Exit", Color = p.Color })
		local mid = 6 + g + 3
		local lift = P(m, { Name = "Lift", Size = Vector3.new(w, 1, 6), CFrame = at(o, mid, -0.5, 0),
			Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.DiamondPlate })
		for _, s in ipairs({ -1, 1 }) do
			P(m, { Name = "LiftRail", Size = Vector3.new(0.5, 16, 0.5), CFrame = at(o, mid, 7, s * (w / 2 + 0.6)),
				Color = Color3.fromRGB(90, 90, 100), CanCollide = false, CanTouch = false })
		end
		local period = 4 + 2 * (p.Timing or 1.2)
		running(m, function(t, dt)
			local y = 12 * (1 - math.cos(2 * math.pi * t / period)) / 2
			moveTo(lift, at(o, mid, y - 0.5, 0), dt)
		end)
	end)

-- rope_swing (PLATFORM 3): a rope swings across a 16-stud gap. Jump to grab the handle (client),
-- press Jump to let go with the rope's speed. Position is a pure function of server time, so the
-- client computes exactly the same handle position as the server draws.
def("rope_swing", "PLATFORM", 3, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p) return { Length = 34, Rise = 0, MinRise = p.Safe and -6 or 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 8, 0, w, { Color = p.Color })
		slab(m, o, 24, 34, 0, w, { Name = "Exit", Color = p.Color })
		sea(m, o, 8, 24, w)
		if p.Safe then catchNet(m, o, 8, 24, w) end
		local pivot = at(o, 16, 17, 0)
		local L, amp, period = 14, math.rad(48), 2.6 + (p.Timing or 1.2)
		P(m, { Name = "Mast", Size = Vector3.new(1, 1, 20), CFrame = pivot * CFrame.new(0, 0.5, 0), Color = WOOD, Material = Enum.Material.Wood })
		local rope = P(m, { Name = "Rope", Size = Vector3.new(0.3, L, 0.3), CFrame = pivot, Color = Color3.fromRGB(200, 180, 130),
			Material = Enum.Material.Fabric, CanCollide = false, CanTouch = false, CanQuery = false })
		local handle = P(m, { Name = "RopeHandle", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = pivot,
			Color = Color3.fromRGB(255, 220, 40), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false })
		handle:SetAttribute("Pivot", pivot.Position)
		handle:SetAttribute("Axis", o.LookVector)
		handle:SetAttribute("Len", L)
		handle:SetAttribute("Amp", amp)
		handle:SetAttribute("Period", period)
		CollectionService:AddTag(handle, "RopeHandle")
		running(m, function(t)
			local a = amp * math.sin(2 * math.pi * t / period)
			local pos = pivot.Position + o.LookVector * (L * math.sin(a)) - Vector3.new(0, L * math.cos(a), 0)
			handle.CFrame = CFrame.new(pos)
			rope.CFrame = CFrame.lookAt((pivot.Position + pos) / 2, pos) * CFrame.Angles(math.rad(90), 0, 0)
			-- the handle glows brightest near the ends of the swing: the release window
			handle.Transparency = 0.5 - 0.5 * math.abs(math.sin(2 * math.pi * t / period))
		end)
	end)

-- drawbridge_cycle (TIMING 4): two bridge halves over a 16-stud gap lift on a fixed cycle.
-- Lamps: green = down, white flashing 0.5 s = about to lift, red = up/moving.
def("drawbridge_cycle", "TIMING", 4, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p) return { Length = 28, Rise = 0, MinRise = p.Safe and -6 or 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 28, 0, w, p)
		sea(m, o, 6, 22, w)
		if p.Safe then catchNet(m, o, 6, 22, w) end
		local hingeA, hingeB = at(o, 6, -0.5, 0), at(o, 22, -0.5, 0)
		local halfA = P(m, { Name = "BridgeA", Size = Vector3.new(w, 1, 8), CFrame = hingeA * CFrame.new(0, 0, -4), Color = WOOD, Material = Enum.Material.WoodPlanks })
		local halfB = P(m, { Name = "BridgeB", Size = Vector3.new(w, 1, 8), CFrame = hingeB * CFrame.new(0, 0, 4), Color = WOOD, Material = Enum.Material.WoodPlanks })
		local lamps = {}
		for _, a in ipairs({ 5, 23 }) do
			P(m, { Name = "LampPost", Size = Vector3.new(0.6, 6, 0.6), CFrame = at(o, a, 3, -(w / 2 + 0.6)), Color = Color3.fromRGB(60, 60, 70), CanCollide = false })
			table.insert(lamps, P(m, { Name = "Lamp", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = at(o, a, 6.5, -(w / 2 + 0.6)),
				Color = Color3.fromRGB(60, 255, 90), Material = Enum.Material.Neon, CanCollide = false, CanTouch = false }))
		end
		local flat, up = 2 + 2 * (p.Timing or 1.2), 1.4
		local cycle = flat + 0.5 + 1 + up + 1
		local maxA = math.rad(p.Safe and 40 or 70)
		local GREEN, RED = Color3.fromRGB(60, 255, 90), DANGER
		running(m, function(t)
			local s = t % cycle
			local a, c = 0, GREEN
			if s < flat then
				a, c = 0, GREEN
			elseif s < flat + 0.5 then
				a, c = 0, (math.floor((s - flat) / 0.1) % 2 == 0) and FLASH or GREEN
			elseif s < flat + 1.5 then
				a, c = maxA * (s - flat - 0.5), RED
			elseif s < flat + 1.5 + up then
				a, c = maxA, RED
			else
				a, c = maxA * (1 - (s - flat - 1.5 - up)), RED
			end
			halfA.CFrame = hingeA * CFrame.Angles(a, 0, 0) * CFrame.new(0, 0, -4)
			halfB.CFrame = hingeB * CFrame.Angles(-a, 0, 0) * CFrame.new(0, 0, 4)
			for _, l in ipairs(lamps) do l.Color = c end
		end)
	end)

-- gravity_flip_zone (MOVEMENT 4): a purple box over a 22-stud pit. Inside it your gravity points UP
-- (client), so you fall to the ceiling and cross along it; leave the box and you drop onto the exit.
def("gravity_flip_zone", "MOVEMENT", 4, { Width = 8, Gap = 4 },
	function(p) return { Length = 38, Rise = 0, MinRise = p.Safe and -6 or 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		slab(m, o, 28, 38, 0, w, { Name = "Exit", Color = p.Color })
		sea(m, o, 6, 28, w)
		if p.Safe then catchNet(m, o, 6, 28, w) end
		P(m, { Name = "FlipCeiling", Size = Vector3.new(w + 4, 1, 26), CFrame = at(o, 17, 14.5, 0), Color = Color3.fromRGB(90, 60, 140), Material = Enum.Material.Slate })
		for _, s in ipairs({ -1, 1 }) do
			P(m, { Name = "FlipWall", Size = Vector3.new(0.6, 15, 22), CFrame = at(o, 17, 7, s * (w / 2 + 2.3)),
				Color = Color3.fromRGB(170, 90, 255), Material = Enum.Material.Glass, Transparency = 0.7 })
		end
		P(m, { Name = "FlipGlow", Size = Vector3.new(w + 4, 14, 21), CFrame = at(o, 17, 7, 0), Color = Color3.fromRGB(170, 90, 255),
			Material = Enum.Material.ForceField, Transparency = 0.6, CanCollide = false, CanTouch = false, CanQuery = false })
		P(m, { Name = "ReleaseStrip", Size = Vector3.new(w + 4, 0.3, 1), CFrame = at(o, 27, 13.9, 0), Color = Color3.fromRGB(255, 255, 255),
			Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
		region(m, at(o, 17, 7, 0), Vector3.new(w + 4, 14, 21), "GravityFlip")
	end)

-- current_channel (PLATFORM 3): swim a 30-stud water channel while the current drags you sideways
-- toward a red reef. Climb out on the truss.
def("current_channel", "PLATFORM", 3, { Width = 8, Gap = 4, Strength = 14 },
	function(p) return { Length = 42, Rise = 0, MinRise = -8, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		local cw = w + 6
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 42, 0, w, p)
		P(m, { Name = "ChannelFloor", Size = Vector3.new(cw, 1, 30), CFrame = at(o, 21, -7.5, 0), Color = Color3.fromRGB(70, 80, 85), Material = Enum.Material.Slate })
		P(m, { Name = "ChannelWall", Size = Vector3.new(1, 8, 30), CFrame = at(o, 21, -3.5, -(cw / 2 + 0.5)), Color = Color3.fromRGB(70, 80, 85), Material = Enum.Material.Slate })
		local reef = P(m, { Name = "Reef", Size = Vector3.new(1.5, 8, 30), CFrame = at(o, 21, -3.5, cw / 2 + 0.75) })
		lethal(reef, p)
		local truss = Instance.new("TrussPart")
		truss.Anchored, truss.Size, truss.CFrame = true, Vector3.new(2, 8, 2), at(o, 35, -4, 0)
		truss.Color = Color3.fromRGB(200, 200, 210)
		truss.Parent = m
		local strength = (p.Strength or 14) * (p.Safe and 0.6 or 1)
		region(m, at(o, 21, -3, 0), Vector3.new(cw, 10, 30), "WindZone", { WindDir = o.RightVector, Strength = strength })
		task.defer(function()
			workspace.Terrain:FillBlock(at(o, 21, -4, 0), Vector3.new(cw, 6, 30), Enum.Material.Water)
		end)
	end)

-- ferry_raft (PLATFORM 3): a raft shuttles across 34 studs of water, pausing at each dock
def("ferry_raft", "PLATFORM", 3, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p) return { Length = 48, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 48, 0, w, p)
		sea(m, o, 6, 42, w)
		local raft = P(m, { Name = "Raft", Size = Vector3.new(w, 1, 8), CFrame = at(o, 11, -0.5, 0), Color = WOOD, Material = Enum.Material.WoodPlanks })
		local period = 8 + 2 * (p.Timing or 1.2)
		running(m, function(t, dt)
			local s = (1 - math.cos(2 * math.pi * t / period)) / 2
			s = s * s * (3 - 2 * s) -- eases in and out: it lingers at each dock
			moveTo(raft, at(o, 11 + 26 * s, -0.5, 0), dt)
		end)
	end)

-- collapsing_pier (HAZARD 4): step on the pier and its planks start dropping into the sea one by
-- one behind you. Each plank turns red and shakes for 0.5 s first. Resets when the pier is empty.
def("collapsing_pier", "HAZARD", 4, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p) return { Length = 44, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 44, 0, w, p)
		sea(m, o, 6, 38, w)
		local planks = {}
		for i = 1, 11 do
			if i ~= 5 and i ~= 9 then -- two 2-stud hops along the way
				local a = 6 + (i - 1) * 3 - 1
				local pl = slab(m, o, a + 1, a + 3, 0, w, { Name = "Plank", Color = WOOD, Material = Enum.Material.WoodPlanks })
				table.insert(planks, { part = pl, base = pl.CFrame })
			end
		end
		local step = (0.3 + 0.2 * (p.Timing or 1.2)) * (p.Safe and 1.4 or 1)
		local boxCF, boxSize = at(o, 22, 6, 0), Vector3.new(w + 6, 20, 36)
		local startT
		local function reset()
			startT = nil
			for _, pl in ipairs(planks) do
				pl.part.CFrame, pl.part.Color, pl.part.Transparency, pl.part.CanCollide = pl.base, WOOD, 0, true
			end
		end
		onDeathIn(m, boxCF, boxSize, reset)
		loop(m, function()
			RunService.Heartbeat:Wait()
			if #playersIn(boxCF, boxSize) == 0 then
				if startT then reset() end
				return
			end
			startT = startT or os.clock()
			local e = os.clock() - startT - 1 -- 1 s head start
			for i, pl in ipairs(planks) do
				local fallAt = (i - 1) * step + 0.5
				if e >= fallAt then
					if pl.part.CanCollide then
						pl.part.CanCollide, pl.part.Transparency = false, 0.8
						pl.part.CFrame = pl.base * CFrame.new(0, -3, 0)
					end
				elseif e >= fallAt - 0.5 then -- warning: red + shake
					pl.part.Color = DANGER
					pl.part.CFrame = pl.base * CFrame.new((math.floor(e * 10) % 2 == 0) and 0.15 or -0.15, 0, 0)
				end
			end
		end)
	end)

-- chase_wall (HAZARD 3): a red wall sweeps along the run behind you once you leave the start
def("chase_wall", "HAZARD", 3, { Width = 8, Gap = 4, Timing = 1.2 },
	function(p) return { Length = 52, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		for _, s in ipairs({ { 6, 16 }, { 19, 29 }, { 32, 46 } }) do slab(m, o, s[1], s[2], 0, w, { Color = p.Color }) end
		exitPad(m, o, 52, 0, w, p)
		sea(m, o, 6, 46, w)
		local wall = P(m, { Name = "ChaseWall", Size = Vector3.new(w + 2, 10, 1), CFrame = at(o, 4, 5, 0), CanCollide = false })
		wall.Color, wall.Material, wall.Transparency = DANGER, Enum.Material.Neon, 0.25
		local speed = (p.Safe and 8 or 10) + (1.2 - (p.Timing or 1.2)) * 3
		local boxCF, boxSize = at(o, 26, 6, 0), Vector3.new(w + 6, 20, 40)
		local pos, active = 4, false
		local function reset() pos, active = 4, false; wall.CFrame = at(o, 4, 5, 0) end
		onDeathIn(m, boxCF, boxSize, reset)
		loop(m, function()
			local dt = RunService.Heartbeat:Wait()
			if #playersIn(boxCF, boxSize) == 0 then
				if active or pos ~= 4 then reset() end
				return
			end
			if not active then warn05(wall, false); active = true; return end
			pos = math.min(pos + speed * dt, 46)
			wall.CFrame = at(o, pos, 5, 0)
			for _, plr in ipairs(Players:GetPlayers()) do
				local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
				if root then
					local rel = wall.CFrame:PointToObjectSpace(root.Position)
					if rel.Z > -0.8 and rel.Z < 6 and math.abs(rel.X) < wall.Size.X / 2 and math.abs(rel.Y) < 6 then
						hurt(plr.Character, p)
					end
				end
			end
		end)
	end)

-- companion_switch (UTILITY 2): ask the helper bot to hold the gate. It walks to the side switch;
-- the gate opens for 6 s (9 s with Pixel from the Lift), flashes 0.5 s, then closes.
def("companion_switch", "UTILITY", 2, { Width = 8, Gap = 4 },
	function(p) return { Length = 22, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 22, 0, w, { Color = p.Color })
		slab(m, o, 6, 12, 0, 5, { Name = "SwitchLedge", Color = p.Color, Side = -(w / 2 + 2.5) })
		local lever = P(m, { Name = "Switch", Size = Vector3.new(1.4, 2, 1.4), CFrame = at(o, 9, 1, -(w / 2 + 3)),
			Color = DANGER, Material = Enum.Material.Neon, CanCollide = false })
		local gate = P(m, { Name = "Gate", Size = Vector3.new(w + 0.4, 10, 1), CFrame = at(o, 14, 5, 0),
			Color = Color3.fromRGB(120, 200, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
		local label = billboard(gate, "Ask the helper", Color3.fromRGB(200, 255, 250))
		local home = at(o, 3, 0, -(w / 2 - 1)) * CFrame.Angles(0, math.rad(-90), 0)
		local bot, body = helperBot(m, home)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance = "Hold the gate", "Helper", 0, 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		local busy = false
		prompt.Triggered:Connect(function(plr)
			if busy then return end
			busy = true
			prompt.Enabled = false
			local hold = (plr:GetAttribute("Companion2") == "Pixel") and 9 or 6
			tweenModel(bot, at(o, 9, 0, -(w / 2 + 3) + 1.5) * CFrame.Angles(0, math.rad(-90), 0), 1.2)
			lever.Color = Color3.fromRGB(60, 255, 90)
			gate.CanCollide, gate.Transparency = false, 0.85
			for s = hold, 1, -1 do
				label.Text = ("Gate open: %d"):format(s)
				if s == 1 then
					task.wait(0.5)
					warn05(gate, false)
				else
					task.wait(1)
				end
			end
			gate.CanCollide, gate.Transparency = true, 0.3
			lever.Color = DANGER
			label.Text = "Ask the helper"
			tweenModel(bot, home, 1.2)
			prompt.Enabled = true
			busy = false
		end)
	end)

-- companion_boost (UTILITY 3): an 11-stud ledge, too tall to jump. The helper bot gives you a
-- double jump for 10 s (14 s with Volt from the Lift). Floor2Client does the second jump.
def("companion_boost", "UTILITY", 3, { Width = 8, Gap = 4 },
	function(p) return { Length = 18, Rise = 11, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 10, 0, w, { Color = p.Color })
		P(m, { Name = "Ledge", Size = Vector3.new(w, 11, 8), CFrame = at(o, 14, 5.5, 0), Color = Color3.fromRGB(110, 110, 120), Material = Enum.Material.Slate })
		P(m, { Name = "Exit", Size = Vector3.new(w, 0.2, 8), CFrame = at(o, 14, 11.05, 0), Color = p.Color, CanCollide = false })
		local bot, body = helperBot(m, at(o, 3, 0, -(w / 2 - 1)) * CFrame.Angles(0, math.rad(-90), 0))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance = "Double jump", "Helper", 0, 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		prompt.Triggered:Connect(function(plr)
			local secs = (plr:GetAttribute("Companion2") == "Volt") and 14 or 10
			plr:SetAttribute("DoubleJumpUntil", workspace:GetServerTimeNow() + secs)
		end)
		local _ = bot
	end)

Lib.Entries = entries
return Lib
