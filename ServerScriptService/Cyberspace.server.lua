-- Cyberspace (Script) -> put in ServerScriptService
-- A Tron-Legacy-style "bio-digital jazz" backdrop around both floors. BACKGROUND ONLY.
-- Builds ONCE at server start into Workspace.Cyberspace (a Persistent Model, so the distant
-- skyline survives StreamingEnabled). Re-running destroys and rebuilds it (idempotent).
--   1. Ground: restyles Workspace.Baseplate (near-black glossy, grid Texture removed; size and
--      CanCollide untouched) and lays a 64-stud grid of thin amber neon strips on it. A matching
--      dark slab + grid sits under Floor 2 (X 3700..4600, Z -300..650) at Y=-40, NOT collidable:
--      it is below every Floor 2 fall line, so a falling player is reset before reaching it.
--   2. Skyline: 2 rings x 24 dark towers (radius 1300..1900, 120..600 tall), vertical edges and
--      roof outline traced in neon, a few with a neon band.
--   3. Five static "light cycle trail" walls (Neon, 6 tall, Transparency 0.3) at radius 1000..1200.
-- Part count: about 700 (printed on build). Built in chunks of 200 parts with task.wait().
-- Colour rule: neon is ONLY amber/yellow-orange (G >= 140). No red, cyan or green, because red
-- neon means lethal in this game. Decor is anchored, CanCollide/CanTouch/CanQuery/CastShadow false.
-- Nothing is placed inside the course boxes (+40 stud pad); the check skips any part that would be.
-- Plain Parts only: no assets, decals or audio. Fixed Random seed, so the layout is deterministic.
-- UNTESTED until someone plays it.

local Workspace = game:GetService("Workspace")

local SEED = 20260
local EDGE = 1.5 -- thickness of skyline neon outlines (raise if too faint from far away)

local AMBER_DIM = Color3.fromRGB(255, 140, 0)
local AMBER = Color3.fromRGB(255, 170, 40)
local AMBER_BRIGHT = Color3.fromRGB(255, 200, 80)
local NEONS = { AMBER_DIM, AMBER, AMBER_BRIGHT }

local GROUND_COLOR = Color3.fromRGB(8, 10, 14)
local TOWER_COLOR = Color3.fromRGB(14, 16, 22)

-- course boxes, padded by 40 studs (min, max)
local PAD = 40
local function box(x0, x1, y0, y1, z0, z1)
	return {
		min = Vector3.new(x0 - PAD, y0 - PAD, z0 - PAD),
		max = Vector3.new(x1 + PAD, y1 + PAD, z1 + PAD),
	}
end
local BOXES = {
	box(-150, 490, 10, 540, -280, 250), -- Floor 1
	box(3830, 4470, 10, 360, -140, 480), -- Floor 2
}
local CENTER_1 = Vector3.new(170, 0, -15)
local CENTER_2 = Vector3.new(4150, 0, 170)

local old = Workspace:FindFirstChild("Cyberspace")
if old then old:Destroy() end

local root = Instance.new("Model")
root.Name = "Cyberspace"
root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
root.Parent = Workspace

local rng = Random.new(SEED)
local count, skipped = 0, 0
local buffer = {}

local function flush()
	for _, p in ipairs(buffer) do p.Parent = root end
	table.clear(buffer)
	task.wait()
end

local function hitsCourse(cf, size)
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2
	local hy = (math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z) / 2
	local hz = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2
	local p = cf.Position
	for _, b in ipairs(BOXES) do
		if p.X + hx > b.min.X and p.X - hx < b.max.X
			and p.Y + hy > b.min.Y and p.Y - hy < b.max.Y
			and p.Z + hz > b.min.Z and p.Z - hz < b.max.Z then
			return true
		end
	end
	return false
end

-- opts: Material, Color, Transparency, Reflectance, Collide (true only for the Floor 2 slab),
--       Ground (skip the course check; used for the flat ground pieces at Y <= 0.1)
local function part(cf, size, opts)
	if not opts.Ground and hitsCourse(cf, size) then
		skipped += 1
		return nil
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cf
	p.Material = opts.Material or Enum.Material.Neon
	p.Color = opts.Color or AMBER
	p.Transparency = opts.Transparency or 0
	p.Reflectance = opts.Reflectance or 0
	p.CanCollide = opts.Collide == true
	p.CanTouch = false
	p.CanQuery = opts.Collide == true -- the slab stays queryable so ground raycasts still hit it
	p.CastShadow = false
	count += 1
	buffer[#buffer + 1] = p
	if #buffer >= 200 then flush() end
	return p
end

local function neon(cf, size, color, transparency)
	return part(cf, size, { Material = Enum.Material.Neon, Color = color, Transparency = transparency })
end

---------------------------------------------------------------------------------------------
-- 1. Ground
---------------------------------------------------------------------------------------------
local base = Workspace:FindFirstChild("Baseplate")
if base and base:IsA("BasePart") then
	for _, c in ipairs(base:GetChildren()) do
		if c:IsA("Texture") or c:IsA("Decal") then c:Destroy() end
	end
	base.Color = GROUND_COLOR
	base.Material = Enum.Material.SmoothPlastic
	base.Reflectance = 0.15
end

local STEP = 64
local STRIP_H, STRIP_W = 0.15, 0.4

-- grid lines over a rectangle: x0..x1, z0..z1 (every 4th line brighter)
local function gridLines(x0, x1, z0, z1, y)
	y = y or 0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local lenX, lenZ = x1 - x0, z1 - z0
	local i = 0
	for z = z0, z1, STEP do -- lines running along X
		local col = (i % 4 == 0) and AMBER_BRIGHT or AMBER_DIM
		part(CFrame.new(cx, y + 0.06 - STRIP_H / 2, z), Vector3.new(lenX, STRIP_H, STRIP_W),
			{ Color = col, Ground = true })
		i += 1
	end
	i = 0
	for x = x0, x1, STEP do -- lines running along Z (0.01 higher so crossings don't z-fight)
		local col = (i % 4 == 0) and AMBER_BRIGHT or AMBER_DIM
		part(CFrame.new(x, y + 0.07 - STRIP_H / 2, cz), Vector3.new(STRIP_W, STRIP_H, lenZ),
			{ Color = col, Ground = true })
		i += 1
	end
end

gridLines(-1024, 1024, -1024, 1024)

-- Floor 2 ground slab + grid, top at Y=-40: below every Floor 2 fall line and not collidable,
-- so falling still resets you (a solid floor at Y=0 would catch players above the fall line)
local F2_GROUND_Y = -40
part(CFrame.new(4150, F2_GROUND_Y - 8, 175), Vector3.new(900, 16, 950), {
	Material = Enum.Material.SmoothPlastic,
	Color = GROUND_COLOR,
	Reflectance = 0.15,
	Ground = true,
})
gridLines(3700, 4596, -300, 596, F2_GROUND_Y)
flush()

---------------------------------------------------------------------------------------------
-- 2. Skyline rings
---------------------------------------------------------------------------------------------
local TOWERS_PER_RING = 24

local function tower(center, angle)
	local radius = rng:NextNumber(1300, 1900)
	local w = rng:NextNumber(40, 140)
	local d = rng:NextNumber(40, 140)
	local h = rng:NextNumber(120, 600)
	local yaw = rng:NextNumber(0, math.pi * 2)
	local col = NEONS[rng:NextInteger(1, #NEONS)]
	local bands = 0
	local roll = rng:NextNumber()
	if roll > 0.6 then bands = 1 end
	if roll > 0.85 then bands = 2 end

	local pos = Vector3.new(center.X + math.cos(angle) * radius, h / 2 - 20, center.Z + math.sin(angle) * radius)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	part(cf, Vector3.new(w, h, d), { Material = Enum.Material.SmoothPlastic, Color = TOWER_COLOR })

	-- four vertical edges
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			neon(cf * CFrame.new(sx * w / 2, 0, sz * d / 2), Vector3.new(EDGE, h, EDGE), col)
		end
	end
	-- roof outline
	local top = h / 2
	for _, sz in ipairs({ -1, 1 }) do
		neon(cf * CFrame.new(0, top, sz * d / 2), Vector3.new(w + EDGE, EDGE, EDGE), col)
	end
	for _, sx in ipairs({ -1, 1 }) do
		neon(cf * CFrame.new(sx * w / 2, top, 0), Vector3.new(EDGE, EDGE, d + EDGE), col)
	end
	-- horizontal bands (one slightly oversized neon box wraps all four sides)
	for _ = 1, bands do
		local by = rng:NextNumber(-h * 0.35, h * 0.35)
		neon(cf * CFrame.new(0, by, 0), Vector3.new(w + 0.4, 2, d + 0.4), AMBER)
	end
end

for _, center in ipairs({ CENTER_1, CENTER_2 }) do
	for i = 0, TOWERS_PER_RING - 1 do
		local angle = (i + rng:NextNumber(-0.3, 0.3)) / TOWERS_PER_RING * math.pi * 2
		tower(center, angle)
	end
	flush()
end

---------------------------------------------------------------------------------------------
-- 3. Light-cycle trail walls (static, L-shaped runs)
---------------------------------------------------------------------------------------------
local WALL_H, WALL_T = 6, 3
-- { centre, angle in degrees, radius, X direction (+1/-1), Z direction (+1/-1), length X, length Z }
local TRAILS = {
	{ CENTER_1, 20, 1100, -1, 1, 380, 300 },
	{ CENTER_1, 150, 1000, 1, -1, 320, 420 },
	{ CENTER_1, 260, 1200, -1, -1, 400, 260 },
	{ CENTER_2, 70, 1050, 1, 1, 340, 360 },
	{ CENTER_2, 200, 1150, 1, -1, 420, 300 },
}
for _, t in ipairs(TRAILS) do
	local c, deg, r, sx, sz, lx, lz = t[1], t[2], t[3], t[4], t[5], t[6], t[7]
	local a = math.rad(deg)
	local cx, cz = c.X + math.cos(a) * r, c.Z + math.sin(a) * r
	-- leg along X, then leg along Z, sharing the corner (cx, cz)
	neon(CFrame.new(cx + sx * lx / 2, WALL_H / 2, cz), Vector3.new(lx + WALL_T, WALL_H, WALL_T), AMBER, 0.3)
	neon(CFrame.new(cx, WALL_H / 2, cz + sz * lz / 2), Vector3.new(WALL_T, WALL_H, lz), AMBER, 0.3)
end

flush()
print(string.format("[Cyberspace] built %d parts (%d skipped for overlapping the course)", count, skipped))
