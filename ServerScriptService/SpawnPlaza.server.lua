-- SpawnPlaza (Script) -> put in ServerScriptService
-- The entrance to the Chipmaster's facility, built around the Tower 1 start pad:
--   * a raised concrete plaza behind and beside the pad (decor: the pad keeps its glass rails,
--     so players still start facing the climb and can't wander off)
--   * an entrance arch over the path into Level 1 with the title on it
--   * the 5 companions on plinths ("meet the squad"), static statues
--   * the Beacon tower model (ServerStorage.Models.beacon_tower) as a landmark at the back
-- Orange/cyan accents only (red neon means lethal). Every piece checks the course first and is
-- skipped if it would overlap a level, so it can never block a path. Visual only: no collision
-- except the plaza floor, which players can't reach from the pad anyway.
-- UNTESTED until someone plays it.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ORANGE = Color3.fromRGB(255, 150, 0)
local CYAN = Color3.fromRGB(0, 210, 255)
local CONCRETE = Color3.fromRGB(46, 48, 56)
local STEEL = Color3.fromRGB(70, 74, 84)

local checkpoints = Workspace:WaitForChild("Checkpoints", 30)
local pad = checkpoints and checkpoints:WaitForChild("1", 30)
local course = Workspace:WaitForChild("Course", 30)
if not pad or not course or Workspace:FindFirstChild("SpawnPlaza") then return end

local plaza = Instance.new("Model")
plaza.Name = "SpawnPlaza"

local TOP = pad.Position.Y + pad.Size.Y / 2 -- walking height of the start pad
local C = pad.Position

-- anything already built that the plaza must stay clear of (pad 1 itself excluded)
local avoid = { course }
for _, name in ipairs({ "Coins" }) do
	local f = Workspace:FindFirstChild(name)
	if f then table.insert(avoid, f) end
end
for _, cp in ipairs(checkpoints:GetChildren()) do
	if cp ~= pad then table.insert(avoid, cp) end
end
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = avoid
local function clear(cf, size)
	return #Workspace:GetPartBoundsInBox(cf, size + Vector3.new(2, 2, 2), overlap) == 0
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored, p.TopSurface, p.BottomSurface, p.CastShadow = true, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, false
	for k, v in pairs(props) do p[k] = v end
	p.Parent = p.Parent or plaza
	return p
end
local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness or 1.5, false
	l.Parent = p
end
local function sign(p, face, lines, size)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0
	g.Parent = p
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment, list.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	list.Parent = g
	for _, ln in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Size = 1, UDim2.fromScale(1, ln.h)
		t.Text, t.Font, t.TextScaled = ln.text, Enum.Font.GothamBlack, true
		t.TextColor3, t.TextStrokeTransparency, t.TextStrokeColor3 = ln.color, 0.4, Color3.new(0, 0, 0)
		t.Parent = g
	end
	return g
end

-- 1) plaza deck: 8x8 tiles behind (-Z) and beside the pad, each checked against the course
local TILE, DEPTH = 8, 4
local built = 0
for gx = -5, 4 do
	for gz = -7, 0 do
		local cx, cz = C.X + (gx + 0.5) * TILE, C.Z + (gz + 0.5) * TILE
		local onPad = math.abs(cx - C.X) < pad.Size.X / 2 + TILE / 2 and cz > C.Z - pad.Size.Z / 2 - TILE / 2
		if not onPad then
			local cf = CFrame.new(cx, TOP - DEPTH / 2 - 0.05, cz) -- a hair under the pad top
			local size = Vector3.new(TILE, DEPTH, TILE)
			if clear(cf, size) then
				part({ Name = "Deck", Size = size, CFrame = cf, Color = CONCRETE, Material = Enum.Material.Concrete })
				built += 1
			end
		end
	end
end
-- glowing inlay: an orange ring and a cyan line pointing at the pad (decor, no collision)
for _, s in ipairs({
	{ Vector3.new(60, 0.2, 0.6), Vector3.new(0, 0, -50), ORANGE },
	{ Vector3.new(0.6, 0.2, 44), Vector3.new(-30, 0, -28), ORANGE },
	{ Vector3.new(0.6, 0.2, 44), Vector3.new(30, 0, -28), ORANGE },
	{ Vector3.new(1, 0.2, 38), Vector3.new(0, 0, -27), CYAN },
}) do
	local cf = CFrame.new(C.X + s[2].X, TOP - 0.03, C.Z + s[2].Z)
	if clear(cf, s[1]) then
		part({ Name = "Inlay", Size = s[1], CFrame = cf, Color = s[3], Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
	end
end

-- 2) entrance arch over the start of Level 1 (+Z edge of the pad)
local ARCH_Z, HALF, H = C.Z + pad.Size.Z / 2 - 1, 11, 18
local pillarSize = Vector3.new(3, H, 3)
local lp = CFrame.new(C.X - HALF, TOP + H / 2, ARCH_Z)
local rp = CFrame.new(C.X + HALF, TOP + H / 2, ARCH_Z)
local beamCF, beamSize = CFrame.new(C.X, TOP + H + 2, ARCH_Z), Vector3.new(2 * HALF + 3, 4, 3)
if clear(lp, pillarSize) and clear(rp, pillarSize) and clear(beamCF, beamSize) then
	for _, cf in ipairs({ lp, rp }) do
		part({ Name = "ArchPillar", Size = pillarSize, CFrame = cf, Color = STEEL, Material = Enum.Material.DiamondPlate, CanCollide = false })
		part({ Name = "ArchTrim", Size = Vector3.new(0.4, H - 2, 3.2), CFrame = cf, Color = ORANGE, Material = Enum.Material.Neon,
			CanCollide = false, CanTouch = false })
	end
	local beam = part({ Name = "ArchBeam", Size = beamSize, CFrame = beamCF, Color = STEEL, Material = Enum.Material.Metal, CanCollide = false })
	part({ Name = "ArchGlow", Size = Vector3.new(beamSize.X, 0.4, 3.2), CFrame = beamCF * CFrame.new(0, -2.1, 0),
		Color = CYAN, Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
	local lines = {
		{ text = "CHIPMASTER OBBY", h = 0.55, color = ORANGE },
		{ text = "18 LEVELS  •  3 TOWERS  •  1 BOSS", h = 0.4, color = Color3.new(1, 1, 1) },
	}
	sign(beam, Enum.NormalId.Front, lines) -- Front = -Z, toward the pad: what players at spawn read
	sign(beam, Enum.NormalId.Back, { { text = "GOOD LUCK, CLIMBER", h = 0.5, color = CYAN } })
	light(beam, ORANGE, 24, 2)
end

-- 3) meet the squad: the 5 companions on plinths in an arc behind the pad, facing it
local names = {}
do
	local ok, Story = pcall(function() return require(ReplicatedStorage:WaitForChild("Story", 10)) end)
	if ok and type(Story) == "table" and type(Story.Companions) == "table" then
		for i, c in ipairs(Story.Companions) do names[i] = c.Name end
	end
end
local templates = ServerStorage:WaitForChild("Companions", 20)
if templates then
	local t0 = os.clock()
	while #templates:GetChildren() < 5 and os.clock() - t0 < 20 do task.wait(0.5) end -- Companions generates them
	local R = 22
	local centre = Vector3.new(C.X, TOP, C.Z - 10)
	for i = 1, 5 do
		local template = templates:FindFirstChild(tostring(i))
		local ang = math.rad(-60 + (i - 1) * 30)
		local base = Vector3.new(centre.X + R * math.sin(ang), TOP, centre.Z - R * math.cos(ang))
		local plinthCF = CFrame.new(base + Vector3.new(0, 1, 0))
		if template and clear(plinthCF, Vector3.new(5, 8, 5)) then
			local plinth = part({ Name = "Plinth", Size = Vector3.new(4, 2, 4), CFrame = plinthCF, Color = STEEL, Material = Enum.Material.Metal })
			part({ Name = "PlinthGlow", Size = Vector3.new(4.2, 0.3, 4.2), CFrame = plinthCF * CFrame.new(0, 0.9, 0),
				Color = (i % 2 == 1) and ORANGE or CYAN, Material = Enum.Material.Neon, CanCollide = false, CanTouch = false })
			light(plinth, (i % 2 == 1) and ORANGE or CYAN, 10, 1)
			template.Archivable = true
			local statue = template:Clone()
			statue.Name = "Showcase_" .. (names[i] or tostring(i))
			local hum = statue:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayName = names[i] or ""
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
			end
			for _, d in ipairs(statue:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false end
				if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
			end
			local _, size = statue:GetBoundingBox()
			local feet = base + Vector3.new(0, 2 + size.Y / 2, 0)
			statue:PivotTo(CFrame.lookAt(feet, Vector3.new(C.X, feet.Y, C.Z)))
			statue.Parent = plaza
		end
	end
	local boardCF = CFrame.new(C.X, TOP + 9, C.Z - 36) -- Back face (+Z) looks at the pad
	if clear(boardCF, Vector3.new(26, 6, 1)) then
		local board = part({ Name = "SquadBoard", Size = Vector3.new(26, 6, 1), CFrame = boardCF, Color = STEEL, Material = Enum.Material.Metal, CanCollide = false })
		sign(board, Enum.NormalId.Back, { { text = "MEET THE SQUAD", h = 0.6, color = CYAN },
			{ text = "Find them waiting at the top of each tower", h = 0.3, color = Color3.new(1, 1, 1) } })
		light(board, CYAN, 16, 1)
	end
end

-- 4) the Beacon tower: landmark at a back corner (first corner that's clear of the course)
local models = ServerStorage:FindFirstChild("Models")
local beacon = models and models:FindFirstChild("beacon_tower")
if beacon then
	for _, corner in ipairs({ Vector3.new(-34, 0, -46), Vector3.new(34, 0, -46), Vector3.new(-40, 0, -20), Vector3.new(40, 0, -20) }) do
		local foot = Vector3.new(C.X + corner.X, TOP, C.Z + corner.Z)
		local cf = CFrame.new(foot + Vector3.new(0, 30, 0))
		if clear(cf, Vector3.new(22, 60, 22)) then
			local tower = beacon:Clone()
			tower.Name = "BeaconLandmark"
			for _, d in ipairs(tower:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CastShadow = true, false, false, false end
			end
			tower:PivotTo(CFrame.new(foot))
			local lens = tower:FindFirstChild("Beacon_Lens", true)
			if lens then light(lens, Color3.fromRGB(255, 220, 120), 60, 3) end
			tower.Parent = plaza
			break
		end
	end
end

-- soft industrial lights around the plaza
for _, o in ipairs({ Vector3.new(-24, 6, -20), Vector3.new(24, 6, -20), Vector3.new(0, 10, -44) }) do
	local cf = CFrame.new(C.X + o.X, TOP + o.Y, C.Z + o.Z)
	if clear(cf, Vector3.new(1, 1, 1)) then
		local p = part({ Name = "Lamp", Size = Vector3.new(1, 1, 1), CFrame = cf, Transparency = 1, CanCollide = false, CanTouch = false })
		light(p, (o.X == 0) and CYAN or ORANGE, 40, 1.2)
	end
end

plaza.Parent = Workspace
print(("[SpawnPlaza] built: %d deck tiles"):format(built))
