local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("ChipConfig"))

local World = {}
local dark = Color3.fromRGB(30, 40, 51)
local metal = Color3.fromRGB(65, 85, 97)
local amber = Color3.fromRGB(255, 177, 53)

local function part(parent, name, size, cf, color, collides, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.CanCollide = collides
	p.CanTouch = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

function World.sign(parent, name, position, title, color)
	local anchor = part(parent, name, Vector3.one, CFrame.new(position), dark, false)
	anchor.Transparency = 1
	anchor.CanQuery = false

	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(230, 56)
	board.MaxDistance = 65
	board.AlwaysOnTop = true
	board.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.25
	label.Text = title
	label.Parent = board
	return label
end

local chipStyles = {
	Common = { Name = "Cinder Relay", Width = 2.12, Depth = 1.42, Cut = 0.12, Pins = 3,
		Core = Vector2.new(0.90, 0.44), Angle = 0, Shell = Color3.fromHex("334652"), Glow = Color3.fromHex("FFAC61") },
	Rare = { Name = "Tide Prism", Width = 1.92, Depth = 1.92, Cut = 0.24, Pins = 4,
		Core = Vector2.new(0.72, 0.72), Angle = 45, Shell = Color3.fromHex("234852"), Glow = Color3.fromHex("59EBFF") },
	Epic = { Name = "Vesper Shard", Width = 1.66, Depth = 2.38, Cut = 0.34, Pins = 4,
		Core = Vector2.new(0.74, 1.02), Angle = 0, Shell = Color3.fromHex("403352"), Glow = Color3.fromHex("C88AFF") },
	Legendary = { Name = "Solstice Crown", Width = 2.30, Depth = 2.30, Cut = 0.33, Pins = 5,
		Core = Vector2.new(0.98, 0.98), Angle = 45, Shell = Color3.fromHex("4C3926"), Glow = Color3.fromHex("FFD364") },
}

local rackGlow = Color3.fromHex("58DCF1")
local rackShell = Color3.fromHex("263443")
local rackTrim = Color3.fromHex("526677")
local meshSkins = {}

local function lightingEffect(class, name, properties)
	local effect = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
	effect.Name = name
	for property, value in pairs(properties) do
		effect[property] = value
	end
	effect.Parent = Lighting
end

local function lightFoundry()
	Lighting.ClockTime = 17.25
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.35
	Lighting.Ambient = Color3.fromRGB(72, 76, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(113, 115, 137)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 218, 180)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.8
	Lighting.GlobalShadows = true
	lightingEffect("Atmosphere", "Foundry Haze", {
		Density = 0.24, Offset = 0.15, Haze = 1.15, Glare = 0.12,
		Color = Color3.fromRGB(226, 200, 171), Decay = Color3.fromRGB(101, 90, 126),
	})
	lightingEffect("BloomEffect", "Foundry Bloom", { Intensity = 0.32, Size = 18, Threshold = 1.45 })
	lightingEffect("ColorCorrectionEffect", "Foundry Grade", {
		Contrast = 0.08, Saturation = 0.06, TintColor = Color3.fromRGB(255, 248, 237),
	})
end

local function skinPalette(key)
	local style = chipStyles[key]
	if style then
		local contacts = if key == "Legendary" then Color3.fromHex("DFAD70") else Color3.fromHex("B0A695")
		return { Shell = style.Shell, Contacts = contacts, Inlay = Color3.fromHex("101A26"), Glow = style.Glow }
	end
	return { Shell = rackShell, Trim = rackTrim, Glow = if key == "Pedestal" then rackGlow else amber }
end

-- Resolve optional geometry once, before the gameplay handlers begin. Chip creation never yields.
local function loadMeshSkins()
	for key, entry in pairs(Config.MeshIds) do
		local palette = skinPalette(key)
		local specs = if type(entry) == "table" then entry else { Shell = { Id = entry } }
		local skin = {}
		local ok, reason = pcall(function()
			for materialName, spec in pairs(specs) do
				assert(palette[materialName], "Unknown mesh material " .. materialName)
				local mesh = AssetService:CreateMeshPartAsync(Content.fromAssetId(tonumber(spec.Id)))
				table.insert(skin, mesh)
				mesh.Name = materialName
				mesh.Anchored = true
				mesh.CanCollide = false
				mesh.CanTouch = false
				mesh.CanQuery = false
				mesh.Material = if materialName == "Glow" then Enum.Material.Neon else Enum.Material.Metal
				mesh.Color = palette[materialName]
				if spec.Size then
					mesh.Size = spec.Size
				end
				if spec.Offset then
					mesh.CFrame = spec.Offset
				else
					-- A single combined mesh uses its bounds midpoint.
					local y = mesh.Size.Y / 2
					mesh.CFrame = CFrame.new(0, if chipStyles[key] then y - 0.22 else y, 0)
				end
			end
			assert(#skin > 0 and specs.Shell, "Mesh skin needs a Shell")
		end)
		if ok then
			meshSkins[key] = skin
		else
			for _, mesh in ipairs(skin) do
				mesh:Destroy()
			end
			warn(("Using Parts for %s: %s"):format(key, tostring(reason)))
		end
	end
end

local function placeSkin(parent, key, cf)
	local skin = meshSkins[key]
	if not skin then
		return false
	end
	for _, template in ipairs(skin) do
		local mesh = template:Clone()
		mesh.CFrame = cf * template.CFrame
		mesh.Parent = parent
	end
	return true
end

local function block(parent, name, size, cf, color, material)
	local blockPart = part(parent, name, size, cf, color, false, material or Enum.Material.Metal)
	blockPart.CanQuery = false
	return blockPart
end

local function chipParts(model, key, style)
	local colors = skinPalette(key)
	local w, d, cut = style.Width, style.Depth, style.Cut
	block(model, "Shell", Vector3.new(w, 0.44, d - 2 * cut), CFrame.identity, colors.Shell)
	for side = -1, 1, 2 do
		block(model, "Shell End", Vector3.new(w - 2 * cut, 0.44, cut),
			CFrame.new(0, 0, side * (d - cut) / 2), colors.Shell)
		for cross = -1, 1, 2 do
			block(model, "Shell Chamfer", Vector3.new(cut * math.sqrt(2), 0.438, cut * math.sqrt(2)),
				CFrame.new(cross * (w / 2 - cut), 0, side * (d / 2 - cut))
					* CFrame.Angles(0, math.pi / 4, 0), colors.Shell)
		end
		for pin = 0, style.Pins - 1 do
			local z = (pin / (style.Pins - 1) - 0.5) * (d - 2 * cut - 0.12)
			block(model, "Contact", Vector3.new(0.33, 0.105, 0.125),
				CFrame.new(side * (w / 2 + 0.095), -0.075, z), colors.Contacts)
		end
		if key == "Legendary" then
			for pin = -1, 1 do
				block(model, "End Contact", Vector3.new(0.125, 0.105, 0.33),
					CFrame.new(pin * 0.45, -0.075, side * (d / 2 + 0.095)), colors.Contacts)
			end
		end
		block(model, "Trace", Vector3.new(w * 0.40, 0.045, 0.065),
			CFrame.new(0, 0.235, side * (d / 2 - 0.13)), colors.Glow, Enum.Material.Neon)
	end
	local turn = CFrame.Angles(0, math.rad(style.Angle), 0)
	local core = style.Core
	block(model, "Core Bezel", Vector3.new(core.X + 0.24, 0.12, core.Y + 0.24),
		CFrame.new(0, 0.25, 0) * turn, colors.Inlay)
	block(model, "Core", Vector3.new(core.X, 0.12, core.Y), CFrame.new(0, 0.34, 0) * turn,
		colors.Glow, Enum.Material.Neon)
end

function World.chip(parent, cf, rarity)
	local style = chipStyles[rarity.Name]
	local model = Instance.new("Model")
	model.Name = style.Name
	local anchor = block(model, "Interaction", Vector3.one, CFrame.identity, dark)
	anchor.Transparency = 1
	model.PrimaryPart = anchor
	if not placeSkin(model, rarity.Name, CFrame.identity) then
		chipParts(model, rarity.Name, style)
	end
	local light = Instance.new("PointLight")
	light.Color = style.Glow
	light.Range = 5
	light.Brightness = if rarity.Name == "Legendary" then 0.95 else 0.45
	light.Parent = anchor
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

local function pedestal(parent, cf)
	if placeSkin(parent, "Pedestal", cf) then
		return
	end
	block(parent, "Rack Chassis", Vector3.new(5.5, 0.18, 5.5), cf * CFrame.new(0, 0.09, 0), rackShell)
	block(parent, "Rack Deck", Vector3.new(3.65, 0.16, 3.65), cf * CFrame.new(0, 0.25, 0), rackTrim)
	for side = -1, 1, 2 do
		block(parent, "Rack Status Rail", Vector3.new(0.11, 0.055, 4.85),
			cf * CFrame.new(side * 2.43, 0.185, 0), rackGlow, Enum.Material.Neon)
		for i = -2, 2 do
			block(parent, "Rack Vent", Vector3.new(0.16, 0.055, 0.44),
				cf * CFrame.new(side * 2.07, 0.181, i * 0.65), rackTrim)
		end
	end
end

local function foundryFrame(parent, cf)
	if placeSkin(parent, "FoundryFrame", cf) then
		return
	end
	block(parent, "Gantry Header", Vector3.new(2.2, 0.7, 8), cf * CFrame.new(0, 6.8, 0), rackShell)
	for side = -1, 1, 2 do
		local z = side * 3.45
		block(parent, "Gantry Column", Vector3.new(1.25, 6.65, 0.8), cf * CFrame.new(0, 3.325, z), rackShell)
		block(parent, "Gantry Foot", Vector3.new(1.85, 0.28, 1.2), cf * CFrame.new(0, 0.14, z), rackTrim)
		block(parent, "Column Trim", Vector3.new(0.72, 4.7, 0.16),
			cf * CFrame.new(0, 3.45, z - side * 0.43), rackTrim)
		block(parent, "Column Light", Vector3.new(0.20, 4.1, 0.12),
			cf * CFrame.new(0, 3.45, z - side * 0.53), amber, Enum.Material.Neon)
		block(parent, "Header Light", Vector3.new(0.14, 0.14, 5.5),
			cf * CFrame.new(side * 1.1, 6.8, 0), amber, Enum.Material.Neon)
	end
end

function World.build()
	lightFoundry()
	loadMeshSkins()
	local arena = Instance.new("Folder")
	arena.Name = "StealAChipArena"
	arena.Parent = workspace

	part(arena, "Assembly Yard", Vector3.new(188, 1, 129), CFrame.new(0, -0.5, 0),
		Color3.fromHex("303B4A"), true, Enum.Material.Concrete)
	for side = -1, 1, 2 do
		block(arena, "Service Lane", Vector3.new(180, 0.014, 8),
			CFrame.new(0, 0.007, side * 13), Color3.fromHex("3C4D5B"), Enum.Material.Concrete)
		block(arena, "Lane Border", Vector3.new(180, 0.02, 0.12),
			CFrame.new(0, 0.015, side * 16.8), Color3.fromHex("B18050"))
		for stripe = -10, 10 do
			block(arena, "Lane Dash", Vector3.new(3.6, 0.025, 0.11),
				CFrame.new(stripe * 8, 0.018, side * 13), Color3.fromHex("B3C2C8"))
		end
	end
	part(arena, "Conveyor", Vector3.new(55, 0.85, 5), CFrame.new(0, 0.425, 0), dark, true, Enum.Material.Metal)
	for step = -19, 19 do
		block(arena, "Belt Tread", Vector3.new(1.14, 0.025, 4.4),
			CFrame.new(step * 1.38, 0.861, 0), if step % 2 == 0 then metal else rackShell)
	end
	for _, z in ipairs({ -2.35, 2.35 }) do
		part(arena, "Conveyor Trim", Vector3.new(55, 0.08, 0.12), CFrame.new(0, 0.89, z),
			amber, false, Enum.Material.Neon)
	end
	for _, x in ipairs({ -28, 0, 28 }) do
		foundryFrame(arena, CFrame.new(x, 0, 0))
	end
	World.sign(arena, "Foundry Sign", Vector3.new(0, 8, 0), "CHIPMASTER FOUNDRY", amber)

	local plots = {}
	for index = 1, Config.PlotCount do
		local x = ((index - 1) % 4 - 1.5) * 44
		local z = index <= 4 and -38 or 38
		local origin = CFrame.new(x, 0, z) * CFrame.Angles(0, z < 0 and math.pi or 0, 0)
		local folder = Instance.new("Folder")
		folder.Name = "Plot " .. index
		folder.Parent = arena

		local gateGroup = "ChipGate" .. index
		local ownerGroup = "ChipOwner" .. index
		PhysicsService:RegisterCollisionGroup(gateGroup)
		PhysicsService:RegisterCollisionGroup(ownerGroup)
		PhysicsService:CollisionGroupSetCollidable(gateGroup, ownerGroup, false)

		part(folder, "Base", Vector3.new(34, 1, 32), origin * CFrame.new(0, 0.5, 0), rackShell, true,
			Enum.Material.Concrete)
		for tile = -3, 3 do
			block(folder, "Floor Seam", Vector3.new(29.5, 0.012, 0.05),
				origin * CFrame.new(0, 1.006, tile * 4), Color3.fromHex("4A5B6B"))
		end
		for _, side in ipairs({ -1, 1 }) do
			part(folder, "Side Wall", Vector3.new(1, 10, 32),
				origin * CFrame.new(side * 16.5, 6, 0), rackShell, true, Enum.Material.Metal)
			part(folder, "Front Wall", Vector3.new(12, 10, 1),
				origin * CFrame.new(side * 11, 6, -15.5), rackTrim, true, Enum.Material.Metal)
			block(folder, "Power Rail", Vector3.new(11.5, 0.12, 0.1),
				origin * CFrame.new(side * 11, 9, -16.03), rackGlow, Enum.Material.Neon)
			block(folder, "Door Jamb", Vector3.new(0.45, 9.4, 0.35),
				origin * CFrame.new(side * 5.24, 5.8, -16.05), rackShell)
			for bay = -2, 2 do
				block(folder, "Wall Panel", Vector3.new(0.16, 6, 5.65),
					origin * CFrame.new(side * 15.94, 4.45, 5.85 * bay), rackTrim)
			end
		end
		part(folder, "Back Wall", Vector3.new(34, 10, 1),
			origin * CFrame.new(0, 6, 15.5), rackShell, true, Enum.Material.Metal)
		block(folder, "Rear Bus Light", Vector3.new(29, 0.11, 0.13),
			origin * CFrame.new(0, 8.2, 14.93), rackGlow, Enum.Material.Neon)

		-- Cosmetic-only gate skins can change appearance here. Gate behavior lives on the server.
		local gate = part(folder, "Lock Gate", Vector3.new(10, 10, 1),
			origin * CFrame.new(0, 6, -15.5), amber, false)
		gate.CollisionGroup = gateGroup
		gate.Transparency = 1

		local button = part(folder, "Lock Button", Vector3.new(1.4, 1, 1.4),
			origin * CFrame.new(6.8, 1.5, -11.7), amber, false, Enum.Material.Neon)
		local plaque = block(folder, "Plot Marquee", Vector3.new(12, 1.75, 0.52),
			origin * CFrame.new(0, 10.9, -15.65), dark)
		block(folder, "Marquee Trim", Vector3.new(12, 0.08, 0.1),
			origin * CFrame.new(0, 10.06, -15.93), rackGlow, Enum.Material.Neon)
		local board = Instance.new("SurfaceGui")
		board.Face = Enum.NormalId.Front
		board.LightInfluence = 0
		board.PixelsPerStud = 48
		board.Parent = plaque
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.94, 0.76)
		label.Position = UDim2.fromScale(0.03, 0.12)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex("E1F5FF")
		label.Text = "Unassigned plot"
		label.Parent = board

		local pads = {}
		for slot = 1, Config.Slots do
			local sx = ((slot - 1) % 4 - 1.5) * 7
			local sz = slot <= 4 and -1 or 7
			pads[slot] = part(folder, "Chip Slot " .. slot, Vector3.new(5.5, 0.18, 5.5),
				origin * CFrame.new(sx, 1.09, sz), dark, false)
			pads[slot].Transparency = 1
			pads[slot].CanQuery = false
			pedestal(folder, origin * CFrame.new(sx, 1, sz))
		end

		plots[index] = {
			index = index, folder = folder, origin = origin, ownerGroup = ownerGroup,
			gate = gate, button = button, label = label, pads = pads,
			spawn = origin * CFrame.new(0, 5, 12),
		}
	end
	return arena, plots
end

return World
