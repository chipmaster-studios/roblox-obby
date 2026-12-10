-- Insider (Script) -> put in ServerScriptService
-- One game pass, "The Insider" (R$99). Cosmetic and convenience perks only: no level skips, no
-- speed/gravity boosts, no flight.
--   * Ghost companion: a floating, see-through 6th companion at the spawn pad (owners only)
--   * Insider trail: faint green holographic trail on the HumanoidRootPart
--   * 2x coins and +2 stud coin pickup radius: handled in GameManager, which reads the player
--     attribute "Insider" set here
-- Trust score: per player, +1 on each distinct day they play (DataStore "ObbyTrust"). The
-- purchase prompt only ever appears when the score is >= 3, and only when the player finishes a
-- section (reaches the next section's start pad) or asks at the kiosk on the spawn pad. Never on
-- join, on death or mid-level. Once per session at most for the automatic one.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local GAMEPASS_ID = 0 -- FILL_ME_GAMEPASS_ID: create "The Insider" (R$99) in Creator Dashboard, paste its ID here
local TRUST_NEEDED = 3

local owns = {}       -- cached per player on join (and after a purchase)
local trust = {}      -- trust score per player
local offered = {}    -- automatic offer shown this session

local okStore, trustStore = pcall(function() return DataStoreService:GetDataStore("ObbyTrust") end)

local function today() return math.floor(os.time() / 86400) end

local function loadTrust(player)
	local score = 0
	if okStore then
		local ok, data = pcall(function()
			return trustStore:UpdateAsync("p_" .. player.UserId, function(old)
				old = type(old) == "table" and old or { Score = 0, LastDay = -1 }
				if old.LastDay ~= today() then
					old.Score = (tonumber(old.Score) or 0) + 1
					old.LastDay = today()
				end
				return old
			end)
		end)
		if ok and type(data) == "table" then score = tonumber(data.Score) or 0 end
	end
	trust[player] = score
	local v = Instance.new("IntValue")
	v.Name = "TrustScore"
	v.Value = score
	v.Parent = player
end

-- Perks -------------------------------------------------------------------------
local GREEN = Color3.fromRGB(120, 255, 170)

local function addTrail(character)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp or hrp:FindFirstChild("InsiderTrail") then return end
	local a0 = Instance.new("Attachment"); a0.Name = "InsiderTop"; a0.Position = Vector3.new(0, 0.9, 0); a0.Parent = hrp
	local a1 = Instance.new("Attachment"); a1.Name = "InsiderBottom"; a1.Position = Vector3.new(0, -0.9, 0); a1.Parent = hrp
	local trail = Instance.new("Trail")
	trail.Name = "InsiderTrail"
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(GREEN, Color3.fromRGB(150, 255, 240))
	trail.Transparency = NumberSequence.new(0.55, 1)
	trail.LightEmission = 0.8
	trail.Lifetime = 0.5
	trail.Parent = hrp
end

local ghosts = {}
local function spawnGhost(player)
	if ghosts[player] then return end
	local pad = Workspace:WaitForChild("Checkpoints", 10)
	pad = pad and pad:WaitForChild("1", 10)
	if not pad then return end
	local desc = Instance.new("HumanoidDescription")
	for _, k in ipairs({ "HeadColor", "LeftArmColor", "RightArmColor", "TorsoColor", "LeftLegColor", "RightLegColor" }) do
		desc[k] = Color3.fromRGB(200, 255, 225)
	end
	local ok, rig = pcall(Players.CreateHumanoidModelFromDescription, Players, desc, Enum.HumanoidRigType.R15)
	if not ok or not rig then
		warn("[Insider] Could not build the Ghost companion: " .. tostring(rig))
		return
	end
	rig.Name = "Companion_Ghost_" .. player.UserId
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = player.DisplayName .. "'s Ghost"
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			d.Transparency = (d.Name == "HumanoidRootPart") and 1 or 0.55
			d.Material = Enum.Material.ForceField
		elseif d:IsA("Decal") then
			d.Transparency = 0.6
		end
	end
	-- float above a free corner of the spawn pad (the other companions use the far corners)
	local base = pad.Position + Vector3.new(pad.Size.X / 2 - 2.5, pad.Size.Y / 2 + 4, pad.Size.Z / 2 - 2.5)
	local face = CFrame.lookAt(base, Vector3.new(pad.Position.X, base.Y, pad.Position.Z))
	rig:PivotTo(face)
	rig.Parent = Workspace
	ghosts[player] = rig
	task.spawn(function()
		while rig.Parent do
			local t = os.clock()
			rig:PivotTo(face * CFrame.new(0, 0.6 * math.sin(t * 1.6), 0) * CFrame.Angles(0, 0.15 * math.sin(t * 0.7), 0))
			RunService.Heartbeat:Wait()
		end
	end)
end

local function grantPerks(player)
	-- wait until GameManager has restored saved coins, so it re-counts them at 2x
	player:WaitForChild("leaderstats", 15)
	player:SetAttribute("Insider", true)
	task.spawn(spawnGhost, player)
	if player.Character then task.spawn(addTrail, player.Character) end
end

-- Purchase prompt (score-gated) ---------------------------------------------------
local function offer(player)
	if GAMEPASS_ID == 0 or owns[player] then return end
	if (trust[player] or 0) < TRUST_NEEDED then return end
	MarketplaceService:PromptGamePassPurchase(player, GAMEPASS_ID)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
	if bought and passId == GAMEPASS_ID then
		owns[player] = true
		grantPerks(player)
	end
end)

-- Players -------------------------------------------------------------------------
local function setup(player)
	-- ownership, cached once on join
	local owned = false
	if GAMEPASS_ID ~= 0 then
		local ok, result = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, GAMEPASS_ID)
		owned = ok and result == true
	end
	owns[player] = owned
	player.CharacterAdded:Connect(function(character)
		if owns[player] then addTrail(character) end
	end)
	if owned then grantPerks(player) end

	loadTrust(player)

	-- automatic offer: only when a section is finished (Tower goes up), once per session
	local stats = player:WaitForChild("leaderstats", 15)
	local tower = stats and stats:WaitForChild("Tower", 5)
	if tower then
		local last = tower.Value
		tower.Changed:Connect(function(v)
			local up = v > last
			last = v
			if up and not offered[player] and player:GetAttribute("Floor") ~= 2 then
				offered[player] = true
				task.wait(2) -- let the checkpoint burst and story line play first
				offer(player)
			end
		end)
	end
end
Players.PlayerAdded:Connect(setup)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(setup, p) end
Players.PlayerRemoving:Connect(function(player)
	if ghosts[player] then ghosts[player]:Destroy() end
	ghosts[player], owns[player], trust[player], offered[player] = nil, nil, nil, nil
end)

-- Kiosk on the spawn pad: ask on purpose (still needs a trust score of 3)
task.spawn(function()
	local cps = Workspace:WaitForChild("Checkpoints", 20)
	local pad = cps and cps:WaitForChild("1", 20)
	if not pad or Workspace:FindFirstChild("InsiderKiosk") then return end
	local kiosk = Instance.new("Part")
	kiosk.Name = "InsiderKiosk"
	kiosk.Anchored, kiosk.CanCollide = true, false
	kiosk.Size = Vector3.new(1.5, 3, 1.5)
	kiosk.Position = pad.Position + Vector3.new(-pad.Size.X / 2 + 1.5, pad.Size.Y / 2 + 1.5, pad.Size.Z / 2 - 1.5)
	kiosk.Color, kiosk.Material = GREEN, Enum.Material.Neon
	kiosk.Transparency = 0.3
	kiosk.Parent = Workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = "The Insider", "Game pass", 0.3
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.Parent = kiosk
	prompt.Triggered:Connect(offer)
end)

if GAMEPASS_ID == 0 then
	print("FILL_ME_GAMEPASS_ID")
end
