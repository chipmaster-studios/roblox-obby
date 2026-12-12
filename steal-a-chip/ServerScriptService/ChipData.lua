local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Data = {}
local leaseSeconds = 180
local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("StealAChip_v0")
	end)
	if ok then
		store = result
	else
		warn("Steal a Chip could not open its data store:", result)
	end
end

local function update(key, transform)
	if not store then
		return false, "Data store unavailable"
	end
	return pcall(function()
		return store:UpdateAsync(key, transform)
	end)
end

function Data.load(userId)
	local session = { key = tostring(userId), token = HttpService:GenerateGUID(false) }
	local ok, result = update(session.key, function(old)
		if type(old) == "table" and type(old.expires) == "number" and old.expires > os.time() then
			return nil
		end
		local record = type(old) == "table" and old or {}
		record.token = session.token
		record.expires = os.time() + leaseSeconds
		return record
	end)
	if ok and result and result.token == session.token then
		session.expires = result.expires
		return session, result
	end
	if not ok and RunService:IsStudio() then
		warn("Steal a Chip is using temporary Studio progress:", result)
		session.temporary = true
		return session, {}
	end
	if not ok then
		warn("Steal a Chip load failed for", userId, result)
	end
	return nil
end

function Data.newId()
	return HttpService:GenerateGUID(false)
end

-- One key per chip arbitrates ownership. The version also distinguishes a chip
-- returning to a previous owner from that owner's stale slot entry.
function Data.ownsChip(session, chip)
	if session.temporary then
		return true, true
	end
	local owns
	local ok = update("c:" .. chip.id, function(old)
		if os.time() >= session.expires then
			owns = nil
			return nil
		end
		owns = if old then old.owner == session.key and old.version == chip.version
			else chip.version == chip.id
		-- Fence off an interrupted delivery before using either slot entry.
		if old and old.pending and (owns or old.pending == chip.version) then
			old.pending = nil
			return old
		end
		return nil
	end)
	return ok and owns ~= nil, owns
end

function Data.reserveTransfer(source, chip, version)
	local ok, result = update("c:" .. chip.id, function(old)
		if os.time() >= source.expires then
			return nil
		end
		local record = old or { owner = source.key, version = chip.id }
		if record.owner ~= source.key or record.version ~= chip.version then
			return nil
		end
		record.pending = version
		return record
	end)
	if not ok then
		warn("Steal a Chip ownership reservation failed:", result)
	end
	return ok and result ~= nil
end

function Data.commitTransfer(source, destination, chip, version, canCommit)
	local ok, result = update("c:" .. chip.id, function(old)
		if os.time() >= math.min(source.expires, destination.expires)
			or not old or old.pending ~= version or not canCommit() then
			return nil
		end
		return { owner = destination.key, version = version }
	end)
	if not ok then
		warn("Steal a Chip ownership commit failed:", result)
	end
	return ok, ok and result ~= nil
end

function Data.release(session)
	if session.temporary then
		return
	end
	update(session.key, function(old)
		if type(old) == "table" and old.token == session.token then
			old.token = nil
			old.expires = 0
			return old
		end
		return nil
	end)
end

function Data.save(session, snapshot, release)
	if session.temporary then
		return true
	end
	local ok, result = update(session.key, function(old)
		if type(old) ~= "table" or old.token ~= session.token or old.expires <= os.time() then
			return nil
		end
		local record = {
			cash = snapshot.cash,
			chips = snapshot.chips,
			expires = if release then 0 else os.time() + leaseSeconds,
		}
		if not release then
			record.token = session.token
		end
		return record
	end)
	if ok and result then
		session.expires = result.expires
		return true
	end
	warn("Steal a Chip save failed for", session.key, result)
	return false
end

return Data
