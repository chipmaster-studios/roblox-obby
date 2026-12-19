--!strict
local Lighting = game:GetService("Lighting")
local Run = game:GetService("RunService")
local Tween = game:GetService("TweenService")
local Orbit = {}
local rgb = Color3.fromHex
local v = Vector3.new
local pilots = { "4DE9DB", "FFBD64", "BCA0FF", "F18CB9" }
Orbit.pilots = pilots
local world = Instance.new("Folder")
world.Name = "LunarOrbit"
world.Parent = workspace
local neon = Enum.Material.Neon
local function part(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: string,
	glow: boolean?,
	shape: Enum.PartType?
): Part
	local obj = Instance.new("Part")
	obj.Name = name
	obj.Anchored = true
	obj.CanCollide = false
	obj.CanTouch = false
	obj.CanQuery = false
	obj.CastShadow = false
	obj.Shape = shape or Enum.PartType.Block
	obj.Material = if glow then neon else Enum.Material.SmoothPlastic
	obj.Color = rgb(color)
	obj.Size = size
	obj.CFrame = cf
	obj.Parent = world
	return obj
end
local function disk(name: string, pos: Vector3, d: number, h: number, color: string, glow: boolean?): Part
	return part(
		name,
		v(h, d, d),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		glow,
		Enum.PartType.Cylinder
	)
end
local function tag(obj: Part, w: number, h: number, shift: Vector3): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(w, h)
	gui.StudsOffsetWorldSpace = shift
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = obj
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	label.BackgroundTransparency = 1
	label.TextColor3 = rgb("F5FAFF")
	label.Font = Enum.Font.GothamBold
	label.TextStrokeColor3 = rgb("071224")
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	return label
end

local function sky()
	Lighting.ClockTime = 0
	Lighting.Ambient = rgb("8494BD")
	Lighting.OutdoorAmbient = rgb("A3AED0")
	Lighting.Brightness = 1.7
	Lighting.GlobalShadows = false
	local skybox = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	skybox.SunAngularSize = 0
	skybox.MoonAngularSize = 0
	skybox.StarCount = 3000
	skybox.Parent = Lighting
	local rand = Random.new(702)
	part("DeepSpace", v(1500, 1, 1500), CFrame.new(0, -65, 0), "070E23", true)
	for j = 1, 560 do
		local d = rand:NextNumber(0.12, 0.52)
		local star = part(
			"Star",
			v(d, d, d),
			CFrame.new(rand:NextNumber(-235, 235), -58, rand:NextNumber(-245, 185)),
			if j % 7 == 0 then "A4E3FF" else "FFFFFF",
			true,
			Enum.PartType.Ball
		)
		star.Transparency = rand:NextNumber(0.08, 0.7)
	end
end
local function moon(radius: number)
	local center = v(0, -radius * 0.5, 0)
	part("Moon", v(2, 2, 2) * radius, CFrame.new(center), "CCD6EC", false, Enum.PartType.Ball)
	local rand = Random.new(311)
	local craters: { Vector3 } = {}
	for _ = 1, 85 do
		local x, z = rand:NextNumber(-0.9, 0.9), rand:NextNumber(-0.9, 0.9)
		local d = rand:NextNumber(0.05, 0.32)
		if x * x + z * z > 0.85 then
			continue
		end
		local normal = v(x, math.sqrt(1 - x * x - z * z), z)
		local collision = false
		for _, c in craters do
			if (c - normal).Magnitude < d * 0.6 + 0.09 then
				collision = true
				break
			end
		end
		if collision then
			continue
		end
		table.insert(craters, normal)
		local cf = CFrame.lookAt(center + normal * radius, center) * CFrame.Angles(0, math.pi / 2, 0)
		part("Rim", v(0.1, d * radius, d * radius), cf, "DDE8FF", false, Enum.PartType.Cylinder)
		part(
			"Crater",
			v(0.15, d * radius * 0.82, d * radius * 0.82),
			cf,
			"909DC0",
			false,
			Enum.PartType.Cylinder
		)
	end
	for j = 1, 84 do
		local a = math.pi * 2 * j / 84
		local cf = CFrame.Angles(0, a, 0) * CFrame.new(0, -2, radius * 1.25)
		local bar =
			part("Orbit", v(radius * 0.077, 0.09, if j % 7 == 0 then 0.5 else 0.16), cf, "6DABED", true)
		bar.Transparency = if j % 7 == 0 then 0.05 else 0.47
	end
end

local locations: { Vector3 } = {}
local stripes: { Part } = {}
local labels: { TextLabel } = {}
local pawns: { Part } = {}
local size = 0
local seenTurn = 0
local generation = 0
local focus = Vector2.new(0.5, 0.5)
local extent = Vector2.new(1, 1)
function Orbit.frame(center: Vector2, space: Vector2)
	focus = center
	extent = space
end
Run:BindToRenderStep("LunarCamera", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if not camera or size == 0 then
		return
	end
	local viewport = camera.ViewportSize
	local unit = (size + 23) / math.max(1, math.min(extent.X, extent.Y))
	local height = unit * viewport.Y
	local dist = height / (2 * math.tan(math.rad(17)))
	local rotation = CFrame.Angles(math.rad(-76), 0, 0)
	local target = rotation:VectorToWorldSpace(
		v((viewport.X / 2 - focus.X) * unit, (focus.Y - viewport.Y / 2) * unit, 0)
	)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 34
	camera.CFrame = CFrame.new(target) * rotation * CFrame.new(0, 0, dist)
	camera.Focus = CFrame.new(target)
end)

function Orbit.build(tiles: { any })
	world:ClearAllChildren()
	generation += 1
	seenTurn = 0
	table.clear(pawns)
	table.clear(locations)
	table.clear(stripes)
	table.clear(labels)
	local side = #tiles / 4
	size = side * 12
	sky()
	moon(size * 0.255)
	for i, t in tiles do
		local index = (i - 1) % side
		local edge = math.floor((i - 1) / side)
		local pos = CFrame.Angles(0, -math.pi / 2 * edge, 0)
			:VectorToWorldSpace(v(index * 12 - size / 2, 0, -size / 2))
		locations[i] = pos
		local base = part("Sector_" .. i, v(11.55, 1.35, 11.55), CFrame.new(pos), "233759")
		part(
			"Panel",
			v(11.2, 0.32, 11.2),
			CFrame.new(pos + v(0, 0.8, 0)),
			if index == 0 then "334E70" else "11223E"
		)
		part("District", v(10.8, 0.15, 1.38), CFrame.new(pos + v(0, 1.03, -4.62)), t.color, true)
		stripes[i] = part("Owner", v(10.8, 0.16, 0.8), CFrame.new(pos + v(0, 1.04, 4.85)), "35496B", true)
		local label = tag(base, 10.55, 5.35, v(0, 1.4, -0.6))
		label.Text = t.name .. "\n" .. (if t.price > 0 then t.price .. " cr" else string.format("%02d", i))
		labels[i] = label
	end
end

local function position(n: number, index: number): Vector3
	return locations[index] + v((n - 2.5) * 2.4, 1.9, 3.55)
end
local function travel(pawn: Part, n: number, path: { number }, token: number)
	for _, i in path do
		if generation ~= token or not pawn.Parent then
			return
		end
		local dest = position(n, math.abs(i))
		if i < 0 then
			pawn.Position = dest
			continue
		end
		local mid = (pawn.Position + dest) / 2 + v(0, 3.5, 0)
		for _, goal in { mid, dest } do
			if generation ~= token or not pawn.Parent then
				return
			end
			local anim = Tween:Create(pawn, TweenInfo.new(0.058, Enum.EasingStyle.Sine), { Position = goal })
			anim:Play()
			anim.Completed:Wait()
		end
	end
end
function Orbit.update(s: any, tiles: { any })
	for i, lot in s.lots do
		stripes[i].Color = rgb(pilots[lot.owner] or "35496B")
		if lot.owner > 0 then
			local title = if lot.pledged then "LOAN" else "P" .. lot.owner .. "  /  H" .. lot.level
			labels[i].Text = tiles[i].name .. "\n" .. title
		elseif tiles[i].price > 0 then
			labels[i].Text = tiles[i].name .. "\n" .. tiles[i].price .. " cr"
		end
	end
	if s.turn ~= seenTurn and #s.dice == 0 then
		generation += 1
	end
	for n, p in s.players do
		local dest = position(n, p.pos)
		local pawn = pawns[n]
		if not pawn then
			pawn = disk("Pilot_" .. n, dest, 2.2, 1.3, pilots[n], true)
			tag(pawn, 1.7, 1.8, v(0, 0.85, 0)).Text = tostring(n)
			pawns[n] = pawn
		end
		pawn.Transparency = if p.out then 1 else 0
		local label = pawn:FindFirstChildOfClass("BillboardGui")
		if label then
			label.Enabled = not p.out
		end
		if n == s.current and #s.dice > 0 and seenTurn ~= s.turn and #s.route > 0 then
			seenTurn = s.turn
			task.spawn(travel, pawn, n, s.route, generation)
		elseif #s.dice == 0 or n ~= s.current or #s.route == 0 then
			pawn.Position = dest
		end
	end
end
return Orbit
