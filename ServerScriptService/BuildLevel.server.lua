-- BuildLevel (Script) -> put in ServerScriptService
-- On server start, creates anything missing so the first F5 is playable with zero building:
--   Workspace: Checkpoints, KillBricks, Coins folders, ChipmasterSpot, and a test course
--   ServerStorage: Companions folder
-- Idempotent: anything that already exists is left alone. The test course is built only
-- when the Checkpoints folder is empty, so it never overwrites a course you built.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local function ensureFolder(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing, false
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder, true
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

local checkpoints = ensureFolder(Workspace, "Checkpoints")
local killBricks = ensureFolder(Workspace, "KillBricks")
local coins = ensureFolder(Workspace, "Coins")
ensureFolder(ServerStorage, "Companions")

-- Course layout (runs along +Z from the origin, climbing to the mouth)
local SPACING = 14   -- studs between platform centres
local RISE = 3       -- each platform is this much higher than the last
local LAST_TOP = 2 + RISE * 6 -- 20: matches the bottom of The Chipmaster's mouth

if #checkpoints:GetChildren() == 0 then
	local course = ensureFolder(Workspace, "TestCourse")

	-- Checkpoint 1: start pad
	part({ Name = "1", Size = Vector3.new(12, 2, 12), Position = Vector3.new(0, 1, 0),
		BrickColor = BrickColor.new("Bright blue"), Parent = checkpoints })

	-- 6 platforms
	local tops = {}
	for i = 1, 6 do
		local top = 2 + RISE * i
		tops[i] = top
		part({ Name = "Platform" .. i, Size = Vector3.new(10, 2, 10),
			Position = Vector3.new(0, top - 1, SPACING * i),
			BrickColor = BrickColor.new("Medium stone grey"), Parent = course })
	end

	-- Checkpoint 2: pad on top of platform 3
	part({ Name = "2", Size = Vector3.new(10, 0.4, 10),
		Position = Vector3.new(0, tops[3] + 0.2, SPACING * 3),
		BrickColor = BrickColor.new("Bright blue"), Parent = checkpoints })

	-- Lava floor under platforms 3 and 4
	part({ Name = "Lava", Size = Vector3.new(30, 1, 28),
		Position = Vector3.new(0, 0.5, SPACING * 3.5),
		BrickColor = BrickColor.new("Really red"), Material = Enum.Material.Neon, Parent = killBricks })

	-- 5 coins floating above platforms 1, 2, 4, 5, 6
	for _, i in ipairs({ 1, 2, 4, 5, 6 }) do
		part({ Name = "Coin" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3, 3),
			CFrame = CFrame.new(0, tops[i] + 3, SPACING * i) * CFrame.Angles(0, 0, math.rad(90)),
			BrickColor = BrickColor.new("New Yeller"), Material = Enum.Material.Neon,
			CanCollide = false, Parent = coins })
	end
end

-- ChipmasterSpot: his jaw front sits 4 studs past the last platform, mouth floor level with it.
-- Default rotation already faces the course (his face points to -Z, back toward the start).
if not Workspace:FindFirstChild("ChipmasterSpot") then
	local lastEdge = SPACING * 6 + 5
	part({ Name = "ChipmasterSpot", Size = Vector3.new(4, 1, 4),
		CFrame = CFrame.new(0, LAST_TOP - 20, lastEdge + 4 + 20),
		Transparency = 1, CanCollide = false, Parent = Workspace })
end
