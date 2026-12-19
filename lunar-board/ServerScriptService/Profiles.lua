--!strict
-- One slot per host. A checkpoint contains only plain numbers, booleans, strings and tables.
local Data = game:GetService("DataStoreService")
local Profiles = {}
local store: DataStore? = nil
if game.GameId ~= 0 then
	local ok, value = pcall(function()
		return Data:GetDataStore("LunarBoard_v1")
	end)
	if ok then
		store = value
	end
end
local busy: { [number]: boolean } = {}
local pending: { [number]: any } = {}
local cached: { [number]: any } = {}
local cloudReady: { [number]: boolean } = {}

function Profiles.load(id: number): (any, boolean)
	if cached[id] then
		return cached[id], cloudReady[id] == true
	end
	local db = store
	if not db or id <= 0 then
		return {}, false
	end
	local ok, data = pcall(function()
		return db:GetAsync("host_" .. id)
	end)
	if not ok then
		warn("Lunar Board cannot read saves. Using session settings.")
		return {}, false
	end
	return if type(data) == "table" and data.version == 1 then data else {}, true
end

function Profiles.save(id: number, presets: any, match: any, online: boolean, notify: (boolean) -> ())
	local checkpoint = nil :: any
	if match and match.winner == 0 then
		checkpoint = table.clone(match)
		for _, key in { "cards", "tiles", "offer", "route" } do
			checkpoint[key] = nil
		end
		checkpoint.players = {}
		for i, p in match.players do
			checkpoint.players[i] = table.clone(p)
		end
		checkpoint.lots = {}
		for i, l in match.lots do
			checkpoint.lots[i] = table.clone(l)
		end
		checkpoint.log = table.clone(match.log)
		checkpoint.decks =
			{ chance = table.clone(match.decks.chance), cache = table.clone(match.decks.cache) }
		checkpoint.dice = table.clone(match.dice)
	end
	local snapshot = {
		version = 1,
		at = DateTime.now().UnixTimestampMillis,
		presets = { Standard = table.clone(presets.Standard), Long = table.clone(presets.Long) },
		match = checkpoint,
	}
	cached[id] = snapshot
	cloudReady[id] = online
	local db = store
	if not db or not online or id <= 0 then
		return
	end
	pending[id] = snapshot
	if busy[id] then
		return
	end
	busy[id] = true
	task.spawn(function()
		while pending[id] do
			local data = pending[id]
			pending[id] = nil
			local ok = false
			for attempt = 1, 3 do
				ok = pcall(function()
					db:UpdateAsync("host_" .. id, function(old: any)
						if old and old.at and old.at > data.at then
							return nil
						end
						return data
					end)
				end)
				if ok then
					break
				end
				task.wait(attempt)
			end
			notify(ok)
		end
		busy[id] = nil
	end)
end

function Profiles.flush()
	local deadline = os.clock() + 23
	while next(busy) and os.clock() < deadline do
		task.wait(0.1)
	end
end
return Profiles
