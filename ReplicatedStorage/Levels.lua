-- Levels (ModuleScript) -> put in ReplicatedStorage
-- Floor 1: 3 themed sections x 6 levels = 18 levels, then the Chipmaster boss run.
-- Each level is a COMBINATION of modules from ReplicatedStorage.ObstacleLibrary.
-- No hand-placed parts: this file lists module names + params; layout is computed below from
-- each module's Footprint, and BuildLevel calls Library[Name].BuildFunction(params).
--
-- Rules (checked when this list was generated):
--   * Level 1: 3 obstacles, all tier 1, TeachSafe. Each level adds exactly 1 (level 18 = 20).
--   * No module 3 times in a row. Each level uses AT MOST 3 categories and leaves out at least
--     one category the previous level used.
--   * Highest DifficultyTier per level follows the curve
--       Section 1: 1,1,2,1,3,3   Section 2: 2,3,3,3,4,4   Section 3: 4,4,5,4,5,5
--     (the requested curve with a 1-tier breather dip at each section's level 4).
--   * Pendulums (Section 3): pendulum_chain debuts in TeachSafe level 15, pendulum_crescendo in 16,
--     pendulum_drift in 18 (the hardest read). Crescendo/drift have no teach mode.
--   * A module's first appearance is in a TeachSafe level (wide, slow, hazards send you back
--     to the level start instead of killing).
--   * Gaps: flat/up to +2 <= 7 studs, +3 <= 6 studs (maxGap below + module internals).
-- CheckpointPositions = obstacle numbers AFTER which a checkpoint pad is built
-- (every level also starts on one). Levels 1-5: start only; 6-11: middle; 12-18: thirds.

local storyModule = script.Parent:FindFirstChild("Story")
local Story = storyModule and require(storyModule) or {}
local towerStory = Story.Towers or {}
local Lib = require(script.Parent:WaitForChild("ObstacleLibrary"))

local TOWER_COLORS = {
	Color3.fromRGB(0, 140, 255),  -- Section 1 (Factory): blue
	Color3.fromRGB(160, 60, 255), -- Section 2 (Server Room): purple
	Color3.fromRGB(255, 120, 30), -- Section 3 (Core): hot orange (pure red is reserved for hazards)
}
local BOSS_DARK = Color3.fromRGB(20, 20, 25)
local BOSS_NEON = Color3.fromRGB(118, 255, 3)
local PER_TOWER = 6

local DEFS = {
	{ Level = 1, Tower = 1, Theme = "Factory", TeachSafe = true,
		Obstacles = {
			{ Name = "conveyor", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "ladder", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "jump_pad", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = {  } },
	{ Level = 2, Tower = 1, Theme = "Factory", TeachSafe = true,
		Obstacles = {
			{ Name = "button", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "jump_pad", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "button", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "conveyor", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = {  } },
	{ Level = 3, Tower = 1, Theme = "Factory", TeachSafe = true,
		Obstacles = {
			{ Name = "vanishing_tile", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "jump_pad", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "vanishing_tile", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = {  } },
	{ Level = 4, Tower = 1, Theme = "Factory", TeachSafe = false,
		Obstacles = {
			{ Name = "conveyor", Params = { Width = 8.9, Timing = 1.05, Gap = 3, Direction = 1 } },
			{ Name = "button", Params = { Width = 8.9, Timing = 1.05, Gap = 3 } },
			{ Name = "conveyor", Params = { Width = 8.9, Timing = 1.05, Gap = 3, Direction = 1 } },
			{ Name = "jump_pad", Params = { Width = 8.9, Timing = 1.05, Gap = 3 } },
			{ Name = "ladder", Params = { Width = 8.9, Timing = 1.05, Gap = 3 } },
			{ Name = "button", Params = { Width = 8.9, Timing = 1.05, Gap = 3 } }
		},
		CheckpointPositions = {  } },
	{ Level = 5, Tower = 1, Theme = "Factory", TeachSafe = true,
		Obstacles = {
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "wraparound", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "jump_pad", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "vanishing_tile", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = {  } },
	{ Level = 6, Tower = 1, Theme = "Factory", TeachSafe = true,
		Obstacles = {
			{ Name = "beat_block", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "thin_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "shoving_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "ladder", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "beat_block", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "shoving_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "thin_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 4 } },
	{ Level = 7, Tower = 2, Theme = "Server Room", TeachSafe = true,
		Obstacles = {
			{ Name = "speed_booster", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "speed_booster", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "thin_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "wraparound", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "button", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "jump_pad", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "ladder", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 4 } },
	{ Level = 8, Tower = 2, Theme = "Server Room", TeachSafe = true,
		Obstacles = {
			{ Name = "slippery_part", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "transparent_pathway", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "ladder", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "shoving_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slippery_part", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "transparent_pathway", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "thin_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 5 } },
	{ Level = 9, Tower = 2, Theme = "Server Room", TeachSafe = false,
		Obstacles = {
			{ Name = "truss_flick", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "beat_block", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "falling_platform", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "shoving_platform", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "slippery_part", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "truss_flick", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "slide", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "vanishing_tile", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "wraparound", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } },
			{ Name = "conveyor", Params = { Width = 7.2, Timing = 0.8, Gap = 4, Direction = -1 } },
			{ Name = "beat_block", Params = { Width = 7.2, Timing = 0.8, Gap = 4 } }
		},
		CheckpointPositions = { 5 } },
	{ Level = 10, Tower = 2, Theme = "Server Room", TeachSafe = false,
		Obstacles = {
			{ Name = "transparent_pathway", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "falling_platform", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "transparent_pathway", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "truss_flick", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "slide", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "thin_platform", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "vanishing_tile", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "wraparound", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "ladder", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "beat_block", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "falling_platform", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } },
			{ Name = "transparent_pathway", Params = { Width = 6.8, Timing = 0.75, Gap = 5 } }
		},
		CheckpointPositions = { 6 } },
	{ Level = 11, Tower = 2, Theme = "Server Room", TeachSafe = true,
		Obstacles = {
			{ Name = "laser_sweep", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "head_hitter", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "beat_block", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "vanishing_tile", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "wraparound", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "head_hitter", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "laser_sweep", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "beat_block", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 6 } },
	{ Level = 12, Tower = 2, Theme = "Server Room", TeachSafe = true,
		Obstacles = {
			{ Name = "rotating_ring", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "rotating_ring", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "shoving_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slippery_part", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "wraparound", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "conveyor", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "head_hitter", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "laser_sweep", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "rotating_ring", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "shoving_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slippery_part", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 5, 9 } },
	{ Level = 13, Tower = 3, Theme = "Core", TeachSafe = false,
		Obstacles = {
			{ Name = "rotating_ring", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "beat_block", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "falling_platform", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "shoving_platform", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "slippery_part", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "truss_flick", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "slide", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "vanishing_tile", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "wraparound", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "conveyor", Params = { Width = 5.8, Timing = 0.6, Gap = 5, Direction = -1 } },
			{ Name = "head_hitter", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "rotating_ring", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "beat_block", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "falling_platform", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } },
			{ Name = "shoving_platform", Params = { Width = 5.8, Timing = 0.6, Gap = 5 } }
		},
		CheckpointPositions = { 5, 10 } },
	{ Level = 14, Tower = 3, Theme = "Core", TeachSafe = false,
		Obstacles = {
			{ Name = "head_hitter", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "slippery_part", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "truss_flick", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "slide", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "speed_booster", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "wraparound", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "button", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "conveyor", Params = { Width = 5.5, Timing = 0.55, Gap = 5, Direction = -1 } },
			{ Name = "jump_pad", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "head_hitter", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "rotating_ring", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "shoving_platform", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "slippery_part", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "truss_flick", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "slide", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } },
			{ Name = "speed_booster", Params = { Width = 5.5, Timing = 0.55, Gap = 5 } }
		},
		CheckpointPositions = { 5, 11 } },
	{ Level = 15, Tower = 3, Theme = "Core", TeachSafe = true,
		Obstacles = {
			{ Name = "spinning_bar", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "pendulum_chain", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "beat_block", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "wraparound", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "pendulum_chain", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "spinning_bar", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "head_hitter", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "laser_sweep", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "falling_platform", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "vanishing_tile", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "pendulum_chain", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "truss_flick", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "killbrick_wall", Params = { Width = 10, Timing = 1.5, Gap = 3 } },
			{ Name = "slide", Params = { Width = 10, Timing = 1.5, Gap = 3 } }
		},
		CheckpointPositions = { 6, 11 } },
	{ Level = 16, Tower = 3, Theme = "Core", TeachSafe = false,
		Obstacles = {
			{ Name = "head_hitter", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "truss_flick", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "slide", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "thin_platform", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "wraparound", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "pendulum_crescendo", Params = { Width = 4.8, Timing = 0.45, Gap = 6, Direction = -1 } },
			{ Name = "ladder", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "head_hitter", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "pendulum_chain", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "beat_block", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "pendulum_crescendo", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "transparent_pathway", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "truss_flick", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "slide", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "thin_platform", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "wraparound", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } },
			{ Name = "falling_platform", Params = { Width = 4.8, Timing = 0.45, Gap = 6, Direction = 1 } },
			{ Name = "ladder", Params = { Width = 4.8, Timing = 0.45, Gap = 6 } }
		},
		CheckpointPositions = { 6, 12 } },
	{ Level = 17, Tower = 3, Theme = "Core", TeachSafe = false,
		Obstacles = {
			{ Name = "spinning_bar", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "jump_pad", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "spinning_bar", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "laser_sweep", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "pendulum_crescendo", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "pendulum_chain", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "killbrick_wall", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "speed_booster", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "vanishing_tile", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "button", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "jump_pad", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "spinning_bar", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "laser_sweep", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "pendulum_crescendo", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "falling_platform", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "killbrick_wall", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "speed_booster", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "vanishing_tile", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } },
			{ Name = "button", Params = { Width = 4.4, Timing = 0.4, Gap = 6 } }
		},
		CheckpointPositions = { 6, 13 } },
	{ Level = 18, Tower = 3, Theme = "Core", TeachSafe = false,
		Obstacles = {
			{ Name = "spinning_bar", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "wraparound", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "pendulum_drift", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "spinning_bar", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "head_hitter", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "laser_sweep", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "falling_platform", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "truss_flick", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "killbrick_wall", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "slide", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "pendulum_drift", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "wraparound", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "beat_block", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "spinning_bar", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "head_hitter", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "laser_sweep", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "vanishing_tile", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "truss_flick", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "killbrick_wall", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } },
			{ Name = "slide", Params = { Width = 4.1, Timing = 0.4, Gap = 6 } }
		},
		CheckpointPositions = { 7, 13 } },
}

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
-- Boss precision run: 3 narrow beams, 2 rotating platforms, 1 disappearing platform. No checkpoints.
local BOSS_STEPS = {
	-- widths +1 stud for touch thumbsticks
	{ 8, 2, 0, 2, 18, "beam" }, { 8, 2, 3, 2, 18, "beam" }, { 9, 2, -3, 3, 18, "rot" },
	{ 9, 1, 0, 3, 18, "rot" }, { 9, 2, 0, 2, 18, "beam" }, { 9, 2, 0, 4, 4, "tile" },
}
local BOSS_PARAMS = { RotSpeed = 110 }

local PAD = 14
local DIRS = { Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0) }
local G, WALK = 196.2, 16
local V0 = math.sqrt(2 * G * 7.2)

local function rightOf(F) return Vector3.new(F.Z, 0, -F.X) end
local function extentAlong(size, F) return math.abs(F.X) * size.X / 2 + math.abs(F.Z) * size.Z / 2 end

-- jump physics minus 1 stud, then the hard caps (+0..2: 7, +3: 6)
local function maxGap(rise)
	local disc = V0 * V0 - 2 * G * math.max(rise, 0)
	if disc <= 0 then return 0 end
	local physics = math.floor(WALK * (V0 + math.sqrt(disc)) / G - 1)
	if rise <= 2 then return math.min(physics, 7) end
	if rise <= 3 then return math.min(physics, 6) end
	return physics
end

-- box placed after `last` (center/size/top) heading F
local function place(last, F, gap, rise, side, w, l, h)
	h = h or 1
	gap = math.min(gap, maxGap(rise))
	local top = last.Top + rise
	local size = (F.Z ~= 0) and Vector3.new(w, h, l) or Vector3.new(l, h, w)
	local flat = Vector3.new(last.Center.X, 0, last.Center.Z) + F * (extentAlong(last.Size, F) + gap + l / 2) + rightOf(F) * side
	return { Center = Vector3.new(flat.X, top - h / 2, flat.Z), Size = size, Top = top, Dir = F }
end

local Levels = {}
local start = { Center = Vector3.new(0, 10, 0), Size = Vector3.new(PAD, 1, PAD), Top = 10.5 }
local last = start
local towerPads = { start.Center }
local checkpointList = {}
local towerPadCP = {}
local currentCP
local function addCheckpoint(pos, tower, level)
	currentCP = { Pos = pos, Tower = tower, Level = level, DeathY = pos.Y - 12 }
	table.insert(checkpointList, currentCP)
	return #checkpointList
end
local function lowPoint(y) -- the fall-reset height follows the lowest point since the last checkpoint
	if currentCP then currentCP.DeathY = math.min(currentCP.DeathY, y - 12) end
end
towerPadCP[1] = addCheckpoint(Vector3.new(0, start.Top, 0), 1, 1)

local missing = {}
for g, def in ipairs(DEFS) do
	local tower = def.Tower
	local levelIndex = (g - 1) % PER_TOWER + 1
	local F = DIRS[(g - 1) % 4 + 1]

	if levelIndex == 1 and tower > 1 then
		last = place(last, last.Dir or F, 6, 2, 0, PAD, PAD)
		last.Size = Vector3.new(PAD, 1, PAD)
		table.insert(towerPads, last.Center)
		towerPadCP[tower] = addCheckpoint(Vector3.new(last.Center.X, last.Top, last.Center.Z), tower, g)
	end

	local theme = TOWER_COLORS[tower]
	local floorColor = theme:Lerp(Color3.new(0, 0, 0), 0.35)
	local level = {
		TowerIndex = tower, LevelIndex = levelIndex, Theme = theme, ThemeName = def.Theme,
		TeachSafe = def.TeachSafe, ObstacleCount = #def.Obstacles, Obstacles = def.Obstacles,
		CheckpointPositions = def.CheckpointPositions,
		Elements = {}, PlatformPositions = {}, Platforms = {}, CoinPositions = {},
		Safe = false, Params = {},
		CheckpointPos = (levelIndex == 1) and towerPads[tower] or nil,
		StoryBeat = (levelIndex == 1) and (towerStory[tower] or "") or "",
	}

	-- level start: checkpoint pad
	local padBox = place(last, F, 3, 1, 0, 10, 10)
	local farPoint = Vector3.new(padBox.Center.X, padBox.Top, padBox.Center.Z) + F * 5
	local startCF = CFrame.new(padBox.Center.X, padBox.Top + 3, padBox.Center.Z)
	level.StartPos = startCF.Position
	level.DeathY = math.max(padBox.Top - 12, 5)
	local cp = addCheckpoint(Vector3.new(padBox.Center.X, padBox.Top, padBox.Center.Z), tower, g)
	local function originAt(p) return CFrame.lookAt(p, p + F) end
	table.insert(level.Elements, { Name = "checkpoint", Params = { Origin = originAt(farPoint - F * 10), CP = cp, Color = floorColor, Level = g } })
	table.insert(level.Platforms, { Pos = padBox.Center, Size = padBox.Size, Dir = F, Top = padBox.Top })
	table.insert(level.PlatformPositions, padBox.Center)
	local top, exitWidth = padBox.Top, 10

	local n = #def.Obstacles
	local coinAt = { math.max(1, math.floor(n * 0.3)), math.max(1, math.floor(n * 0.55)), math.max(1, math.floor(n * 0.8)) }
	local coinOffsets = { { 0, 0 }, { 3, 0 }, { 0, 3 } }
	local cpAfter = {}
	for _, i in ipairs(def.CheckpointPositions or {}) do cpAfter[i] = true end

	for i, ob in ipairs(def.Obstacles) do
		local entry = Lib[ob.Name]
		if not entry then
			missing[ob.Name] = true
			level.Missing = level.Missing or {}
			table.insert(level.Missing, ob.Name)
			continue
		end
		local params = {}
		for k, v in pairs(ob.Params or {}) do params[k] = v end
		params.Safe = def.TeachSafe
		params.SafeReturn = startCF
		params.Color = floorColor
		params.Level = g
		local gap = math.min(params.Gap or 4, maxGap(0))
		local origin = farPoint + F * gap
		params.Origin = originAt(origin)
		local fp = entry.Footprint(params)
		lowPoint(top + (fp.MinRise or 0))
		table.insert(level.Elements, { Name = ob.Name, Params = params })
		table.insert(level.PlatformPositions, origin)
		farPoint = origin + F * fp.Length + Vector3.new(0, fp.Rise, 0)
		top += fp.Rise
		exitWidth = fp.ExitWidth or 6
		for k, idx in ipairs(coinAt) do
			if idx == i then
				local o = coinOffsets[k]
				table.insert(level.CoinPositions, farPoint - F * 3 + Vector3.new(0, 3 + o[2], 0) + rightOf(F) * o[1])
			end
		end
		if cpAfter[i] then -- mid-level checkpoint pad, 3 studs on and 1 up
			local cpOrigin = farPoint + F * 3 + Vector3.new(0, 1, 0)
			top += 1
			local idx = addCheckpoint(cpOrigin + F * 5, tower, g)
			table.insert(level.Elements, { Name = "checkpoint", Params = { Origin = originAt(cpOrigin), CP = idx, Color = floorColor, Level = g } })
			farPoint = cpOrigin + F * 10
			exitWidth = 10
		end
	end
	-- remember the level's last exit pad as a box for the next level's turn
	local center = farPoint - F * 3 - Vector3.new(0, 0.5, 0)
	last = { Center = center, Size = (F.Z ~= 0) and Vector3.new(exitWidth, 1, 6) or Vector3.new(6, 1, exitWidth), Top = top, Dir = F }
	level.TopAtEnd = top
	table.insert(Levels, level)
end
for name in pairs(missing) do
	warn("[Levels] Obstacle module missing from ObstacleLibrary: " .. name)
end

-- Boss arena: a dark pad, then the precision run heading +Z toward The Chipmaster's face
last = place(last, last.Dir, 6, 2, 0, PAD + 2, PAD + 2)
local bossPad = last
towerPadCP[4] = addCheckpoint(Vector3.new(bossPad.Center.X, bossPad.Top, bossPad.Center.Z), 4, #DEFS + 1)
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
local farEdge = last.Center.Z + last.Size.Z / 2
boss.SpotCFrame = CFrame.new(last.Center.X, last.Top - 20, farEdge + 4 + 20)

Levels.Boss = boss
Levels.TowerPads = towerPads
Levels.TowerCount = 3
Levels.LevelsPerTower = PER_TOWER
Levels.Checkpoints = checkpointList
Levels.TowerPadCP = towerPadCP
Levels.Definitions = DEFS
local total = 0
for _, level in ipairs(Levels) do
	total += #level.CoinPositions
end
Levels.StartCoin = { Block = Vector3.new(6, start.Top + 1, 0), Coin = Vector3.new(6, start.Top + 4.5, 0) }
total += 1
Levels.TotalCoins = total -- 54 in the levels + 1 starter coin

return Levels
