-- ReferralSystem (Script) -> put in ServerScriptService
-- Friend referrals: if you join through a friend's invite, you AND the inviter both unlock the
-- neon companion skin (the companion statues glow neon for you; see TowerClient).
--
-- Detection: Player:GetJoinData().ReferredByPlayerId, which Roblox fills in when someone joins
-- from a friend's in-game invite (SocialService:PromptGameInvite) or invite link.
-- The unlock is saved in a DataStore so an inviter who isn't online still gets it next time.
-- (DataStores in Studio need Game Settings > Security > "Enable Studio Access to API Services".)
--
-- The client gets a RemoteEvent "ReferralBanner" telling it to show the invite banner.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local BANNER = "Invite a friend → both get a neon companion skin."
local ATTR = "NeonCompanion" -- player attribute the client reads

local banner = ReplicatedStorage:FindFirstChild("ReferralBanner")
if not banner then
	banner = Instance.new("RemoteEvent")
	banner.Name = "ReferralBanner"
	banner.Parent = ReplicatedStorage
end

local okStore, store = pcall(function()
	return DataStoreService:GetDataStore("NeonCompanionUnlocks")
end)
if not okStore then
	warn("[ReferralSystem] DataStore unavailable; unlocks last for this session only.")
	store = nil
end

local function saveUnlock(userId)
	if not store then return end
	local ok, err = pcall(function()
		store:SetAsync(tostring(userId), true)
	end)
	if not ok then
		warn("[ReferralSystem] Could not save unlock for " .. userId .. ": " .. tostring(err))
	end
end

local function loadUnlock(userId)
	if not store then return false end
	local ok, value = pcall(function()
		return store:GetAsync(tostring(userId))
	end)
	return ok and value == true
end

local function unlock(player)
	if player:GetAttribute(ATTR) then return end
	player:SetAttribute(ATTR, true)
	saveUnlock(player.UserId)
end

Players.PlayerAdded:Connect(function(player)
	if loadUnlock(player.UserId) then
		player:SetAttribute(ATTR, true)
	end

	local joinData = player:GetJoinData()
	local inviterId = joinData and joinData.ReferredByPlayerId
	if inviterId and inviterId ~= 0 and inviterId ~= player.UserId then
		unlock(player)
		local inviter = Players:GetPlayerByUserId(inviterId)
		if inviter then
			unlock(inviter)
		else
			saveUnlock(inviterId) -- they get it next time they play
		end
	end

	-- Show the invite banner once, after the onboarding hints have had their turn
	task.delay(45, function()
		if player.Parent then
			banner:FireClient(player, BANNER)
		end
	end)
end)
