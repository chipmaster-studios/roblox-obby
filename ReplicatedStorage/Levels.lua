-- Levels (ModuleScript) -> put in ReplicatedStorage
-- Hardcore tower layout: 3 towers x 6 levels = 18 levels, then the Chipmaster boss run.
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
	Color3.fromRGB(255, 40, 60),  -- Tower 3: red
}
local BOSS_DARK = Color3.fromRGB(20, 20, 25)
local BOSS_NEON = Color3.fromRGB(118, 255, 3)

-- Params per mechanic:
--   rotating_platform: Speed = degrees per second
--   conveyor_reverse:  Speed = studs per second (direction flips every 3 s)
--   disappearing_tile: Phase = seconds of offset between neighbouring tiles (cycle is always 2 s)
--   narrow_beam:       beams are 1 stud wide; "wall" steps need a wall-jump
local DESIGN = {
	-- TOWER 1: tutorial. Big platforms, short gaps, slow timing.
	-- Level 1 is the first minute: one continuous railed walkway, no gaps, no timing, no way to fall.
	{ Tower = 1, Mechanic = "walkway", Safe = true, Params = {}, Coins = { 1, 2, 3 }, Steps = {
		{ 0, 0, 0, 10, 10, "s" }, { 0, 1, 0, 10, 10, "s" }, { 0, 1, 0, 10, 10, "s" }, { 0, 1, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "conveyor_reverse", Params = { Speed = 8 }, Coins = { 2, 3, 4 }, Steps = {
		{ 4, 1, 0, 8, 8, "s" }, { 3, 0, 0, 8, 16, "m" }, { 4, 1, 0, 8, 8, "s" }, { 3, 0, 0, 8, 16, "m" }, { 4, 1, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "rotating_platform", Params = { Speed = 30 }, Coins = { 2, 3, 4 }, Steps = {
		{ 4, 1, 0, 8, 8, "s" }, { 4, 0, 0, 4, 16, "m" }, { 4, 1, 0, 8, 8, "s" }, { 4, 0, 0, 4, 16, "m" }, { 4, 1, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "narrow_beam", Params = {}, Coins = { 2, 3, 4 }, Steps = {
		{ 4, 1, 0, 8, 8, "s" }, { 0, 0, 0, 1, 20, "m" }, { 0, 9, 0, 10, 8, "wall" }, { 4, 0, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "disappearing_tile", Params = { Phase = 0.3 }, Coins = { 1, 2, 4 }, Steps = {
		{ 4, 1, 0, 7, 7, "m" }, { 4, 1, 2, 7, 7, "m" }, { 4, 1, -2, 7, 7, "m" }, { 4, 1, 0, 7, 7, "m" }, { 4, 1, 0, 10, 10, "s" } } },
	{ Tower = 1, Mechanic = "rotating_platform", Params = { Speed = 40 }, Coins = { 2, 3, 4 }, Steps = {
		{ 4, 1, 0, 8, 8, "s" }, { 4, 0, 0, 4, 16, "m" }, { 3, 1, 0, 4, 16, "m" }, { 4, 1, 0, 10, 10, "s" } } },

	-- TOWER 2: standard. Tight jumps, timing required.
	{ Tower = 2, Mechanic = "conveyor_reverse", Params = { Speed = 14 }, Coins = { 2, 3, 4 }, Steps = {
		{ 6, 2, 0, 6, 6, "s" }, { 5, 0, 0, 6, 18, "m" }, { 6, 2, 0, 5, 5, "s" }, { 5, 0, 0, 5, 18, "m" }, { 6, 2, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "rotating_platform", Params = { Speed = 60 }, Coins = { 2, 3, 5 }, Steps = {
		{ 6, 2, 0, 6, 6, "s" }, { 6, 0, 0, 3, 16, "m" }, { 5, 1, 0, 3, 16, "m" }, { 6, 2, 0, 6, 6, "s" }, { 6, 0, 0, 3, 16, "m" }, { 6, 2, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "disappearing_tile", Params = { Phase = 0.4 }, Coins = { 2, 3, 5 }, Steps = {
		{ 6, 2, 0, 6, 6, "m" }, { 6, 2, 3, 5, 5, "m" }, { 7, 1, -3, 5, 5, "m" }, { 6, 2, 0, 5, 5, "m" }, { 7, 1, 0, 5, 5, "m" }, { 6, 2, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "narrow_beam", Params = {}, Coins = { 2, 4, 5 }, Steps = {
		{ 6, 2, 0, 6, 6, "s" }, { 0, 0, 0, 1, 24, "m" }, { 0, 10, 0, 8, 6, "wall" }, { 0, 0, 0, 1, 20, "m" }, { 0, 10, 0, 8, 6, "wall" }, { 6, 1, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "conveyor_reverse", Params = { Speed = 18 }, Coins = { 2, 4, 5 }, Steps = {
		{ 7, 2, 0, 5, 5, "s" }, { 5, 0, 0, 5, 22, "m" }, { 7, 2, 0, 4, 4, "s" }, { 5, 0, 0, 4, 22, "m" }, { 7, 2, 0, 4, 4, "s" }, { 6, 1, 0, 8, 8, "s" } } },
	{ Tower = 2, Mechanic = "rotating_platform", Params = { Speed = 80 }, Coins = { 2, 3, 4 }, Steps = {
		{ 7, 2, 0, 5, 5, "s" }, { 6, 0, 0, 3, 18, "m" }, { 6, 1, 0, 3, 18, "m" }, { 6, 1, 0, 3, 18, "m" }, { 7, 2, 0, 8, 8, "s" } } },

	-- TOWER 3: hell. Near-max jumps, tiny platforms, fast cycles.
	{ Tower = 3, Mechanic = "disappearing_tile", Params = { Phase = 0.6 }, Coins = { 2, 4, 6 }, Steps = {
		{ 9, 3, 0, 4, 4, "m" }, { 10, 2, 4, 3, 3, "m" }, { 10, 3, -4, 3, 3, "m" }, { 10, 2, 0, 3, 3, "m" }, { 11, 2, 4, 3, 3, "m" }, { 10, 3, 0, 3, 3, "m" }, { 9, 2, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "narrow_beam", Params = {}, Coins = { 2, 4, 6 }, Steps = {
		{ 9, 3, 0, 4, 4, "s" }, { 0, 0, 0, 1, 30, "m" }, { 0, 11, 0, 6, 4, "wall" }, { 0, 0, 0, 1, 26, "m" }, { 0, 11, 0, 6, 4, "wall" }, { 0, 0, 0, 1, 22, "m" }, { 0, 11, 0, 6, 4, "wall" }, { 9, 2, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "rotating_platform", Params = { Speed = 120 }, Coins = { 2, 3, 5 }, Steps = {
		{ 9, 3, 0, 4, 4, "s" }, { 8, 0, 0, 2, 18, "m" }, { 8, 1, 0, 2, 18, "m" }, { 8, 1, 0, 2, 18, "m" }, { 8, 1, 0, 2, 18, "m" }, { 9, 2, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "conveyor_reverse", Params = { Speed = 26 }, Coins = { 2, 4, 6 }, Steps = {
		{ 10, 3, 0, 4, 4, "s" }, { 6, 0, 0, 3, 26, "m" }, { 10, 3, 0, 3, 3, "s" }, { 6, 0, 0, 3, 26, "m" }, { 10, 3, 0, 3, 3, "s" }, { 6, 0, 0, 3, 26, "m" }, { 9, 2, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "disappearing_tile", Params = { Phase = 1.0 }, Coins = { 2, 4, 6 }, Steps = {
		{ 10, 3, 0, 3, 3, "m" }, { 11, 2, 4, 3, 3, "m" }, { 10, 3, -4, 3, 3, "m" }, { 11, 2, 4, 3, 3, "m" }, { 10, 3, -4, 3, 3, "m" }, { 11, 2, 0, 3, 3, "m" }, { 9, 2, 0, 6, 6, "s" } } },
	{ Tower = 3, Mechanic = "rotating_platform", Params = { Speed = 150 }, Coins = { 2, 4, 6 }, Steps = {
		{ 10, 3, 0, 3, 3, "s" }, { 9, 0, 0, 2, 20, "m" }, { 9, 1, 0, 2, 20, "m" }, { 10, 2, 0, 3, 3, "s" }, { 9, 0, 0, 2, 20, "m" }, { 9, 1, 0, 2, 20, "m" }, { 9, 2, 0, 6, 6, "s" } } },
}

-- Boss precision run: 3 narrow beams, 2 rotating platforms, 1 disappearing platform. No checkpoints.
-- kinds: "beam" narrow beam, "rot" rotating platform, "tile" disappearing platform (touching it opens the jaw)
local BOSS_STEPS = {
	{ 8, 2, 0, 1, 18, "beam" }, { 8, 2, 3, 1, 18, "beam" }, { 9, 2, -3, 2, 18, "rot" },
	{ 9, 1, 0, 2, 18, "rot" }, { 9, 2, 0, 1, 18, "beam" }, { 9, 2, 0, 3, 3, "tile" },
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
		local h = (kind == "wall") and (rise + 2) or 1
		last = place(last, F, gap, rise, side, w, l, h)
		table.insert(level.PlatformPositions, last.Center)
		table.insert(level.Platforms, { Pos = last.Center, Size = last.Size, Kind = kind, Index = n, Dir = F })
		if table.find(def.Coins, n) then
			table.insert(level.CoinPositions, Vector3.new(last.Center.X, last.Top + 3, last.Center.Z))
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
