--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Lunar")
local Command = Shared:WaitForChild("Command") :: RemoteEvent
local Snapshot = Shared:WaitForChild("Snapshot") :: RemoteEvent
local Board = require(Shared:WaitForChild("Board"))
local Rules = require(Shared:WaitForChild("HouseRules"))
local Match = require(script.Parent.Match)
local Profiles = require(script.Parent.Profiles)
Players.CharacterAutoLoads = false

local lobby: { Player } = {}
local hostId = 0
local mode = "Standard"
local presets: any = {}
local loaded = false
local online = false
local storage = "Loading"
local saved: any = nil
local state: Match.State? = nil
local serial = 0
local deadline = 0
local lastSave = 0
local autoAt = 0
local nextRequest: { [Player]: number } = {}
local generation = 0
local dirty = false
local graceUntil = 0

local function seat(id: number): number
	if state then
		for i, p in state.players do
			if p.id == id then
				return i
			end
		end
	end
	return 0
end
local function present(id: number): boolean
	for _, p in lobby do
		if p.UserId == id then
			return true
		end
	end
	return false
end

local function send(target: Player?, problem: string?)
	local roster = {}
	for i, p in lobby do
		if i <= 4 then
			table.insert(roster, { id = p.UserId, name = p.DisplayName })
		end
	end
	local view: any = nil
	if state then
		view = table.clone(state)
		view.decks = nil
		view.cards = nil
		view.tiles = nil
	end
	local packet = {
		roster = roster,
		host = if lobby[1] then lobby[1].UserId else 0,
		mode = mode,
		ready = loaded,
		rules = presets[mode],
		resume = if saved then saved.mode else nil,
		serial = serial,
		state = view,
		deadline = deadline,
		storage = storage,
		error = problem,
	}
	if target then
		Snapshot:FireClient(target, packet)
	else
		Snapshot:FireAllClients(packet)
	end
end

local function save()
	if not loaded then
		return
	end
	dirty = false
	lastSave = os.clock()
	local token = generation
	Profiles.save(hostId, presets, state or saved, online, function(ok: boolean)
		if token == generation then
			storage = if ok then "Saved" else "Save failed"
			if not ok then
				dirty = true
			end
			send()
		end
	end)
end

local function setup()
	generation += 1
	local token = generation
	hostId = if lobby[1] then lobby[1].UserId else 0
	saved = nil
	state = nil
	loaded = false
	dirty = false
	storage = "Loading"
	mode = "Standard"
	presets = { Standard = Rules.read("Standard", nil), Long = Rules.read("Long", nil) }
	serial += 1
	send()
	if not lobby[1] then
		return
	end
	task.spawn(function()
		local profile, connected = Profiles.load(hostId)
		if generation ~= token then
			return
		end
		online = connected
		storage = if online then "Cloud ready" else "Session only"
		saved = profile.match
		for name in presets do
			presets[name] = Rules.read(name, profile.presets and profile.presets[name])
		end
		loaded = true
		serial += 1
		send()
	end)
end

local function changed(reset: boolean)
	serial += 1
	dirty = true
	if reset then
		deadline = workspace:GetServerTimeNow() + 90
	end
	autoAt = os.clock() + 1.65
	local s = state
	if s and s.winner > 0 then
		saved = nil
		save()
	end
	send()
end

local function join(p: Player)
	if table.find(lobby, p) then
		return
	end
	table.insert(lobby, p)
	if #lobby == 1 and not state then
		setup()
	else
		send()
	end
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(p)
	nextRequest[p] = nil
	local idx = table.find(lobby, p)
	if not idx then
		return
	end
	table.remove(lobby, idx)
	if state then
		if #lobby == 0 then
			save()
			setup()
		else
			graceUntil = os.clock() + 12
			send()
		end
	elseif idx == 1 then
		if dirty then
			save()
		end
		setup()
	else
		send()
	end
end)
for _, p in Players:GetPlayers() do
	join(p)
end

Command.OnServerEvent:Connect(function(p: Player, version: any, a: any)
	if type(a) ~= "table" or type(a.kind) ~= "string" or not table.find(lobby, p) then
		return
	end
	local now = os.clock()
	if now < (nextRequest[p] or 0) then
		return
	end
	nextRequest[p] = now + 0.08
	local k = a.kind
	if k == "Sync" or serial ~= version or not loaded then
		send(p)
		return
	end
	local leader = p == lobby[1]
	local s = state
	if not s then
		if not leader then
			return
		end
		if k == "Mode" and (a.mode == "Standard" or a.mode == "Long") then
			mode = a.mode
		elseif k == "Toggle" and type(a.key) == "string" and presets[mode][a.key] ~= nil then
			presets[mode][a.key] = not presets[mode][a.key]
		elseif k == "Reset" then
			presets[mode] = Rules.read(mode, nil)
		elseif k == "Resume" and saved then
			for _, member in saved.players do
				if not member.bot and not present(member.id) then
					send(p, "All original pilots must rejoin first")
					return
				end
			end
			local restored = table.clone(saved)
			mode = restored.mode
			restored.tiles = Board.make(mode)
			restored.cards = Board.decks
			restored.route = {}
			restored.rules = Rules.read(mode, restored.rules)
			state = restored
			saved = nil
		elseif k == "Start" then
			local seats: { Match.Seat } = {}
			for i, person in lobby do
				if i <= 4 then
					table.insert(seats, { id = person.UserId, name = person.DisplayName, bot = false })
				end
			end
			if #seats == 1 then
				table.insert(seats, { id = -9999999, name = "Rover", bot = true })
			end
			state = Match.new(Board, mode, presets[mode], seats)
			saved = nil
		else
			return
		end
		changed(true)
		if state then
			save()
		end
		return
	end
	if k == "Lobby" and leader and s.winner > 0 then
		setup()
		return
	end
	local n = seat(p.UserId)
	if n == 0 then
		return
	end
	if k == "Save" and p.UserId == hostId and os.clock() - lastSave >= 10 then
		save()
		return
	end
	if workspace:GetServerTimeNow() >= deadline then
		send(p, "Turn time expired")
		return
	end
	local action: any = { kind = k, tile = a.tile }
	if type(a.offer) == "table" then
		local o = a.offer
		action.offer = { target = o.target, give = o.give, want = o.want, pay = o.pay, ask = o.ask }
	end
	local turn = s.turn
	local ok, why = Match.act(s, n, action)
	if ok then
		changed(turn ~= s.turn)
	else
		send(p, why)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.35)
		if dirty and os.clock() - lastSave > 60 then
			save()
		end
		local s = state
		if not s or s.winner > 0 or os.clock() < autoAt then
			continue
		end
		local who = if s.offer then s.offer.target else s.current
		local pilot = s.players[who]
		local absent = not present(pilot.id)
		local timeout = workspace:GetServerTimeNow() >= deadline
		if pilot.bot or (absent and os.clock() > graceUntil) or timeout then
			local turn = s.turn
			Match.auto(s, pilot.bot)
			changed(turn ~= s.turn)
		end
	end
end)
game:BindToClose(function()
	if dirty then
		save()
	end
	Profiles.flush()
end)
