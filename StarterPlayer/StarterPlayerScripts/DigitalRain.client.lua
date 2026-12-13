-- DigitalRain (LocalScript) -> put in StarterPlayer > StarterPlayerScripts
-- Tron-style "bio-digital jazz" backdrop: Matrix-style digital rain on huge, distant, invisible
-- panels ringed around the active floor (radius ~900..1100, between the ground grid and the
-- skyline ring). Purely decorative and client-only; nothing touches the course or the server.
--   * 9 panels x 20 columns = 180 TextLabels (Code font, ASCII glyphs only, no uploaded assets)
--   * each column drops at its own speed; head glyph pale yellow, trail fades amber -> dark orange
--   * colours are ONLY yellow/amber/orange (red neon is reserved for lethal parts)
--   * one Heartbeat accumulator steps everything at ~12 Hz; panels more than 1600 studs from the
--     camera are skipped; no Instances are created after setup
--   * when the LocalPlayer's "Floor" attribute changes (1 <-> 2) the ring moves to that floor's centre
-- UNTESTED until someone plays it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

-- Tunables
local PANEL_COUNT = 9
local COLUMNS = 20
local ROWS = 24
local TRAIL = 14               -- rows behind the head that stay lit
local PANEL_W, PANEL_H = 260, 420
local RING_MIN, RING_MAX = 900, 1100
local STEP = 1 / 12            -- update rate
local CULL_DIST = 1600
local PIXELS_PER_STUD = 2      -- 520 x 840 px canvas per panel
local TEXT_SIZE = 26
local LINE_HEIGHT = 1.35       -- ~35 px per row, 24 rows ~ 840 px

local CENTRES = {
	[1] = Vector3.new(170, 0, -15),
	[2] = Vector3.new(4150, 0, 170),
}

local GLYPHS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E", "F",
	":", ".", "=", "*", "+", "&lt;", "&gt;" } -- < and > escaped for RichText
local GLYPH_COUNT = #GLYPHS

-- Colour tags per distance behind the head (0 = head). Yellow / amber / orange only.
local HEAD = Color3.fromRGB(255, 235, 170)
local AMBER = Color3.fromRGB(255, 170, 40)
local DARK = Color3.fromRGB(200, 110, 0)
local function hex(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local TAGS = {}
for d = 0, TRAIL do
	local color, transp
	if d == 0 then
		color, transp = HEAD, 0
	else
		local t = (d - 1) / math.max(TRAIL - 1, 1)
		color = AMBER:Lerp(DARK, t)
		transp = 0.1 + 0.8 * t
	end
	TAGS[d] = string.format('<font color="%s" transparency="%.2f">', hex(color), transp)
end
local CLOSE = "</font>"

local rng = Random.new()

-- Setup (all Instances created once, here) ---------------------------------------------------
local folder = Workspace:FindFirstChild("DigitalRainFX")
if folder then folder:Destroy() end
folder = Instance.new("Folder")
folder.Name = "DigitalRainFX"
folder.Parent = Workspace

local panels = {} -- { part, columns = { {label, head, acc, speed, glyphs, buf} } }

for p = 1, PANEL_COUNT do
	local part = Instance.new("Part")
	part.Name = "RainPanel" .. p
	part.Size = Vector3.new(PANEL_W, PANEL_H, 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = folder

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Rain"
	gui.Face = Enum.NormalId.Front -- the inward face (panel is built with lookAt toward the centre)
	gui.Adornee = part
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.ClipsDescendants = true
	gui.Parent = part

	local columns = {}
	for c = 1, COLUMNS do
		local label = Instance.new("TextLabel")
		label.Name = "Col" .. c
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Size = UDim2.fromScale(1 / COLUMNS, 1)
		label.Position = UDim2.fromScale((c - 1) / COLUMNS, 0)
		label.Font = Enum.Font.Code
		label.TextSize = TEXT_SIZE
		label.LineHeight = LINE_HEIGHT
		label.RichText = true
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextColor3 = AMBER
		label.Text = ""
		label.Parent = gui

		local glyphs, buf = table.create(ROWS), table.create(ROWS, " ")
		for i = 1, ROWS do glyphs[i] = GLYPHS[rng:NextInteger(1, GLYPH_COUNT)] end
		columns[c] = {
			label = label,
			head = -rng:NextInteger(0, ROWS + TRAIL),
			acc = 0,
			speed = 0.35 + rng:NextNumber() * 0.9, -- rows per step
			glyphs = glyphs,
			buf = buf,
		}
	end
	panels[p] = { part = part, columns = columns }
end

-- Placement ------------------------------------------------------------------------------------
local function place(floor)
	local centre = CENTRES[floor] or CENTRES[1]
	local aim = Vector3.new(centre.X, PANEL_H / 2, centre.Z)
	for p, panel in ipairs(panels) do
		local ang = (p - 1) / PANEL_COUNT * math.pi * 2 + 0.3
		local radius = RING_MIN + ((p * 37) % 100) / 100 * (RING_MAX - RING_MIN)
		local pos = Vector3.new(centre.X + math.cos(ang) * radius, PANEL_H / 2, centre.Z + math.sin(ang) * radius)
		-- bottom edge at Y ~ 0; lookAt points the part's -Z (Front) face at the centre
		panel.part.CFrame = CFrame.lookAt(pos, aim)
	end
end

local function currentFloor()
	return player:GetAttribute("Floor") == 2 and 2 or 1
end

place(currentFloor())
player:GetAttributeChangedSignal("Floor"):Connect(function()
	place(currentFloor())
end)

-- Animation ------------------------------------------------------------------------------------
local function renderColumn(col)
	local glyphs, buf, head = col.glyphs, col.buf, col.head
	for i = 1, ROWS do
		local d = head - i
		if d >= 0 and d <= TRAIL then
			buf[i] = TAGS[d] .. glyphs[i] .. CLOSE
		else
			buf[i] = " "
		end
	end
	col.label.Text = table.concat(buf, "\n")
end

local accum = 0
RunService.Heartbeat:Connect(function(dt)
	accum += dt
	if accum < STEP then return end
	accum = math.min(accum - STEP, STEP) -- never try to catch up more than one step

	local camera = Workspace.CurrentCamera
	if not camera then return end
	local camPos = camera.CFrame.Position

	for _, panel in ipairs(panels) do
		if (panel.part.Position - camPos).Magnitude <= CULL_DIST then
			for _, col in ipairs(panel.columns) do
				col.acc += col.speed
				while col.acc >= 1 do
					col.acc -= 1
					col.head += 1
				end
				if col.head - 1 > ROWS + TRAIL then -- fully off the bottom: restart above the top
					col.head = -rng:NextInteger(0, 10)
					col.speed = 0.35 + rng:NextNumber() * 0.9
				end
				local glyphs = col.glyphs
				for _ = 1, 2 do -- flicker a couple of random glyphs
					glyphs[rng:NextInteger(1, ROWS)] = GLYPHS[rng:NextInteger(1, GLYPH_COUNT)]
				end
				renderColumn(col)
			end
		end
	end
end)
