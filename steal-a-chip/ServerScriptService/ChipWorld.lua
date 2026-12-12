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

function World.chip(parent, cf, rarity)
	local model = Instance.new("Model")
	model.Name = rarity.Name .. " Chip"
	local body = part(model, "Body", Vector3.new(2, 0.48, 1.8), CFrame.identity, dark, false)
	part(model, "Core", Vector3.new(0.85, 0.14, 0.85), CFrame.new(0, 0.29, 0),
		Color3.fromRGB(83, 227, 247), false)
	part(model, "Rarity Strip", Vector3.new(1.7, 0.08, 0.2), CFrame.new(0, 0.27, -0.67),
		rarity.Color, false)
	for side = -1, 1, 2 do
		for pin = -1, 1 do
			part(model, "Pin", Vector3.new(0.42, 0.15, 0.19), CFrame.new(side * 1.09, 0, pin * 0.52),
				Color3.fromRGB(91, 213, 119), false, Enum.Material.Metal)
		end
	end
	model.PrimaryPart = body
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

function World.build()
	local arena = Instance.new("Folder")
	arena.Name = "StealAChipArena"
	arena.Parent = workspace

	part(arena, "Assembly Yard", Vector3.new(188, 1, 129), CFrame.new(0, -0.5, 0), dark, true)
	part(arena, "Conveyor", Vector3.new(55, 0.85, 5), CFrame.new(0, 0.425, 0), metal, true)
	for _, z in ipairs({ -2.35, 2.35 }) do
		part(arena, "Conveyor Trim", Vector3.new(55, 0.08, 0.12), CFrame.new(0, 0.89, z),
			amber, false, Enum.Material.Neon)
	end
	World.sign(arena, "Foundry Sign", Vector3.new(0, 7, 0), "CHIPMASTER FOUNDRY", amber)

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

		part(folder, "Base", Vector3.new(34, 1, 32), origin * CFrame.new(0, 0.5, 0), metal, true)
		for _, side in ipairs({ -1, 1 }) do
			part(folder, "Side Wall", Vector3.new(1, 10, 32), origin * CFrame.new(side * 16.5, 6, 0), dark, true)
			part(folder, "Front Wall", Vector3.new(12, 10, 1), origin * CFrame.new(side * 11, 6, -15.5), dark, true)
		end
		part(folder, "Back Wall", Vector3.new(34, 10, 1), origin * CFrame.new(0, 6, 15.5), dark, true)

		-- Cosmetic-only gate skins can change appearance here. Gate behavior lives on the server.
		local gate = part(folder, "Lock Gate", Vector3.new(10, 10, 1),
			origin * CFrame.new(0, 6, -15.5), amber, false)
		gate.CollisionGroup = gateGroup
		gate.Transparency = 1

		local button = part(folder, "Lock Button", Vector3.new(1.4, 1, 1.4),
			origin * CFrame.new(6.8, 1.5, -11.7), amber, false, Enum.Material.Neon)
		local label = World.sign(folder, "Plot Sign", (origin * CFrame.new(0, 12, -15)).Position,
			"Unassigned plot", amber)

		local pads = {}
		for slot = 1, Config.Slots do
			local sx = ((slot - 1) % 4 - 1.5) * 7
			local sz = slot <= 4 and -1 or 7
			pads[slot] = part(folder, "Chip Slot " .. slot, Vector3.new(5.5, 0.18, 5.5),
				origin * CFrame.new(sx, 1.09, sz), dark, false)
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
