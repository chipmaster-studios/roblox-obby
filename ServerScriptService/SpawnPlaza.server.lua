-- SpawnPlaza (Script) -> put in ServerScriptService
-- The entrance to the Chipmaster's facility, built around the Tower 1 start pad. New players
-- spawn facing +Z (GameManager turns them), so the first camera view is, front to back:
--   amber chevrons on the pad -> the entrance arch with the title -> Level 1 beyond it,
--   with the 5 companions on plinths flanking the path and the Beacon tower behind.
-- Palette (60/30/10): dark concrete + steel base, cool cyan secondary (inlays, plinths, arch
-- underglow), warm amber accent ONLY on the title, arch trim and path chevrons.
-- Red is never used (red neon means lethal). Idle motion/pulse runs on each client
-- (PlazaFX.client.lua) using the FX attributes set here, so the server does no per-frame work.
-- Every piece is checked against the course and skipped if it would overlap a level, so it can
-- never block a path. Only the plaza deck collides (unreachable from the railed pad anyway).
-- UNTESTED until someone plays it.

local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AMBER = Color3.fromRGB(255, 150, 20) -- primary accent: title, path, arch trim
local CYAN = Color3.fromRGB(0, 190, 235) -- secondary: atmosphere
local CONCRETE = Color3.fromRGB(44, 46, 54) -- dominant base
local STEEL = Color3.fromRGB(62, 66, 76)
local WARM_WHITE = Color3.fromRGB(255, 232, 205)

local checkpoints = Workspace:WaitForChild("Checkpoints", 30)
local pad = checkpoints and checkpoints:WaitForChild("1", 30)
local course = Workspace:WaitForChild("Course", 30)
if not pad or not course or Workspace:FindFirstChild("SpawnPlaza") then return end

local plaza = Instance.new("Model")
plaza.Name = "SpawnPlaza"

local TOP = pad.Position.Y + pad.Size.Y / 2 -- walking height of the start pad
local C = pad.Position
local FWD = Vector3.new(0, 0, 1) -- Level 1 leaves the pad toward +Z

-- anything already built that the plaza must stay clear of (pad 1 itself excluded)
local avoid = { course }
local coins = Workspace:FindFirstChild("Coins")
if coins then table.insert(avoid, coins) end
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
	local fx = props.FX
	props.FX = nil
	for k, v in pairs(props) do p[k] = v end
	if fx then p:SetAttribute("FX", fx) end
	p.Parent = p.Parent or plaza
	return p
end
local function glow(props) -- decorative neon: never collides, never touches
	props.Material, props.CanCollide, props.CanTouch, props.CanQuery = Enum.Material.Neon, false, false, false
	return part(props)
end
local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness or 1.5, false
	l.Parent = p
	return l
end
local function sign(p, face, lines)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0
	g.Parent = p
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment, list.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	list.Parent = g
	for _, ln in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Size = 1, UDim2.fromScale(0.96, ln.h)
		t.Text, t.Font, t.TextScaled = ln.text, Enum.Font.GothamBlack, true
		t.TextColor3, t.TextStrokeTransparency, t.TextStrokeColor3 = ln.color, 0, Color3.fromRGB(10, 10, 14)
		t.Parent = g
	end
end

-- 1) plaza deck (dominant dark base): 8x8 tiles around the pad, each checked against the course
local TILE, DEPTH = 8, 4
local built = 0
for gx = -5, 4 do
	for gz = -6, 2 do
		local cx, cz = C.X + (gx + 0.5) * TILE, C.Z + (gz + 0.5) * TILE
		local onPad = math.abs(cx - C.X) < pad.Size.X / 2 + TILE / 2 and math.abs(cz - C.Z) < pad.Size.Z / 2 + TILE / 2
		local onPath = math.abs(cx - C.X) < 10 and cz > C.Z -- keep the corridor ahead of the pad open
		if not onPad and not onPath then
			local cf = CFrame.new(cx, TOP - DEPTH / 2 - 0.05, cz)
			local size = Vector3.new(TILE, DEPTH, TILE)
			if clear(cf, size) then
				part({ Name = "Deck", Size = size, CFrame = cf, Color = CONCRETE, Material = Enum.Material.Concrete })
				built += 1
			end
		end
	end
end
-- cool inlays (secondary): a ring framing the plaza, no warm colour here
for _, s in ipairs({
	{ Vector3.new(64, 0.2, 0.5), Vector3.new(0, 0, -44) },
	{ Vector3.new(0.5, 0.2, 52), Vector3.new(-34, 0, -18) },
	{ Vector3.new(0.5, 0.2, 52), Vector3.new(34, 0, -18) },
}) do
	local cf = CFrame.new(C.X + s[2].X, TOP - 0.03, C.Z + s[2].Z)
	if clear(cf, s[1]) then
		glow({ Name = "Inlay", Size = s[1], CFrame = cf, Color = CYAN, Transparency = 0.25 })
	end
end

-- 2) path cues (primary accent): 3 amber chevrons on the pad pointing at the arch. Thin, flush,
-- non-colliding, so they never change the jump. PlazaFX pulses them front-to-back.
for i = 1, 3 do
	local z = C.Z - 3 + (i - 1) * 3
	for _, side in ipairs({ -1, 1 }) do
		local cf = CFrame.new(C.X + side * 0.9, TOP + 0.03, z) * CFrame.Angles(0, side * math.rad(-45), 0)
		glow({ Name = "Chevron", Size = Vector3.new(0.6, 0.12, 2.8), CFrame = cf, Color = AMBER, FX = "chevron" .. i })
	end
end

-- 3) entrance arch over the start of Level 1: the single focal point of the first view
local ARCH_Z, HALF, H = C.Z + pad.Size.Z / 2 - 1, 11, 8 -- low enough that the title sits in the spawn camera's frame
local pillarSize = Vector3.new(3, H, 3)
local lp = CFrame.new(C.X - HALF, TOP + H / 2, ARCH_Z)
local rp = CFrame.new(C.X + HALF, TOP + H / 2, ARCH_Z)
local beamCF, beamSize = CFrame.new(C.X, TOP + H + 3, ARCH_Z), Vector3.new(2 * HALF + 3, 6, 2)
if clear(lp, pillarSize) and clear(rp, pillarSize) and clear(beamCF, beamSize) then
	for _, cf in ipairs({ lp, rp }) do
		part({ Name = "ArchPillar", Size = pillarSize, CFrame = cf, Color = STEEL, Material = Enum.Material.DiamondPlate, CanCollide = false })
		glow({ Name = "ArchTrim", Size = Vector3.new(3.2, H - 2, 0.3), CFrame = cf * CFrame.new(0, 0, -1.55), Color = AMBER, FX = "trim" })
	end
	-- near-black panel behind the title: maximum luminance contrast for the amber/white text
	local beam = part({ Name = "ArchBeam", Size = beamSize, CFrame = beamCF, Color = Color3.fromRGB(18, 19, 24),
		Material = Enum.Material.SmoothPlastic, CanCollide = false })
	glow({ Name = "ArchUnderglow", Size = Vector3.new(beamSize.X, 0.3, 2.2), CFrame = beamCF * CFrame.new(0, -3.15, 0), Color = CYAN })
	glow({ Name = "ArchTopline", Size = Vector3.new(beamSize.X, 0.3, 2.2), CFrame = beamCF * CFrame.new(0, 3.15, 0), Color = AMBER, FX = "trim" })
	sign(beam, Enum.NormalId.Front, { -- Front (-Z) faces the pad
		{ text = "CHIPMASTER OBBY", h = 0.5, color = AMBER },
		{ text = "18 LEVELS  •  3 TOWERS  •  1 BOSS THAT EATS YOU", h = 0.3, color = Color3.new(1, 1, 1) },
	})
	sign(beam, Enum.NormalId.Back, { { text = "GOOD LUCK, CLIMBER", h = 0.45, color = WARM_WHITE } })
	light(beam, AMBER, 20, 1)
end

-- 4) the squad: 5 companions on cyan plinths flanking the path, facing the spawn so their
-- faces are in the first view. Slots alternate left/right; any slot that touches the course
-- is skipped and the next one is used. PlazaFX gives each a slow sway/bob.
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
	local slots = {}
	for _, deg in ipairs({ 55, 80, 105, 130, 155 }) do -- angle from the path direction, both sides
		for _, side in ipairs({ -1, 1 }) do
			local a = math.rad(deg) * side
			table.insert(slots, Vector3.new(C.X + 17 * math.sin(a), TOP, C.Z + 17 * math.cos(a)))
		end
	end
	local nextSlot = 1
	for i = 1, 5 do
		local template = templates:FindFirstChild(tostring(i))
		while template and nextSlot <= #slots do
			local base = slots[nextSlot]
			nextSlot += 1
			local plinthCF = CFrame.new(base + Vector3.new(0, 1, 0))
			-- a pylon from 12 studs below the deck up to the plinth top, so it never floats
			local pylonCF, pylonSize = CFrame.new(base + Vector3.new(0, -5, 0)), Vector3.new(4, 14, 4)
			if clear(pylonCF * CFrame.new(0, 3, 0), Vector3.new(5, 20, 5)) then
				part({ Name = "Plinth", Size = pylonSize, CFrame = pylonCF, Color = STEEL, Material = Enum.Material.Metal })
				glow({ Name = "PlinthGlow", Size = Vector3.new(4.3, 0.3, 4.3), CFrame = plinthCF * CFrame.new(0, 0.9, 0), Color = CYAN, FX = "plinth" })
				template.Archivable = true
				local statue = template:Clone()
				statue.Name = "Showcase_" .. (names[i] or tostring(i))
				statue:SetAttribute("FX", "statue")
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
				statue:PivotTo(CFrame.lookAt(feet, Vector3.new(C.X, feet.Y, C.Z - 6))) -- look toward the spawn point
				local root = statue:FindFirstChild("HumanoidRootPart") or statue.PrimaryPart
				if root then light(root, WARM_WHITE, 8, 0.45) end -- soft key light: faces read in clips
				statue.Parent = plaza
				break
			end
		end
	end
end

-- 5) the Beacon tower: backdrop landmark, first corner clear of the course (front corners first
-- so it sits in the first view)
local models = ServerStorage:FindFirstChild("Models")
local beacon = models and models:FindFirstChild("beacon_tower")
if beacon then
	for _, corner in ipairs({ Vector3.new(-38, 0, 14), Vector3.new(38, 0, 14), Vector3.new(-34, 0, -40), Vector3.new(34, 0, -40) }) do
		local foot = Vector3.new(C.X + corner.X, TOP, C.Z + corner.Z)
		if clear(CFrame.new(foot + Vector3.new(0, 30, 0)), Vector3.new(22, 60, 22)) then
			local tower = beacon:Clone()
			tower.Name = "BeaconLandmark"
			for _, d in ipairs(tower:GetDescendants()) do
				if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CastShadow = true, false, false, false end
			end
			tower:PivotTo(CFrame.new(foot))
			local lens = tower:FindFirstChild("Beacon_Lens", true)
			if lens then
				lens:SetAttribute("FX", "lens")
				light(lens, Color3.fromRGB(255, 220, 120), 60, 3)
			end
			tower.Parent = plaza
			break
		end
	end
end

-- 6) cool fill lights at the plaza edges (medium overall brightness, no hot spots)
for _, o in ipairs({ Vector3.new(-26, 8, -16), Vector3.new(26, 8, -16), Vector3.new(0, 12, -38) }) do
	local cf = CFrame.new(C.X + o.X, TOP + o.Y, C.Z + o.Z)
	if clear(cf, Vector3.new(1, 1, 1)) then
		local p = part({ Name = "Lamp", Size = Vector3.new(1, 1, 1), CFrame = cf, Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false })
		light(p, CYAN, 36, 0.8)
	end
end

plaza.Parent = Workspace
print(("[SpawnPlaza] built: %d deck tiles, %d statues"):format(built, #(function()
	local t = {}
	for _, c in ipairs(plaza:GetChildren()) do if c:GetAttribute("FX") == "statue" then table.insert(t, c) end end
	return t
end)()))
