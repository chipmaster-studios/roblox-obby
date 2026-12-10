-- Levels (ModuleScript) -> put in ReplicatedStorage
-- Floor 1: 3 themed sections x 6 levels = 18 levels, then the Chipmaster boss run.
-- Every level is GENERATED from the data below; nothing is random (fixed formulas only).
--
-- The course climbs in a square spiral: each level runs along one side, then turns 90 degrees.
-- Each section starts on a big pad; the boss arena comes after level 18.
--
-- Each level:
--   * introduces exactly ONE new technique (TECHNIQUES[level]) and reuses earlier ones
--   * has ObstacleCount steps (one step = one discrete action: a jump, a ride, a climb, a dodge)
--   * gets PlatformWidth and TimingWindow from the difficulty formulas below
--   * teaches in a fixed order: safe intro -> practice -> test with the previous level's technique
--
-- Default Roblox character: jump height 7.2, walk speed 16, gravity 196.2.
-- Hard gap caps (place() enforces them): flat or up to 2 higher <= 7 studs, 3 higher <= 6 studs.

local storyModule = script.Parent:FindFirstChild("Story")
local Story = storyModule and require(storyModule) or {}
local towerStory = Story.Towers or {}

local TOWER_COLORS = {
	Color3.fromRGB(0, 140, 255),  -- Section 1 (Factory): blue
	Color3.fromRGB(160, 60, 255), -- Section 2 (Server Room): purple
	Color3.fromRGB(255, 120, 30), -- Section 3 (Core): hot orange (pure red is reserved for hazards)
}
local BOSS_DARK = Color3.fromRGB(20, 20, 25)
local BOSS_NEON = Color3.fromRGB(118, 255, 3)

local LEVEL_COUNT, PER_TOWER = 18, 6

-- Subsection switches (each Q commit turns one on)
local LENGTH_SCALING = false -- Q2
local DIFFICULTY_SCALING = false -- Q3
local TEACHING = false -- Q4
local CHECKPOINT_SCALING = false -- Q5

---------------------------------------------------------------------------
-- Q1. Technique ladder: level N introduces TECHNIQUES[N].
-- 1-12 are the requested ladder. The ladder has 12 entries but Floor 1 has 18 levels, so
-- 13-18 add one technique each, built only from parts the game already has
-- (spinner, beam, tiles, slides, walls, pads, falling platforms). No new mechanics.
---------------------------------------------------------------------------
local TECHNIQUES = {
	"flat_jump",          -- 1  basic gap, no height change
	"up_jump",            -- 2  land on a platform 2-3 studs higher
	"precision_landing",  -- 3  platform 3 studs wide or less
	"conveyor",           -- 4  moving floor
	"jump_pad",           -- 5  upward launch
	"wall_jump",          -- 6  jump into wall, then jump again
	"sliding_platform",   -- 7  platform that moves on a timer
	"truss_ladder",       -- 8  vertical climb
	"vanishing_tile",     -- 9  tile that disappears on a timer
	"falling_platform",   -- 10 platform that drops after landing
	"laser_sweep",        -- 11 moving hazard to dodge
	"combined_sequence",  -- 12 two earlier techniques in one jump (conveyor straight onto a narrow landing)
	"spinning_platform",  -- 13 rotating plank
	"beam_walk",          -- 14 long 2-stud beam
	"rhythm_tiles",       -- 15 three vanishing tiles in a timed sequence
	"moving_wall_jump",   -- 16 wall-jump off a sliding platform
	"launch_to_precision",-- 17 jump pad onto a narrow ledge
	"spinner_to_fall",    -- 18 spinner straight onto a falling platform
}

---------------------------------------------------------------------------
-- Difficulty formulas
---------------------------------------------------------------------------
local function round1(x) return math.floor(x * 10 + 0.5) / 10 end

-- Q2: every level is 2 obstacles longer than the one before: 6, 8, ... 40
local function obstacleCount(L)
	if not LENGTH_SCALING then return 8 end
	return 6 + 2 * (L - 1)
end

-- Q3: 10% relief at the first level of sections 2 and 3, so a new theme starts fresh
local function relief(L)
	return (L == PER_TOWER + 1 or L == 2 * PER_TOWER + 1) and 1.1 or 1
end
local function platformWidth(L)
	if not DIFFICULTY_SCALING then return 10 end
	return round1(math.max(3, 10 - 0.4 * (L - 1)) * relief(L))
end
local function timingWindow(L)
	if not DIFFICULTY_SCALING then return 1.2 end
	return math.floor(math.max(0.35, 1.2 - 0.05 * (L - 1)) * relief(L) * 100 + 0.5) / 100
end
-- Ordinary run gaps: 3 studs at level 1 up to 6, always inside the hard caps
local function runGap(L)
	return math.min(6, 3 + math.floor(L * 0.2))
end

-- How a TimingWindow (seconds) turns into mechanic settings. Smaller window = faster/tighter.
local function tune(T)
	return {
		Conv = math.min(18, 7 / T),       -- conveyor speed, studs/s
		Laser = math.min(22, 9 / T),      -- laser sweep speed, studs/s
		LaserPause = T,                   -- rest between sweeps (plus the 0.5 s red warning)
		Rot = math.min(110, 40 / T),      -- spinner speed, degrees/s
		SlideTime = 2 + 2 * T,            -- slide period, seconds
		SlideAmp = 3 + (1.2 - T) * 2,     -- slide distance, studs
		TileSolid = 0.6 + T,              -- vanishing tile stays solid this long (then 0.5 s warning)
		FallDelay = T,                    -- falling platform holds this long before its 0.5 s warning
	}
end

local function difficultyScore(W, T, N)
	local raw = 0.4 * (10 - W) / 7 + 0.4 * (1.2 - T) / 0.85 + 0.2 * (N - 6) / 34
	return round1(1 + 9 * math.clamp(raw, 0, 1))
end

---------------------------------------------------------------------------
-- Technique emitters: each returns the steps (obstacles) for one use of a technique.
-- ctx = { W = width, T = timing, gap = run gap, intro = true for the safe introduction }
---------------------------------------------------------------------------
local function S(gap, rise, w, l, kind)
	return { gap = gap, rise = rise, side = 0, w = w, l = l, kind = kind }
end
local function narrow(c) return c.intro and 4 or math.min(3, c.W) end
local function atLeast(c, n) return math.max(c.W, n) end

local EMIT = {
	flat_jump = function(c) return { S(c.gap, 0, c.W, 8, "s") } end,
	up_jump = function(c) return { S(math.min(c.gap, 6), c.intro and 2 or 3, c.W, 8, "s") } end,
	precision_landing = function(c) local w = narrow(c) return { S(math.min(c.gap, 5), 0, w, math.max(w, 3), "s") } end,
	conveyor = function(c) return { S(c.gap, 0, c.W, 14, "conv") } end,
	jump_pad = function(c) return { S(math.min(c.gap, 4), 0, atLeast(c, 6), 6, "pad"), S(2, 6, c.W, 8, "s") } end,
	wall_jump = function(c) return { S(0, c.intro and 8 or 9, atLeast(c, 5), 6, "wall") } end,
	sliding_platform = function(c) return { S(math.min(c.gap, 4), 0, atLeast(c, 4), 6, "slide") } end,
	truss_ladder = function(c) return { S(0, c.intro and 8 or 10, atLeast(c, 6), 6, "truss") } end,
	vanishing_tile = function(c) local w = atLeast(c, 4) return { S(math.min(c.gap, 5), 0, w, w, "tile") } end,
	falling_platform = function(c) local w = atLeast(c, 4) return { S(math.min(c.gap, 5), 0, w, w, "fall") } end,
	laser_sweep = function(c) return { S(math.min(c.gap, 4), 0, atLeast(c, 6), 14, "laser") } end,
	combined_sequence = function(c)
		local w = narrow(c)
		return { S(c.gap, 0, c.W, 12, "conv"), S(math.min(c.gap, 5), 0, w, math.max(w, 3), "s") }
	end,
	spinning_platform = function(c) return { S(math.min(c.gap, 5), 0, atLeast(c, 4), 16, "rot") } end,
	beam_walk = function(c) return { S(math.min(c.gap, 5), 0, c.intro and 3 or 2, 16, "beam") } end,
	rhythm_tiles = function(c)
		local w = atLeast(c, 4)
		local t = {}
		for i = 1, 3 do
			local s = S(math.min(c.gap, 4), 0, w, w, "tile")
			s.PhaseOffset = (i - 1) * 0.4 -- each tile goes 0.4 s after the one before
			t[i] = s
		end
		return t
	end,
	moving_wall_jump = function(c) return { S(math.min(c.gap, 4), 0, atLeast(c, 4), 6, "slide"), S(0, 9, atLeast(c, 5), 6, "wall") } end,
	launch_to_precision = function(c) local w = narrow(c) return { S(math.min(c.gap, 4), 0, atLeast(c, 6), 6, "pad"), S(2, 6, w, 4, "s") } end,
	spinner_to_fall = function(c) local w = atLeast(c, 4) return { S(math.min(c.gap, 5), 0, w, 16, "rot"), S(math.min(c.gap, 4), 0, w, w, "fall") } end,
}

-- Builds the step list for level L: start, teaching block, run, checkpoints, landing.
local function buildSteps(L)
	local N = obstacleCount(L)
	local W, T = platformWidth(L), timingWindow(L)
	local newTech = TECHNIQUES[L]
	local prevTech = TECHNIQUES[math.max(1, L - 1)]
	local normal = { W = W, T = T, gap = runGap(L), intro = false }
	local intro = { W = 10, T = math.max(1.5, T), gap = 2, intro = true }
	local steps = {}
	local function push(list, tech, role, ctx)
		for _, s in ipairs(list) do
			s.Tech, s.Role, s.Timing, s.Safe = tech, role, ctx.T, ctx.intro or nil
			table.insert(steps, s)
		end
	end
	local function use(tech, role, ctx)
		push(EMIT[tech](ctx), tech, role, ctx)
	end

	-- 1. start platform (the level's start checkpoint once Q5 is on)
	local start = S(2, 1, 10, 10, "s")
	start.Checkpoint = CHECKPOINT_SCALING or nil
	push({ start }, "flat_jump", "start", normal)

	-- 2. teaching block
	if TEACHING then
		use(newTech, "intro", intro)         -- safe introduction: wide, slow, catch floor
		use(newTech, "practice", normal)     -- one practice instance
		use(prevTech, "test", normal)        -- test: previous level's technique...
		use(newTech, "test", normal)         -- ...straight into the new one
	else
		use(newTech, "practice", normal)
		use(newTech, "practice", normal)
	end

	-- 3. checkpoint positions inside the run (Q5)
	local cpAt = {}
	if CHECKPOINT_SCALING then
		if L >= 12 then
			cpAt[math.floor(N / 3 + 0.5)] = true
			cpAt[math.floor(2 * N / 3 + 0.5)] = true
		elseif L >= 6 then
			cpAt[math.floor(N / 2 + 0.5)] = true
		end
	end

	-- 4. run: alternate the new technique with earlier ones until one step is left for the landing
	local i = 0
	while #steps < N - 1 do
		local index = #steps + 1
		if cpAt[index] then
			local cp = S(normal.gap, 1, 10, 10, "s") -- wide rest platform = mid-level checkpoint
			cp.Checkpoint = true
			push({ cp }, "flat_jump", "checkpoint", normal)
		else
			i += 1
			local tech = (i % 2 == 1) and newTech or TECHNIQUES[((i * 7 + L) % L) + 1]
			local list = EMIT[tech](normal)
			if #steps + #list > N - 1 then
				tech, list = "flat_jump", EMIT.flat_jump(normal)
			end
			push(list, tech, "run", normal)
		end
	end

	-- 5. landing
	push({ S(normal.gap, 1, 10, 10, "s") }, "flat_jump", "end", normal)
	return steps, N, W, T
end

---------------------------------------------------------------------------
-- Placement
---------------------------------------------------------------------------
-- Boss precision run: 3 narrow beams, 2 rotating platforms, 1 disappearing platform. No checkpoints.
-- kinds: "beam" narrow beam, "rot" rotating platform, "tile" disappearing platform (touching it opens the jaw)
local BOSS_STEPS = {
	-- widths +1 stud for touch thumbsticks
	{ 8, 2, 0, 2, 18, "beam" }, { 8, 2, 3, 2, 18, "beam" }, { 9, 2, -3, 3, 18, "rot" },
	{ 9, 1, 0, 3, 18, "rot" }, { 9, 2, 0, 2, 18, "beam" }, { 9, 2, 0, 4, 4, "tile" },
}
local BOSS_PARAMS = { RotSpeed = 110 }

local PAD = 14 -- section start / boss arena pad size
local DIRS = { Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0) }

local function rightOf(F)
	return Vector3.new(F.Z, 0, -F.X)
end
local function extentAlong(size, F)
	return math.abs(F.X) * size.X / 2 + math.abs(F.Z) * size.Z / 2
end

-- Longest gap a default character can clear when the landing is `rise` higher, minus 1 stud,
-- then the hard caps: flat or up to 2 higher <= 7, 3 higher <= 6.
local G, WALK = 196.2, 16
local V0 = math.sqrt(2 * G * 7.2)
local function maxGap(rise)
	local disc = V0 * V0 - 2 * G * math.max(rise, 0)
	if disc <= 0 then return 0 end
	local physics = math.floor(WALK * (V0 + math.sqrt(disc)) / G - 1)
	if rise <= 2 then return math.min(physics, 7) end
	if rise <= 3 then return math.min(physics, 6) end
	return physics
end

local function place(last, F, gap, rise, side, w, l, h)
	h = h or 1
	gap = math.min(gap, maxGap(rise)) -- never build an impossible jump
	local top = last.Top + rise
	local size = (F.Z ~= 0) and Vector3.new(w, h, l) or Vector3.new(l, h, w)
	local flat = Vector3.new(last.Center.X, 0, last.Center.Z) + F * (extentAlong(last.Size, F) + gap + l / 2) + rightOf(F) * side
	return { Center = Vector3.new(flat.X, top - h / 2, flat.Z), Size = size, Top = top, Dir = F }
end

local Levels = {}
local start = { Center = Vector3.new(0, 10, 0), Size = Vector3.new(PAD, 1, PAD), Top = 10.5 }
local last = start
local towerPads = { start.Center }
local checkpointList = {} -- ordered: every checkpoint in course order (Q5)
local towerPadCP = {}
local function addCheckpoint(pos, tower, level)
	table.insert(checkpointList, { Pos = pos, Tower = tower, Level = level })
	return #checkpointList
end
towerPadCP[1] = addCheckpoint(Vector3.new(0, start.Top, 0), 1, 1)

for L = 1, LEVEL_COUNT do
	local tower = math.ceil(L / PER_TOWER)
	local levelIndex = (L - 1) % PER_TOWER + 1
	local F = DIRS[(L - 1) % 4 + 1]

	-- New section (2 or 3): a big start pad first
	if levelIndex == 1 and tower > 1 then
		last = place(last, last.Dir or F, 6, 2, 0, PAD, PAD)
		last.Size = Vector3.new(PAD, 1, PAD)
		table.insert(towerPads, last.Center)
		towerPadCP[tower] = addCheckpoint(Vector3.new(last.Center.X, last.Top, last.Center.Z), tower, L)
	end

	local steps, N, W, T = buildSteps(L)
	local t = tune(T)
	local level = {
		TowerIndex = tower,
		LevelIndex = levelIndex,
		Theme = TOWER_COLORS[tower],
		NewTechnique = TECHNIQUES[L],
		CoreMechanic = TECHNIQUES[L],
		ObstacleType = TECHNIQUES[L],
		ObstacleCount = N,
		PlatformWidth = W,
		TimingWindow = T,
		DifficultyScore = difficultyScore(W, T, N),
		-- level-wide settings (older BuildLevel reads these; per-platform Timing overrides them)
		Params = { Conv = t.Conv, Laser = t.Laser, Rot = t.Rot, Amp = t.SlideAmp, Time = t.SlideTime, Phase = 0.4 },
		PlatformPositions = {},
		Platforms = {},
		CoinPositions = {},
		Safe = false,
		DeathY = math.max(last.Top - 10, 5),
		CheckpointPos = (levelIndex == 1) and towerPads[tower] or nil,
		StoryBeat = (levelIndex == 1) and (towerStory[tower] or "") or "",
	}

	-- coins: 3 per level, spread through the run, one on a small detour, one a little higher
	local coinSteps = { math.max(2, math.floor(N * 0.3)), math.floor(N * 0.55), math.floor(N * 0.8) }
	local coinOffsets = { { 0, 0 }, { 3, 0 }, { 0, 3 } }

	for n, step in ipairs(steps) do
		local kind = step.kind
		local h = (kind == "wall") and (step.rise + 2) or (kind == "truss") and (step.rise + 1) or 1
		local prevTop = last.Top
		last = place(last, F, step.gap, step.rise, step.side, step.w, step.l, h)
		local plat = { Pos = last.Center, Size = last.Size, Kind = kind, Index = n, Dir = F, Top = last.Top,
			PrevTop = prevTop, Gap = math.min(step.gap, maxGap(step.rise)),
			Tech = step.Tech, Role = step.Role, Timing = step.Timing, Safe = step.Safe, PhaseOffset = step.PhaseOffset }
		if kind == "pad" then
			local nextStep = steps[n + 1]
			local nextRise = nextStep and nextStep.rise or 6
			plat.Launch = math.sqrt(2 * G * (nextRise + 4)) -- clears the next ledge with ~4 studs to spare
		end
		if step.Checkpoint then
			plat.CP = addCheckpoint(Vector3.new(last.Center.X, last.Top, last.Center.Z), tower, L)
		end
		table.insert(level.PlatformPositions, last.Center)
		table.insert(level.Platforms, plat)
		if n == 1 then
			level.StartPos = Vector3.new(last.Center.X, last.Top + 3, last.Center.Z)
		end
		for k, idx in ipairs(coinSteps) do
			if idx == n then
				local off, up = coinOffsets[k][1], coinOffsets[k][2]
				table.insert(level.CoinPositions, Vector3.new(last.Center.X, last.Top + 3 + up, last.Center.Z) + rightOf(F) * off)
			end
		end
	end

	table.insert(Levels, level)
end

-- Boss arena: a dark pad, then the precision run heading +Z toward The Chipmaster's face
last = place(last, last.Dir, 6, 2, 0, PAD + 2, PAD + 2)
local bossPad = last
towerPadCP[4] = addCheckpoint(Vector3.new(bossPad.Center.X, bossPad.Top, bossPad.Center.Z), 4, LEVEL_COUNT + 1)
local Fb = DIRS[1]
local boss = {
	StartPos = bossPad.Center,
	StartSize = Vector3.new(PAD + 2, 1, PAD + 2),
	DeathY = bossPad.Top - 10,
	Params = BOSS_PARAMS,
	Platforms = {},
	Color = BOSS_DARK,
	Accent = BOSS_NEON,
	StoryBeat = Story.Boss or "",
}
for n, step in ipairs(BOSS_STEPS) do
	local gap, rise, side, w, l, kind = table.unpack(step)
	last = place(last, Fb, gap, rise, side, w, l)
	table.insert(boss.Platforms, { Pos = last.Center, Size = last.Size, Kind = kind, Index = n, Dir = Fb })
end
-- The mouth floor (top of the jaw) sits 20 studs above the spot, and the jaw's front edge is
-- 20 studs in front of it. Put the mouth level with the last tile, 4 studs past its far edge.
local farEdge = last.Center.Z + last.Size.Z / 2
boss.SpotCFrame = CFrame.new(last.Center.X, last.Top - 20, farEdge + 4 + 20)

Levels.Boss = boss
Levels.TowerPads = towerPads
Levels.TowerCount = 3
Levels.LevelsPerTower = PER_TOWER
Levels.Techniques = TECHNIQUES
Levels.Tune = tune
Levels.Checkpoints = checkpointList  -- Q5: ordered list, server validates sequence + distance
Levels.TowerPadCP = towerPadCP       -- checkpoint index of section pads "1".."3" and arena "4"
Levels.CheckpointScaling = CHECKPOINT_SCALING
local total = 0
for _, level in ipairs(Levels) do
	total += #level.CoinPositions
end
-- Starter coin: on a low block on the Floor 1 pad, 6 studs from spawn. The first-success moment.
Levels.StartCoin = { Block = Vector3.new(6, start.Top + 1, 0), Coin = Vector3.new(6, start.Top + 4.5, 0) }
total += 1
Levels.TotalCoins = total -- 54 in the levels + 1 starter coin

return Levels
