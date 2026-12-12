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
	Common = { Name = "Cinder Relay", Width = 1.70, Depth = 1.16, Cut = 0.10, Pins = 2, EndPins = 0,
		Shell = Color3.fromHex("566574"), Glow = Color3.fromHex("A9C8DA"), Light = 0 },
	Rare = { Name = "Tide Prism", Width = 1.98, Depth = 1.64, Cut = 0.16, Pins = 4, EndPins = 0,
		Shell = Color3.fromHex("15858D"), Glow = Color3.fromHex("41E5F4"), Light = 0.35 },
	Epic = { Name = "Vesper Shard", Width = 2.26, Depth = 2.12, Cut = 0.27, Pins = 5, EndPins = 5,
		Shell = Color3.fromHex("7942C1"), Glow = Color3.fromHex("C55DFF"), Light = 0.8 },
	Legendary = { Name = "Solstice Crown", Width = 2.68, Depth = 2.52, Cut = 0.32, Pins = 7, EndPins = 7,
		Shell = Color3.fromHex("F7BD49"), Glow = Color3.fromHex("FFE2A0"), Light = 1.5 },
}

local rackGlow = Color3.fromHex("58DCF1")
local rackShell = Color3.fromHex("263443")
local rackTrim = Color3.fromHex("687F92")
local rackAmber = Color3.fromHex("FFCA61")
local rackGreen = Color3.fromHex("73FFA1")
local trayTop = 2.70
local neon = Enum.Material.Neon
local emissive = { Glow = true, AmberLED = true, GreenLED = true }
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
		return {
			Shell = style.Shell, Contacts = Color3.fromHex("D3E2EB"),
			Inlay = Color3.fromHex("172134"), Glow = style.Glow,
		}
	end
	if key == "Pedestal" then
		return {
			Shell = rackShell, Trim = rackTrim, Glow = rackGlow, Inlay = Color3.fromHex("101921"),
			AmberLED = rackAmber, GreenLED = rackGreen,
		}
	end
	return {
		Shell = rackShell, Trim = Color3.fromHex("78909F"), Glow = Color3.fromHex("FFC35A"),
		Inlay = Color3.fromHex("17202B"), Marking = Color3.fromHex("F8BE41"),
	}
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
				mesh.Material = if emissive[materialName] and key ~= "Common" then neon
					elseif materialName == "Marking" or materialName == "Glow" then Enum.Material.SmoothPlastic
					else Enum.Material.Metal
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
		for pin = 0, style.EndPins - 1 do
			local x = (pin / (style.EndPins - 1) - 0.5) * (w - 2 * cut - 0.12)
			block(model, "End Contact", Vector3.new(0.125, 0.105, 0.33),
				CFrame.new(x, -0.075, side * (d / 2 + 0.095)), colors.Contacts)
		end
	end

	if key == "Common" then
		block(model, "Flat Bezel", Vector3.new(1.10, 0.07, 0.67), CFrame.new(0, 0.245, 0), colors.Inlay)
		block(model, "Flat Core", Vector3.new(0.64, 0.035, 0.32), CFrame.new(0, 0.29, 0), colors.Glow)
	elseif key == "Rare" then
		block(model, "Sink Base", Vector3.new(1.48, 0.15, 1.16), CFrame.new(0, 0.285, 0), colors.Inlay)
		block(model, "Sink Light", Vector3.new(1.36, 0.06, 0.96), CFrame.new(0, 0.375, 0), colors.Glow, neon)
		for i = -2, 2 do
			local height = 0.32 - math.abs(i) * 0.045
			block(model, "Sink Fin", Vector3.new(0.14, height, 1.05),
				CFrame.new(i * 0.27, 0.395 + height / 2, 0), colors.Shell)
		end
	elseif key == "Epic" then
		local disk = block(model, "Core Bezel", Vector3.new(0.19, 1.65, 1.65),
			CFrame.new(0, 0.30, 0) * CFrame.Angles(0, 0, math.pi / 2), colors.Inlay)
		disk.Shape = Enum.PartType.Cylinder
		for i = 0, 11 do
			local angle = i * math.pi / 6
			block(model, "Core Ring", Vector3.new(0.14, 0.07, 0.38),
				CFrame.Angles(0, angle, 0) * CFrame.new(0.68, 0.43, 0), colors.Glow, neon)
		end
		local core = block(model, "Raised Core", Vector3.new(0.16, 0.99, 0.99),
			CFrame.new(0, 0.48, 0) * CFrame.Angles(0, 0, math.pi / 2), colors.Shell)
		core.Shape = Enum.PartType.Cylinder
		block(model, "Core Light", Vector3.new(0.36, 0.04, 0.36),
			CFrame.new(0, 0.575, 0) * CFrame.Angles(0, math.pi / 4, 0), colors.Glow, neon)
	else
		block(model, "Chrome Trim", Vector3.new(2.28, 0.09, 2.12), CFrame.new(0, 0.255, 0), colors.Contacts)
		block(model, "Gold Step", Vector3.new(1.92, 0.21, 1.76), CFrame.new(0, 0.385, 0), colors.Shell)
		block(model, "Chrome Step", Vector3.new(1.50, 0.17, 1.44), CFrame.new(0, 0.55, 0), colors.Contacts)
		block(model, "Core Seat", Vector3.new(1.16, 0.18, 1.16), CFrame.new(0, 0.65, 0), colors.Inlay)
		block(model, "Crown Core", Vector3.new(0.91, 0.09, 0.91), CFrame.new(0, 0.75, 0), colors.Glow, neon)
		for x = -1, 1, 2 do
			for z = -1, 1, 2 do
				local prong = CFrame.new(x * 0.78, 0.60, z * 0.72) * CFrame.Angles(0, math.pi / 4, 0)
				block(model, "Crown Prong", Vector3.new(0.31, 0.48, 0.39), prong, colors.Shell)
				block(model, "Prong Cap", Vector3.new(0.20, 0.14, 0.27),
					prong * CFrame.new(0, 0.27, 0), colors.Contacts)
			end
			block(model, "Crown Rail", Vector3.new(0.065, 0.055, 1.30),
				CFrame.new(x * 1.06, 0.312, 0), colors.Glow, neon)
		end
	end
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
	if style.Light > 0 then
		local light = Instance.new("PointLight")
		light.Color = style.Glow
		light.Range = if rarity.Name == "Legendary" then 7 else 5
		light.Brightness = style.Light
		light.Parent = anchor
	end
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

local function pedestal(parent, cf)
	if placeSkin(parent, "Pedestal", cf) then
		return
	end
	local colors = skinPalette("Pedestal")
	block(parent, "Rack Foot", Vector3.new(4.65, 0.18, 4.65), cf * CFrame.new(0, 0.09, 0), colors.Shell)
	block(parent, "Rack Chassis", Vector3.new(3.75, 2.34, 3.45), cf * CFrame.new(0, 1.28, 0), colors.Shell)
	block(parent, "Rack Cap", Vector3.new(4.04, 0.18, 3.84), cf * CFrame.new(0, 2.47, 0), colors.Trim)
	block(parent, "Display Tray", Vector3.new(3.59, 0.14, 3.41),
		cf * CFrame.new(0, trayTop - 0.07, 0), colors.Inlay)
	block(parent, "Bay Recess", Vector3.new(3.48, 1.96, 0.13),
		cf * CFrame.new(0, 1.28, -1.732), colors.Inlay)
	for side = -1, 1, 2 do
		block(parent, "Tray Rail", Vector3.new(0.16, 0.10, 3.16),
			cf * CFrame.new(side * 1.72, 2.69, 0), colors.Glow, neon)
		for i = 0, 4 do
			block(parent, "Rack Vent", Vector3.new(0.065, 0.095, 1.65),
				cf * CFrame.new(side * 1.88, 0.64 + i * 0.26, 0.25), colors.Inlay)
		end
	end
	local leds = { colors.Glow, colors.AmberLED, colors.GreenLED }
	for i = 0, 3 do
		local y = 0.60 + i * 0.45
		block(parent, "Drive Bay", Vector3.new(2.88, 0.34, 0.20),
			cf * CFrame.new(0, y, -1.84), colors.Trim)
		block(parent, "Drive Slot", Vector3.new(1.72, 0.12, 0.055),
			cf * CFrame.new(-0.22, y, -1.95), colors.Inlay)
		for index, color in ipairs(leds) do
			block(parent, "Status LED", Vector3.new(0.105, 0.075, 0.065),
				cf * CFrame.new(0.79 + (index - 1) * 0.20, y, -1.95), color, neon)
		end
	end
end

local function foundryFrame(parent, cf)
	if placeSkin(parent, "FoundryFrame", cf) then
		return
	end
	local colors = skinPalette("FoundryFrame")
	block(parent, "Gantry Header", Vector3.new(2.40, 0.78, 8), cf * CFrame.new(0, 6.76, 0), colors.Shell)
	block(parent, "Press Carrier", Vector3.new(1.64, 0.60, 2.25), cf * CFrame.new(0, 6.16, 0), colors.Shell)
	block(parent, "Press Ram", Vector3.new(0.90, 0.51, 1.10), cf * CFrame.new(0, 5.66, 0), colors.Trim)
	block(parent, "Press Head", Vector3.new(1.68, 0.34, 2.03), cf * CFrame.new(0, 5.30, 0), colors.Trim)
	for side = -1, 1, 2 do
		local z = side * 3.45
		block(parent, "Gantry Column", Vector3.new(1.40, 6.65, 0.82),
			cf * CFrame.new(0, 3.325, z), colors.Shell)
		block(parent, "Gantry Foot", Vector3.new(2.05, 0.32, 1.12), cf * CFrame.new(0, 0.16, z), colors.Shell)
		block(parent, "Column Light", Vector3.new(0.16, 3.90, 0.08),
			cf * CFrame.new(0, 3.60, z - side * 0.54), colors.Glow, neon)
		block(parent, "Header Light", Vector3.new(0.12, 0.12, 5.85),
			cf * CFrame.new(side * 1.20, 6.88, 0), colors.Glow, neon)
		block(parent, "Press Light", Vector3.new(0.065, 0.09, 1.42),
			cf * CFrame.new(side * 0.85, 5.31, 0), colors.Glow, neon)
		for i = 0, 2 do
			local y = 6.54 + i * 0.12
			local cableZ = z + side * (0.03 + i * 0.09)
			block(parent, "Header Cable", Vector3.new(0.11, 0.072, 7.34),
				cf * CFrame.new(side * 1.24, y, 0), colors.Inlay)
			block(parent, "Column Cable", Vector3.new(0.12, y - 1.35, 0.072),
				cf * CFrame.new(side * 0.76, (y + 1.35) / 2, cableZ), colors.Inlay)
			block(parent, "Cable Bend", Vector3.new(0.64, 0.072, 0.072),
				cf * CFrame.new(side * 0.99, y, cableZ), colors.Inlay)
		end
		block(parent, "Marking Plate", Vector3.new(0.08, 0.60, 0.76),
			cf * CFrame.new(side * 0.72, 1.02, z), colors.Inlay)
		for i = -1, 1 do
			block(parent, "Safety Stripe", Vector3.new(0.018, 0.49, 0.112),
				cf * CFrame.new(side * 0.766, 1.02, z + i * 0.21) * CFrame.Angles(math.rad(30), 0, 0),
				colors.Marking)
		end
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
			-- The placement code adds 0.38 studs from the slot center to the chip pivot.
			pads[slot] = part(folder, "Chip Slot " .. slot, Vector3.new(5.5, 0.18, 5.5),
				origin * CFrame.new(sx, 1 + trayTop - 0.16, sz), dark, false)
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
