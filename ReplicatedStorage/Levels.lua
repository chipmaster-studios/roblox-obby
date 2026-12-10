-- Levels (ModuleScript) -> put in ReplicatedStorage
-- Ordered level definitions. BuildLevel.server.lua turns these into the course.
-- Each level: { Name, Theme, Difficulty, Platforms[], Obstacles[], CheckpointPos, CoinPositions[], StoryBeat }
-- Obstacle types: gap, lava, moving, spinner, kill, conveyor
--
-- To edit the course, change SPECS below: each entry is a level and its Seq is the
-- obstacles in order. The layout (positions, sizes, gaps) is computed from difficulty.

local storyModule = script.Parent:FindFirstChild("Story")
local Story = storyModule and require(storyModule) or { Beats = {} }

local SPECS = {
	{ "Neon Gate",             1,  { "plat", "plat", "plat" } },
	{ "Circuit Steps",         1,  { "plat", "gap", "plat" } },
	{ "Pixel Plaza",           2,  { "plat", "lava", "plat" } },
	{ "Data Docks",            2,  { "gap", "moving", "plat" } },
	{ "Static Alley",          3,  { "plat", "kill", "gap", "plat" } },
	{ "Voltage Yard",          3,  { "conveyor", "plat", "lava" } },
	{ "Hologram Heights",      4,  { "moving", "gap", "spinner" } },
	{ "Byte Bridge",           4,  { "plat", "kill", "moving", "gap" } },
	{ "Firewall Row",          5,  { "lava", "spinner", "plat", "gap" } },
	{ "Packet Rush",           5,  { "conveyor", "gap", "moving", "kill" } },
	{ "Glitch Gardens",        6,  { "spinner", "moving", "lava", "gap" } },
	{ "Overclock Tower",       6,  { "gap", "conveyor", "spinner", "plat" } },
	{ "Kernel Canyon",         7,  { "moving", "kill", "gap", "moving", "lava" } },
	{ "Cache Vault",           7,  { "spinner", "gap", "conveyor", "kill" } },
	{ "Silicon Spires",        8,  { "gap", "moving", "spinner", "gap", "lava" } },
	{ "Thermal Throttle",      8,  { "conveyor", "spinner", "moving", "kill", "gap" } },
	{ "Mainframe Run",         9,  { "spinner", "gap", "moving", "lava", "spinner" } },
	{ "Chipmaster's Doorstep", 10, { "gap", "moving", "spinner", "conveyor", "kill", "gap" } },
}

-- Footprint (width X, length Z) of each element type
local FOOTPRINT = {
	lava = Vector2.new(10, 18),
	moving = Vector2.new(8, 8),
	spinner = Vector2.new(16, 16),
	kill = Vector2.new(12, 16),
	conveyor = Vector2.new(10, 20),
}

local PAD = 12 -- checkpoint pad size

local Levels = {}
local padY, padZ = 1, 0 -- centre of level 1's checkpoint pad

for i, spec in ipairs(SPECS) do
	local name, d, seq = spec[1], spec[2], spec[3]
	local level = {
		Name = name,
		-- cyan → purple → pink; never red, so pads can't be mistaken for lava
		Theme = Color3.fromHSV(0.45 + (i - 1) / math.max(#SPECS - 1, 1) * 0.4, 0.75, 1),
		Difficulty = d,
		Platforms = {},
		Obstacles = {},
		CheckpointPos = Vector3.new(0, padY, padZ),
		CoinPositions = {},
		StoryBeat = Story.Beats[i] or "",
	}

	local cursor = padZ + PAD / 2 -- front edge of the last thing placed
	local top = padY + 0.5        -- top surface height of the last thing placed

	for n, kind in ipairs(seq) do
		local gap = 4 + d * 0.35
		if kind == "gap" then
			gap += 2.5
			table.insert(level.Obstacles, { Type = "gap", Width = gap })
		end
		local size = FOOTPRINT[kind]
		local w = size and size.X or math.max(5, 10 - d * 0.4)
		local l = size and size.Y or w
		top += 1
		local cz = cursor + gap + l / 2
		local platPos = Vector3.new(0, top - 0.5, cz)
		local platSize = Vector3.new(w, 1, l)

		if kind == "moving" then
			table.insert(level.Obstacles, { Type = "moving", Pos = platPos, Size = platSize, Range = 6, Period = math.max(1.6, 3 - d * 0.12) })
		elseif kind == "conveyor" then
			table.insert(level.Obstacles, { Type = "conveyor", Pos = platPos, Size = platSize, Speed = 6 + d * 0.6 })
		else
			table.insert(level.Platforms, { Pos = platPos, Size = platSize })
			if kind == "lava" then
				table.insert(level.Obstacles, { Type = "lava", Pos = Vector3.new(0, top + 0.2, cz), Size = Vector3.new(w, 0.4, 3) })
			elseif kind == "spinner" then
				table.insert(level.Obstacles, { Type = "spinner", Pos = Vector3.new(0, top + 1.5, cz), Size = Vector3.new(14, 1, 1), Speed = 60 + d * 12 })
			elseif kind == "kill" then
				table.insert(level.Obstacles, { Type = "kill", Pos = Vector3.new(0, top + 2, cz), Size = Vector3.new(4, 4, 4) })
			end
		end

		if n % 2 == 1 then
			table.insert(level.CoinPositions, Vector3.new(kind == "kill" and 4 or 0, top + 3, cz))
		end
		cursor = cz + l / 2
	end

	table.insert(Levels, level)

	-- next checkpoint pad
	padY = top + 1 - 0.5
	padZ = cursor + 5 + PAD / 2
end

-- Finish pad after the last level, and The Chipmaster's spot beyond it.
-- His mouth floor is 20 studs above the spot and his jaw front is 20 studs in front of it.
local finishTop = padY + 0.5
Levels.Finish = {
	PadPos = Vector3.new(0, padY, padZ),
	PadSize = Vector3.new(PAD, 1, PAD),
	SpotCFrame = CFrame.new(0, finishTop - 20, padZ + PAD / 2 + 4 + 20),
}
Levels.AbyssZ = { Min = PAD / 2 + 1, Max = padZ + 60 }

return Levels
