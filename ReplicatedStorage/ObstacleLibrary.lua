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
-- Rules every module follows: all parts anchored server-side (the spinning bar is the one
-- exception: the spinning bar's invisible hitbox is welded to the anchored bar). Plain Parts only (CollisionFidelity applies to meshes/unions, so there is none to set).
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
	local function update(theta, dt)
		local offset = swingDir * (math.sin(theta) * armLength) - Vector3.new(0, math.cos(theta) * armLength + 0.5, 0)
		local newPos = pivotPos + offset
		local old = plat.Position
		plat.CFrame = CFrame.new(newPos) * pivotCF.Rotation -- stays level
		plat.AssemblyLinearVelocity = (newPos - old) / math.max(dt, 1 / 240) -- carry the rider
		arm.CFrame = CFrame.lookAt(pivotPos + offset / 2, pivotPos + offset) * CFrame.Angles(math.rad(90), 0, 0)
	end
	return update, plat, light
end

local function running(m, fn)
	task.spawn(function()
		while m.Parent == nil do task.wait(0.2) end
		while m.Parent do
			local dt = RunService.Heartbeat:Wait()
			fn(serverTime(), dt)
		end
	end)
end

-- pendulum_crescendo: one platform; swing amplitude ramps 25 -> 65 deg, then 65-75 deg LETHAL
-- (red neon) for the last second, snaps back. Pivot glows brighter as amplitude grows.
def("pendulum_crescendo", "TIMING", 4,
	{ Width = 6, Gap = 4, ArmLength = 10, SafeAmplitude = 25, PeakAmplitude = 65, RampSeconds = 3, LethalSeconds = 1, Period = 2 },
	function(p) return { Length = 30, Rise = 0, MinRise = 0, ExitWidth = width(p, 6) } end,
	function(m, o, p)
		local w = width(p, 6)
		slab(m, o, 0, 6, 0, w, { Color = p.Color })
		exitPad(m, o, 30, 0, w, p)
		local L = p.ArmLength
		local update, plat, light = pendulum(m, at(o, 15, L + 0.5, 0), L, o.LookVector, Vector3.new(w, 1, 4), Color3.fromRGB(120, 120, 130))
		local base = plat.Color
		local SAFE_T, RAMP, LETHAL = 2, p.RampSeconds, p.LethalSeconds
		local cycle = SAFE_T + RAMP + LETHAL
		local lethalNow = false
		plat.Touched:Connect(function(hit)
			local c = charOf(hit)
			if c and lethalNow then hurt(c, p) end
		end)
		running(m, function(t, dt)
			local tau = t % cycle
			local amp
			if tau < SAFE_T then
				amp = p.SafeAmplitude
			elseif tau < SAFE_T + RAMP then
				amp = p.SafeAmplitude + (p.PeakAmplitude - p.SafeAmplitude) * (tau - SAFE_T) / RAMP
			else
				amp = p.PeakAmplitude + 10 * (tau - SAFE_T - RAMP) / LETHAL
			end
			local wasLethal = lethalNow
			lethalNow = tau >= SAFE_T + RAMP
			local warning = (not lethalNow) and tau >= SAFE_T + RAMP - 0.5 -- 0.5 s flash before lethal
			if lethalNow then
				plat.Color, plat.Material = DANGER, Enum.Material.Neon
			elseif warning then
				plat.Color = (math.floor(tau * 10) % 2 == 0) and FLASH or DANGER
				plat.Material = Enum.Material.Neon
			else
				plat.Color, plat.Material = base, Enum.Material.Metal
			end
			light.Brightness = 0.5 + 4 * (amp - p.SafeAmplitude) / (p.PeakAmplitude + 10 - p.SafeAmplitude)
			update(math.rad(amp) * math.sin(2 * math.pi * t / p.Period), dt)
			if lethalNow then -- standing riders don't re-fire Touched: check positions too
				for _, plr in ipairs(Players:GetPlayers()) do
					local c = plr.Character
					local root = c and c:FindFirstChild("HumanoidRootPart")
					if root then
						local rel = plat.CFrame:PointToObjectSpace(root.Position)
						if math.abs(rel.X) < plat.Size.X / 2 + 0.5 and math.abs(rel.Z) < plat.Size.Z / 2 + 0.5 and rel.Y > 0 and rel.Y < 4.5 then
							hurt(c, p)
						end
					end
				end
			end
			if wasLethal and not lethalNow then plat.Color = base end
		end)
	end)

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
		for i = 1, n do
			local update, plat = pendulum(m, at(o, 15 + 11 * (i - 1), L + 0.5, 0), L, o.LookVector, Vector3.new(w, 1, 4), p.Color)
			local orb = P(m, { Name = "CrestOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1),
				CFrame = plat.CFrame * CFrame.new(0, -1, 0), Color = Color3.fromRGB(255, 220, 40),
				Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
			table.insert(items, { update = update, plat = plat, orb = orb, lag = (i - 1) * p.PhaseOffset })
		end
		running(m, function(t, dt)
			for _, it in ipairs(items) do
				local s = math.sin(2 * math.pi * (t - it.lag) / p.Period)
				it.update(amp * s, dt)
				it.orb.CFrame = it.plat.CFrame * CFrame.new(0, -1, 0)
				it.orb.Transparency = 0.8 - 0.8 * math.abs(s) -- bright at a crest
			end
		end)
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
		running(m, function(t, dt)
			upA(amp * math.sin(2 * math.pi * t / p.PeriodA), dt)
			upB(amp * math.sin(2 * math.pi * t / p.PeriodB), dt)
			-- phase difference in seconds (phase fraction gap x the mean period)
			local d = math.abs((t / p.PeriodA) % 1 - (t / p.PeriodB) % 1)
			d = math.min(d, 1 - d) * (p.PeriodA + p.PeriodB) / 2
			local c = (d < 0.2) and GREEN or GREY
			platA.Color, platB.Color = c, c
			platA.Material = (d < 0.2) and Enum.Material.Neon or Enum.Material.Metal
			platB.Material = platA.Material
		end)
	end)

-- crescendo and drift have no safe teaching mode (spec: TeachSafe false)
Lib.pendulum_crescendo.TeachSafe = false
Lib.pendulum_drift.TeachSafe = false

Lib.Entries = entries
return Lib
