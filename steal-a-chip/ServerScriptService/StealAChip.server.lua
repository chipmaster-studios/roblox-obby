local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("ChipConfig"))
local World = require(script.Parent:WaitForChild("ChipWorld"))
local Data = require(script.Parent:WaitForChild("ChipData"))

local arena, plots = World.build()
local intent = Instance.new("RemoteEvent")
intent.Name = "ChipIntent"
local states = {}
local actions = {}
local offers = {}
local random = Random.new()
local shuttingDown = false
local pendingLeaves = 0

local function now()
	return workspace:GetServerTimeNow()
end

local function notify(state, message)
	if state.ready and not state.saveFailed and state.player.Parent == Players then
		intent:FireClient(state.player, message)
	end
end

local function rootOf(state)
	local character = state.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if state.ready and not state.saveFailed and state.player.Parent == Players
		and state.activeCharacter == character
		and (state.session.temporary or os.time() < state.session.expires)
		and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root, humanoid
	end
end

local function emptySlot(state)
	for slot = 1, Config.Slots do
		if not state.slots[slot] then
			return slot
		end
	end
end

local function income(state)
	local total = 0
	for _, chip in pairs(state.slots) do
		if not chip.carrier then
			total += Config.Rarities[chip.rarity].Income
		end
	end
	return total
end

local function sync(state)
	state.player:SetAttribute("ChipCash", state.cash)
	state.player:SetAttribute("ChipIncome", income(state))
	state.player:SetAttribute("ChipLockedUntil", state.lockedUntil)
	state.player:SetAttribute("ChipLockReadyAt", state.lockReadyAt)
	state.player:SetAttribute("ChipCarrying", state.carry ~= nil)
end

local function setGate(state, closed)
	local gate = state.plot.gate
	gate.CanCollide = closed
	gate.CanQuery = closed
	gate.Transparency = if closed then 0.28 else 1
	state.plot.folder:SetAttribute("Locked", closed)
end

local function addAction(parent, kind, label, object, owner)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ChipAction"
	prompt.ActionText = label
	prompt.ObjectText = object
	prompt.MaxActivationDistance = if kind == "Steal" then 6 else 8
	prompt.HoldDuration = if kind == "Steal" then Config.StealHold else 0
	prompt.KeyboardKeyCode = if kind == "Tag" then Enum.KeyCode.F elseif kind == "Lock" then Enum.KeyCode.Q else Enum.KeyCode.E
	prompt.GamepadKeyCode = if kind == "Tag" then Enum.KeyCode.ButtonY elseif kind == "Lock" then Enum.KeyCode.ButtonX else Enum.KeyCode.ButtonA
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt:SetAttribute("Kind", kind)
	prompt:SetAttribute("Owner", owner and owner.player.UserId)
	local action = { prompt = prompt, kind = kind, part = parent, owner = owner }
	actions[prompt] = action
	prompt.Parent = parent
	return action
end

local function removeAction(action)
	actions[action.prompt] = nil
	action.prompt:Destroy()
end

local function placeChip(owner, slot, rarity, model, id, version)
	local pad = owner.plot.pads[slot]
	local cf = pad.CFrame * CFrame.new(0, 0.38, 0)
	model = model or World.chip(owner.plot.folder, cf, Config.Rarities[rarity])
	model:PivotTo(cf)
	model.Parent = owner.plot.folder

	id = id or Data.newId()
	local chip = { rarity = rarity, model = model, slot = slot, owner = owner, id = id, version = version or id }
	chip.action = addAction(model.PrimaryPart, "Steal", "Lift chip", Config.Rarities[rarity].Name, owner)
	chip.action.chip = chip
	owner.slots[slot] = chip
	return chip
end

local function endCarry(state, destination, version)
	local carry = state.carry
	if not carry then
		return
	end
	if carry.delivering then
		carry.cancelled = true
		return
	end
	local chip = carry.chip
	local owner = chip.owner
	state.carry = nil
	chip.carrier = nil
	removeAction(carry.tag)
	if carry.humanoid.Parent then
		carry.humanoid.WalkSpeed = carry.speed
	end

	if destination then
		owner.slots[chip.slot] = nil
		placeChip(state, destination, chip.rarity, chip.model, chip.id, version)
		notify(state, "Chip delivered")
		notify(owner, "Your chip was taken")
	else
		placeChip(owner, chip.slot, chip.rarity, chip.model, chip.id, chip.version)
		notify(owner, "Your chip returned")
	end
	sync(owner)
	sync(state)
	return true
end

local function inside(plot, position)
	local offset = plot.origin:PointToObjectSpace(position)
	return math.abs(offset.X) < 16 and math.abs(offset.Z) < 15 and offset.Y > 0 and offset.Y < 11
end

-- Check server-observed position and line of sight for every client intent.
local function canReach(state, action)
	local root = rootOf(state)
	if not root or not action.part:IsDescendantOf(workspace) then
		return false
	end
	local target = action.part.Position
	local delta = target - root.Position
	if not (delta.Magnitude <= action.prompt.MaxActivationDistance + 0.5) then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { arena }
	params.RespectCanCollide = true
	params.CollisionGroup = state.plot.ownerGroup
	-- Fixed pads and chip parts are noncollidable, so the cast tests solid geometry.
	local hit = workspace:Raycast(root.Position, delta, params)
	return hit == nil or hit.Instance == action.part
end

local function canSteal(state, action)
	local owner, chip = action.owner, action.chip
	local root = rootOf(state)
	return owner ~= state and owner.ready and not owner.saveFailed and not owner.transfer
		and not state.transfer and not state.carry and emptySlot(state)
		and owner.slots[chip.slot] == chip and not chip.carrier
		and now() >= owner.lockedUntil and now() >= owner.protectedUntil
		and now() >= owner.stealReadyAt and root and inside(owner.plot, root.Position)
		and canReach(state, action)
end

local function startCarry(state, action)
	local chip = action.chip
	local owner = chip.owner
	local root, humanoid = rootOf(state)
	owner.stealReadyAt = now() + Config.StealCooldown
	chip.carrier = state
	removeAction(action)
	chip.action = nil
	chip.model.Parent = arena
	local head = state.player.Character:FindFirstChild("Head") or root
	chip.model:PivotTo(CFrame.new(head.Position + Vector3.new(0, 1.8, 0)))
	local tag = addAction(chip.model.PrimaryPart, "Tag", "Tag carrier", "Recover your chip", owner)
	tag.carrier = state
	state.carry = { chip = chip, tag = tag, humanoid = humanoid, speed = humanoid.WalkSpeed,
		lastPosition = root.Position, travelBudget = 8 }
	humanoid.WalkSpeed = state.carry.speed * Config.CarrySpeed
	sync(state)
	sync(owner)
	notify(state, "Carry the chip to an empty pad in your base")
	notify(owner, "Chip lifted! Tag the carrier to recover it")
end

local function pickRarity()
	local roll = random:NextInteger(1, 100)
	for index, rarity in ipairs(Config.Rarities) do
		roll -= rarity.Odds
		if roll <= 0 then
			return index
		end
	end
	return #Config.Rarities
end

local function discardOffer(offer)
	offers[offer] = nil
	removeAction(offer.action)
	offer.model:Destroy()
end

local function spawnOffer()
	local rarity = pickRarity()
	local info = Config.Rarities[rarity]
	local model = World.chip(arena, CFrame.new(-25, 1.12, 0), info)
	local sign = World.sign(model, "Price", Vector3.new(-25, 3, 0),
		string.format("%s  $%d", info.Name, info.Price), info.Color)
	sign.Parent.MaxDistance = 25
	sign.TextSize = 14
	local action = addAction(model.PrimaryPart, "Buy", "Buy chip", info.Name .. "  $" .. info.Price)
	local offer = { model = model, action = action, rarity = rarity, started = now() }
	action.offer = offer
	offers[offer] = true
end

local function complete(state, action)
	if not canReach(state, action) then
		return
	end
	if action.kind == "Buy" then
		local offer = action.offer
		if not offers[offer] or now() - offer.started >= Config.OfferLifetime or state.carry then
			return
		end
		local slot = emptySlot(state)
		local info = Config.Rarities[offer.rarity]
		if not slot or state.cash < info.Price then
			notify(state, if slot then "You need more Cash" else "All eight slots are full")
			return
		end
		state.cash -= info.Price
		placeChip(state, slot, offer.rarity)
		discardOffer(offer)
		sync(state)
	elseif action.kind == "Lock" and action.owner == state and now() >= state.lockReadyAt then
		state.lockedUntil = now() + Config.LockDuration
		state.lockReadyAt = state.lockedUntil + Config.LockCooldown
		setGate(state, true)
		sync(state)
	elseif action.kind == "Tag" and action.owner == state then
		local carrier = action.carrier
		local root = rootOf(carrier)
		if root and carrier.carry and carrier.carry.tag == action then
			local ownRoot = rootOf(state)
			if ownRoot and (root.Position - ownRoot.Position).Magnitude <= action.prompt.MaxActivationDistance then
				if endCarry(carrier) then
					notify(carrier, "The owner recovered their chip")
				end
			end
		end
	end
end

intent.OnServerEvent:Connect(function(player, phase, prompt)
	local state = states[player]
	if not state or not state.ready or state.saveFailed or shuttingDown then
		return
	end
	local t = now()
	state.intentTokens = math.min(20, state.intentTokens + (t - state.intentAt) * 20)
	state.intentAt = t
	if state.intentTokens < 1 then
		return
	end
	state.intentTokens -= 1
	if (phase ~= "Begin" and phase ~= "Cancel" and phase ~= "Finish")
		or typeof(prompt) ~= "Instance" or not prompt:IsA("ProximityPrompt") then
		return
	end
	local action = actions[prompt]
	if not action or (state.transfer and action.kind ~= "Tag") then
		return
	end
	if phase == "Begin" and action.kind == "Steal" and canSteal(state, action) then
		state.hold = { action = action, started = t }
	elseif phase == "Cancel" and state.hold and state.hold.action == action then
		state.hold = nil
	elseif phase == "Finish" then
		if action.kind ~= "Steal" then
			complete(state, action)
			return
		end
		local hold = state.hold
		if hold and hold.action == action and t - hold.started <= Config.StealHold + 1 then
			-- Allow a small difference in packet arrival times without shortening the server hold.
			if t - hold.started >= Config.StealHold - 0.2 then
				hold.finished = true
			end
		end
	end
end)
intent.Parent = ReplicatedStorage

local function snapshot(state)
	local chips = {}
	for slot, chip in pairs(state.slots) do
		chips[tostring(slot)] = { id = chip.id, version = chip.version, rarity = chip.rarity }
	end
	return { cash = state.cash, chips = chips }
end

local function save(state, record, release)
	while state.saving do
		task.wait()
	end
	state.saving = true
	local saved = Data.save(state.session, record, release)
	state.saving = false
	return saved
end

local function onPad(state, slot, position)
	local offset = state.plot.pads[slot].CFrame:PointToObjectSpace(position)
	return not state.slots[slot] and inside(state.plot, position)
		and math.abs(offset.X) <= 2.75 and math.abs(offset.Z) <= 2.75 and offset.Y >= 0 and offset.Y <= 5
end

local function deliver(state, slot)
	local carry = state.carry
	local chip = carry.chip
	local owner = chip.owner
	if owner.transfer or state.transfer or owner.saving or state.saving then
		return
	end
	if owner.saveFailed or not owner.ready or owner.session.temporary ~= state.session.temporary then
		endCarry(state)
		return
	end
	if state.session.temporary then
		endCarry(state, slot, chip.version)
		return
	end

	owner.transfer = true
	state.transfer = true
	carry.delivering = true
	local version = Data.newId()
	local function canCommit()
		local root, humanoid = rootOf(state)
		return not shuttingDown and not carry.cancelled and owner.ready and root
			and humanoid == carry.humanoid and onPad(state, slot, root.Position)
	end

	-- Checkpoint the source, then stage the destination slot. Only the chip
	-- key's final update makes that staged entry visible on a future load.
	local ok = save(owner, snapshot(owner), false)
	local committed
	if ok and canCommit() then
		ok = Data.reserveTransfer(owner.session, chip, version)
	end
	if ok and canCommit() then
		local record = snapshot(state)
		record.chips[tostring(slot)] = { id = chip.id, version = version, rarity = chip.rarity }
		ok = save(state, record, false)
		if ok then
			ok, committed = Data.commitTransfer(owner.session, state.session, chip, version, canCommit)
		end
	end
	if not ok then
		-- A failed request can have written. Keep both checkpoints for recovery.
		owner.saveFailed = true
		state.saveFailed = true
	end
	carry.delivering = false
	endCarry(state, if committed then slot else nil, version)
	owner.transfer = false
	state.transfer = false
	if not ok then
		for _, participant in ipairs({ owner, state }) do
			if participant.ready then
				participant.player:Kick("Your foundry transfer could not be verified. Please rejoin shortly.")
			end
		end
	end
end

local function setupCharacter(state, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root or not state.ready or state.player.Character ~= character then
		return
	end
	local function assignGroup(instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = state.plot.ownerGroup
		end
	end
	character.DescendantAdded:Connect(assignGroup)
	for _, instance in ipairs(character:GetDescendants()) do
		assignGroup(instance)
	end
	character:PivotTo(state.plot.spawn)
	state.activeCharacter = character
	humanoid.Died:Connect(function()
		if state.player.Character == character then
			state.hold = nil
			endCarry(state)
		end
	end)
end

local function join(player)
	if shuttingDown or states[player] then
		return
	end
	local plot
	for _, candidate in ipairs(plots) do
		if not candidate.state then
			plot = candidate
			break
		end
	end
	if not plot then
		player:Kick("All eight foundry plots are occupied.")
		return
	end
	local joinedAt = now()
	local state = { player = player, plot = plot, slots = {}, intentAt = joinedAt, intentTokens = 20 }
	plot.state = state
	states[player] = state
	local session, record = Data.load(player.UserId)
	if not session then
		if states[player] == state then
			player:Kick("Your foundry save is unavailable. Please rejoin shortly.")
		end
		return
	end
	local loaded = {}
	if type(record.chips) == "table" then
		for slot = 1, Config.Slots do
			local entry = record.chips[tostring(slot)]
			if type(entry) == "number" and Config.Rarities[entry] then
				-- Legacy saves stored only the rarity in each slot.
				loaded[slot] = { rarity = entry }
			elseif type(entry) == "table" and type(entry.rarity) == "number" and Config.Rarities[entry.rarity]
				and type(entry.id) == "string" and type(entry.version) == "string" then
				local verified, owns = Data.ownsChip(session, entry)
				if not verified then
					Data.release(session)
					if states[player] == state then
						player:Kick("Your foundry chips could not be verified. Please rejoin shortly.")
					end
					return
				end
				if owns then
					loaded[slot] = entry
				end
			end
		end
	end
	if states[player] ~= state or shuttingDown or (not session.temporary and os.time() >= session.expires) then
		Data.release(session)
		if states[player] == state then
			player:Kick("Your foundry save is unavailable. Please rejoin shortly.")
		end
		return
	end
	state.session = session
	state.cash = Config.StartingCash
	if type(record.cash) == "number" and record.cash >= 0 and record.cash < math.huge then
		state.cash = math.floor(record.cash)
	end
	local seen = {}
	for slot = 1, Config.Slots do
		local chip = loaded[slot]
		if chip and (not chip.id or not seen[chip.id]) then
			local placed = placeChip(state, slot, chip.rarity, nil, chip.id, chip.version)
			seen[placed.id] = true
		end
	end
	state.protectedUntil = joinedAt + Config.SpawnProtection
	state.lockedUntil = state.protectedUntil
	state.lockReadyAt = state.protectedUntil
	state.stealReadyAt = 0
	state.ready = true
	plot.label.Text = player.DisplayName .. " • Base " .. plot.index
	state.lockAction = addAction(plot.button, "Lock", "Lock base", "Lock Gate", state)
	setGate(state, now() < state.lockedUntil)
	sync(state)

	player.CharacterAdded:Connect(function(character)
		setupCharacter(state, character)
	end)
	player.CharacterRemoving:Connect(function(character)
		if state.activeCharacter == character then
			state.activeCharacter = nil
			state.hold = nil
			endCarry(state)
		end
	end)
	if player.Character then
		task.spawn(setupCharacter, state, player.Character)
	end
end

local function leave(player)
	local state = states[player]
	if not state then
		return
	end
	pendingLeaves += 1
	states[player] = nil
	state.ready = false
	while state.transfer do
		task.wait()
	end
	endCarry(state)
	-- Return chips being carried away from this plot before taking its save snapshot.
	for _, chip in pairs(state.slots) do
		if chip.carrier then
			endCarry(chip.carrier)
		end
	end
	local record = state.session and snapshot(state)
	for _, chip in pairs(state.slots) do
		removeAction(chip.action)
		chip.model:Destroy()
	end
	if state.lockAction then
		removeAction(state.lockAction)
	end
	setGate(state, false)
	state.plot.label.Text = "Unassigned plot"
	state.plot.state = nil
	if state.saveFailed then
		Data.release(state.session)
	elseif state.session then
		for attempt = 1, 3 do
			if save(state, record, true) then
				break
			end
			if attempt < 3 then
				task.wait(attempt)
			end
		end
	end
	pendingLeaves -= 1
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(join, player)
end

local nextOffer = 0
local nextIncome = now() + 1
RunService.Heartbeat:Connect(function(dt)
	if shuttingDown then
		return
	end
	local t = now()
	if t >= nextOffer then
		nextOffer = t + Config.OfferInterval
		spawnOffer()
	end
	for offer in pairs(offers) do
		local progress = (t - offer.started) / Config.OfferLifetime
		if progress >= 1 then
			discardOffer(offer)
		else
			offer.model:PivotTo(CFrame.new(-25 + 50 * progress, 1.12, 0))
		end
	end

	local pay = t >= nextIncome
	local seconds = if pay then math.floor(t - nextIncome) + 1 else 0
	nextIncome += seconds
	for _, state in pairs(states) do
		if not state.ready or state.saveFailed then
			continue
		end
		if state.plot.gate.CanCollide and t >= state.lockedUntil then
			setGate(state, false)
		end
		local hold = state.hold
		if hold then
			local action = hold.action
			local elapsed = t - hold.started
			if actions[action.prompt] ~= action or elapsed > Config.StealHold + 1 or not canSteal(state, action) then
				state.hold = nil
			elseif hold.finished and elapsed >= Config.StealHold then
				state.hold = nil
				startCarry(state, action)
			end
		end

		local carry = state.carry
		if carry then
			local root, humanoid = rootOf(state)
			if not root or humanoid ~= carry.humanoid then
				endCarry(state)
			else
				local step = root.Position - carry.lastPosition
				carry.lastPosition = root.Position
				carry.travelBudget = math.min(8, carry.travelBudget + dt * (carry.speed * Config.CarrySpeed + 2))
					- Vector2.new(step.X, step.Z).Magnitude
				if not (carry.travelBudget >= 0) then
					endCarry(state)
				else
					local head = state.player.Character:FindFirstChild("Head") or root
					carry.chip.model:PivotTo(CFrame.new(head.Position + Vector3.new(0, 1.8, 0)))
					if not state.transfer and inside(state.plot, root.Position) then
						for index in ipairs(state.plot.pads) do
							if onPad(state, index, root.Position) then
								task.spawn(deliver, state, index)
								break
							end
						end
					end
				end
			end
		end
		if pay then
			state.cash += income(state) * seconds
			state.player:SetAttribute("ChipCash", state.cash)
		end
	end
end)

task.spawn(function()
	while not shuttingDown do
		task.wait(45)
		for _, state in pairs(states) do
			if not shuttingDown and state.ready and not state.saving and not state.transfer
				and not state.saveFailed and not state.session.temporary then
				task.spawn(function()
					local saved = save(state, snapshot(state), false)
					if not saved and state.ready and os.time() + 45 >= state.session.expires then
						state.player:Kick("Your foundry save connection was lost. Please rejoin shortly.")
					end
				end)
			end
		end
	end
end)

game:BindToClose(function()
	shuttingDown = true
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(leave, player)
	end
	while pendingLeaves > 0 do
		task.wait()
	end
end)
