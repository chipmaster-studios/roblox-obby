-- Levels (ModuleScript) -> put in ReplicatedStorage
-- Tower layout: 3 themed towers x 6 levels = 18 levels, then the Chipmaster boss run.
-- Every level is hand-designed below (STEPS). Nothing here is random.
--
-- The course climbs in a square spiral: each level runs along one side, then turns 90 degrees.
-- Tower 2 starts on top of Tower 1, Tower 3 on top of Tower 2, then the boss arena.
--
-- A step is { gap, rise, side, width, length, kind }:
--   gap    = studs of empty air between the previous platform's far edge and this one
--   rise   = how much higher this platform's top is than the previous one
--   side   = sideways shift (studs) from the previous platform's centre line
--   width / length = footprint across / along the direction of travel
--   kind   = "s" static platform, "m" the level's core mechanic, "wall" wall-jump wall with a ledge on top
-- Coins = which steps get a coin floating above them (3 per level).
--
-- Default Roblox character: jump height ~7.2 studs, flat jump distance ~8.7 studs.
-- place() caps every gap to what that jump can clear (see maxGap), so big numbers below are clamped.

local storyModule = script.Parent:FindFirstChild("Story")
local Story = storyModule and require(storyModule) or {}
local towerStory = Story.Towers or {}

local TOWER_COLORS = {
	Color3.fromRGB(0, 140, 255),  -- Tower 1: blue
	Color3.fromRGB(160, 60, 255), -- Tower 2: purple
	Color3.fromRGB(255, 120, 30), -- Tower 3: hot orange (pure red is reserved for hazards)
}
local BOSS_DARK = Color3.fromRGB(20, 20, 25)
local BOSS_NEON = Color3.fromRGB(118, 255, 3)

-- Kinds (6th field of a step):
--   s      static platform
--   conv   conveyor along the path; flips every 3 s, flashes white 0.5 s before it flips   (Params.Conv)
--   pad    jump pad: launches you up onto the next, higher platform
--   tile   vanishing tile: jitters 0.5 s, then gone 0.4 s, 2 s cycle                      (Params.Phase)
--   rot    plank spinning around its centre                                              (Params.Rot)
--   beam   1-stud beam;  wall = wall-jump wall (white strip glows as you get close)
--   truss  tall block with a truss ladder on the near face: climb it
--   slide  platform sliding side to side                                  (Params.Amp, Params.Time)
--   laser  wide platform with a laser bar sweeping along it; the floor flashes red 0.5 s before
--          each sweep. Touching the bar: back to the tower start (Safe levels: back to the level start)
--   fall   falling platform: jitters 0.5 s after you land, then drops for 2.5 s
-- Safe = true: railed, no real gaps; slide/fall platforms get a catch floor 4 studs below.
-- Coins: step index, or { step, sideways offset, extra height } for detour coins.
-- Every tower: levels 1-3 are zero-fail tutorials of its new mechanic, level 4 puts it over real
-- gaps, level 5 adds pressure with an older obstacle, level 6 is the highlight combo.
local DESIGN = {
	-- TOWER 1: Factory floor (blue). New: jump pads + conveyors. Kept: vanishing tiles.
	{ Tower = 1, Mechanic = "walkway + first jump pad", Safe = true, Params = {}, Coins = { 1, 2, { 3, 3, 0 } }, Steps = {
		{ 0, 0, 0, 10, 10, "s" }, { 0, 1, 0, 10, 10, "s" }, { 0, 1, 0, 10, 10, "s" }, { 0, 0, 0, 10, 6, "pad" }, { 0, 6, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "conveyor intro", Safe = true, Params = { Conv = 6 }, Coins = { 2, { 3, 3, 0 }, { 5, -3, 0 } }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 0, 0, 0, 10, 18, "conv" }, { 0, 1, 0, 10, 8, "s" }, { 0, 0, 0, 10, 6, "pad" }, { 0, 8, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "jump pad chain", Safe = true, Params = {}, Coins = { 1, { 2, 0, 8 }, { 5, 3, 0 } }, Steps = {
		{ 0, 1, 0, 10, 8, "s" }, { 0, 0, 0, 10, 6, "pad" }, { 0, 8, 0, 10, 8, "s" }, { 0, 0, 0, 10, 6, "pad" }, { 0, 8, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "jump pads over gaps", Params = { Conv = 10 }, Coins = { { 2, 0, 6 }, 4, { 5, 2, 0 } }, Steps = {
		{ 2, 1, 0, 10, 8, "s" }, { 2, 0, 0, 9, 7, "pad" }, { 2, 6, 0, 10, 8, "s" }, { 3, 1, 0, 9, 16, "conv" }, { 3, 1, 0, 10, 8, "s" } } },
	{ Tower = 1, Mechanic = "vanishing tiles into a pad", Params = { Phase = 0.8 }, Coins = { 2, { 4, 0, 7 }, { 5, 2, 0 } }, Steps = {
		{ 3, 1, 0, 9, 8, "s" }, { 3, 0, 0, 8, 8, "tile" }, { 3, 1, 0, 8, 8, "tile" }, { 3, 0, 0, 9, 7, "pad" }, { 3, 6, 0, 9, 8, "s" }, { 3, 1, 0, 10, 8, "s" } } },
	{ Tower = 1, Mechanic = "HIGHLIGHT: conveyor -> pad -> conveyor -> pad", Params = { Conv = 12 }, Coins = { { 2, 2, 0 }, { 3, 0, 8 }, { 5, 0, 8 } }, Steps = {
		{ 4, 1, 0, 8, 8, "s" }, { 4, 0, 0, 6, 20, "conv" }, { 3, 0, 0, 6, 6, "pad" }, { 3, 7, 0, 6, 16, "conv" }, { 3, 0, 0, 6, 6, "pad" }, { 3, 8, 0, 10, 10, "s" } } },

	-- TOWER 2: Server room (purple, dark). New: truss ladders + sliding platforms. Kept: spinners, wall-jump.
	{ Tower = 2, Mechanic = "truss ladder intro", Safe = true, Params = {}, Coins = { 2, { 3, 3, 0 }, 4 }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 0, 10, 0, 10, 8, "truss" }, { 0, 0, 0, 10, 10, "s" }, { 0, 10, 0, 10, 8, "truss" }, { 0, 0, 0, 10, 10, "s" } } },
	{ Tower = 2, Mechanic = "sliding platform intro", Safe = true, Params = { Amp = 3, Time = 4 }, Coins = { 2, { 3, 3, 0 }, 4 }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 2, 0, 0, 8, 8, "slide" }, { 2, 0, 0, 10, 8, "s" }, { 2, 0, 0, 8, 8, "slide" }, { 2, 0, 0, 10, 10, "s" } } },
	{ Tower = 2, Mechanic = "climb then ride", Safe = true, Params = { Amp = 3, Time = 3.5 }, Coins = { 2, 3, { 4, -3, 0 } }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 0, 8, 0, 10, 8, "truss" }, { 2, 0, 0, 8, 8, "slide" }, { 2, 0, 0, 10, 10, "s" } } },
	{ Tower = 2, Mechanic = "sliding platforms over gaps", Params = { Amp = 4, Time = 3 }, Coins = { 2, 4, { 5, 2, 0 } }, Steps = {
		{ 5, 1, 0, 6, 6, "s" }, { 5, 0, 0, 5, 6, "slide" }, { 5, 0, 0, 5, 6, "slide" }, { 5, 0, 0, 5, 6, "slide" }, { 5, 1, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "BREATHER: easy climb, wide beam, slow slide", Params = { Amp = 3, Time = 3.6 }, Coins = { 2, 4, 5 }, Steps = {
		{ 3, 1, 0, 9, 8, "s" }, { 0, 8, 0, 9, 7, "truss" }, { 0, 0, 0, 3, 14, "beam" }, { 0, 7, 0, 9, 7, "wall" }, { 3, 0, 0, 8, 8, "slide" }, { 3, 1, 0, 10, 8, "s" } } },
	{ Tower = 2, Mechanic = "HIGHLIGHT: slide -> spinner -> slide -> climb", Params = { Amp = 4, Time = 2.4, Rot = 60 }, Coins = { 2, 3, { 6, 2, 0 } }, Steps = {
		{ 5, 1, 0, 6, 6, "s" }, { 5, 0, 0, 5, 6, "slide" }, { 5, 0, 0, 4, 16, "rot" }, { 5, 0, 0, 5, 6, "slide" }, { 4, 1, 0, 6, 6, "s" }, { 0, 12, 0, 6, 6, "truss" }, { 0, 0, 0, 8, 8, "s" } } },

	-- TOWER 3: Overheating core (red, steam). New: sweeping lasers + falling platforms. Kept: tiles, spinners.
	{ Tower = 3, Mechanic = "laser intro", Safe = true, Params = { Laser = 8 }, Coins = { { 2, 3, 0 }, 3, { 4, -3, 0 } }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 0, 0, 0, 10, 16, "laser" }, { 0, 1, 0, 10, 8, "s" }, { 0, 0, 0, 10, 16, "laser" }, { 0, 1, 0, 10, 10, "s" } } },
	{ Tower = 3, Mechanic = "falling platform intro", Safe = true, Params = {}, Coins = { 2, 3, { 4, 2, 0 } }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 2, 0, 0, 8, 8, "fall" }, { 2, 0, 0, 8, 8, "fall" }, { 2, 0, 0, 8, 8, "fall" }, { 2, 0, 0, 10, 10, "s" } } },
	{ Tower = 3, Mechanic = "laser then falling", Safe = true, Params = { Laser = 10 }, Coins = { { 2, -3, 0 }, 3, 4 }, Steps = {
		{ 0, 1, 0, 10, 10, "s" }, { 0, 0, 0, 10, 16, "laser" }, { 2, 0, 0, 8, 8, "fall" }, { 2, 0, 0, 8, 8, "fall" }, { 2, 0, 0, 10, 10, "s" } } },
	{ Tower = 3, Mechanic = "falling platforms over gaps", Params = {}, Coins = { 2, { 3, 1, 0 }, 5 }, Steps = {
		{ 6, 1, 0, 6, 6, "s" }, { 6, 0, 0, 4, 4, "fall" }, { 6, 1, 0, 4, 4, "fall" }, { 6, 0, 0, 4, 4, "fall" }, { 6, 1, 0, 4, 4, "fall" }, { 5, 1, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "BREATHER: wide tiles, slow laser, slow spinner", Params = { Phase = 0.9, Laser = 9, Rot = 50 }, Coins = { 2, { 4, 3, 0 }, 6 }, Steps = {
		{ 3, 1, 0, 9, 8, "s" }, { 3, 0, 0, 8, 8, "tile" }, { 3, 1, 0, 8, 8, "tile" }, { 3, 0, 0, 10, 16, "laser" }, { 3, 0, 0, 4, 18, "rot" }, { 3, 1, 0, 9, 8, "s" } } },
	{ Tower = 3, Mechanic = "HIGHLIGHT: laser -> falling -> laser -> falling", Params = { Laser = 16 }, Coins = { { 2, 3, 0 }, 4, 6 }, Steps = {
		{ 5, 1, 0, 6, 6, "s" }, { 5, 0, 0, 8, 16, "laser" }, { 6, 0, 0, 4, 4, "fall" }, { 6, 1, 0, 4, 4, "fall" }, { 5, 0, 0, 8, 16, "laser" }, { 6, 0, 0, 4, 4, "fall" }, { 5, 1, 0, 8, 8, "s" } } },
}

-- Boss precision run: 3 narrow beams, 2 rotating platforms, 1 disappearing platform. No checkpoints.
-- kinds: "beam" narrow beam, "rot" rotating platform, "tile" disappearing platform (touching it opens the jaw)
local BOSS_STEPS = {
	-- widths +1 stud for touch thumbsticks
	{ 8, 2, 0, 2, 18, "beam" }, { 8, 2, 3, 2, 18, "beam" }, { 9, 2, -3, 3, 18, "rot" },
	{ 9, 1, 0, 3, 18, "rot" }, { 9, 2, 0, 2, 18, "beam" }, { 9, 2, 0, 4, 4, "tile" },
}
local BOSS_PARAMS = { RotSpeed = 110 }

local PAD = 14 -- tower start / boss arena pad size
local DIRS = { Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0) }

local function rightOf(F)
	return Vector3.new(F.Z, 0, -F.X)
end
local function extentAlong(size, F)
	return math.abs(F.X) * size.X / 2 + math.abs(F.Z) * size.Z / 2
end

-- Longest gap a default character can actually clear when the landing is `rise` higher.
-- Jump height 7.2, gravity 196.2, walk speed 16; minus 1 stud of safety margin.
local G, WALK = 196.2, 16
local V0 = math.sqrt(2 * G * 7.2)
local function maxGap(rise)
	local disc = V0 * V0 - 2 * G * math.max(rise, 0)
	if disc <= 0 then return 0 end
	return math.floor(WALK * (V0 + math.sqrt(disc)) / G - 1)
end

-- Places a platform relative to the previous one and returns its record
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

for g, def in ipairs(DESIGN) do
	local F = DIRS[(g - 1) % 4 + 1]
	local levelIndex = (g - 1) % 6 + 1

	-- New tower (2 or 3): a big start pad first
	if levelIndex == 1 and def.Tower > 1 then
		last = place(last, last.Dir or F, 6, 2, 0, PAD, PAD)
		last.Size = Vector3.new(PAD, 1, PAD)
		table.insert(towerPads, last.Center)
	end

	local level = {
		TowerIndex = def.Tower,
		LevelIndex = levelIndex,
		Theme = TOWER_COLORS[def.Tower],
		CoreMechanic = def.Mechanic,
		ObstacleType = def.Mechanic,
		Params = def.Params,
		PlatformPositions = {},
		Platforms = {},
		CoinPositions = {},
		Safe = def.Safe or false, -- railed level: no gaps, can't fall
		-- fall this far below the level's starting height and you're out; never below 5, so
		-- landing on the ground under the tower always resets you
		DeathY = math.max(last.Top - 10, 5),
		CheckpointPos = (levelIndex == 1) and towerPads[def.Tower] or nil,
		StoryBeat = (levelIndex == 1) and (towerStory[def.Tower] or "") or "",
	}

	for n, step in ipairs(def.Steps) do
		local gap, rise, side, w, l, kind = table.unpack(step)
		local h = (kind == "wall") and (rise + 2) or (kind == "truss") and (rise + 1) or 1
		local prevTop = last.Top
		last = place(last, F, gap, rise, side, w, l, h)
		local plat = { Pos = last.Center, Size = last.Size, Kind = kind, Index = n, Dir = F, Top = last.Top,
			PrevTop = prevTop, Gap = math.min(gap, maxGap(rise)) }
		if kind == "pad" then
			local nextStep = def.Steps[n + 1]
			local nextRise = nextStep and nextStep[2] or 6
			plat.Launch = math.sqrt(2 * G * (nextRise + 4)) -- clears the next ledge with ~4 studs to spare
		end
		table.insert(level.PlatformPositions, last.Center)
		table.insert(level.Platforms, plat)
		if n == 1 then
			level.StartPos = Vector3.new(last.Center.X, last.Top + 3, last.Center.Z)
		end
		for _, c in ipairs(def.Coins) do
			local idx, off, up = c, 0, 0
			if type(c) == "table" then idx, off, up = c[1], c[2], c[3] end
			if idx == n then
				local pos = Vector3.new(last.Center.X, last.Top + 3 + up, last.Center.Z) + rightOf(F) * off
				table.insert(level.CoinPositions, pos)
			end
		end
	end

	table.insert(Levels, level)
end

-- Boss arena: a dark pad, then the precision run heading +Z toward The Chipmaster's face
last = place(last, last.Dir, 6, 2, 0, PAD + 2, PAD + 2)
local bossPad = last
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
Levels.LevelsPerTower = 6
local total = 0
for _, level in ipairs(Levels) do
	total += #level.CoinPositions
end
-- Starter coin: on a low block on the Tower 1 pad, 6 studs from spawn. The first-success moment.
Levels.StartCoin = { Block = Vector3.new(6, start.Top + 1, 0), Coin = Vector3.new(6, start.Top + 4.5, 0) }
total += 1
Levels.TotalCoins = total -- 54 in the levels + 1 starter coin

return Levels
