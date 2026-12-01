--!strict
-- PlayerDataService.luau
-- Manages retry-hardened DataStore persistence (UpdateAsync), leaderstats (Wins, Streak, Volts),
-- 7-Day Login Streak rewards, bounded Receipt idempotency, and F2P Volts Cosmetics Shop state.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticCatalog = require(Shared:WaitForChild("CosmeticCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type PlayerProfile = {
	Wins: number,
	WinStreak: number,
	BestStreak: number,
	Volts: number,
	DailyStreak: number,
	LastLoginDay: number,
	FreeReviveTickets: number,
	UnlockedChairs: { [string]: boolean },
	UnlockedBeams: { [string]: boolean },
	EquippedChair: string,
	EquippedBeam: string,
	BoughtStarterPack: boolean,
	ProcessedReceipts: { [string]: boolean },
	ReceiptOrder: { string },
}

export type CosmeticSnapshot = {
	volts: number,
	wins: number,
	rankTitle: string,
	freeReviveTickets: number,
	equippedChair: string,
	equippedBeam: string,
	unlockedChairs: { [string]: boolean },
	unlockedBeams: { [string]: boolean },
}

-- Preserve exact v1 DataStore name for 100% backwards compatibility with existing profiles
local STORE_NAME = "VoltageCircle_PlayerProfiles_v1"
local profileStore: DataStore? = nil
pcall(function()
	profileStore = DataStoreService:GetDataStore(STORE_NAME)
end)

local PlayerDataService = {}
local profiles: { [number]: PlayerProfile } = {}
local dirtyProfiles: { [number]: boolean } = {}
local loadingProfiles: { [number]: boolean } = {}
local loadSucceeded: { [number]: boolean } = {}
local serverBoostEndsAt = 0

local function retryAsync(attempts: number, baseDelaySec: number, fn: () -> any): (boolean, any)
	local lastErr: any = nil
	for attempt = 1, attempts do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		lastErr = res
		if attempt < attempts then
			local backoff = baseDelaySec * (2 ^ (attempt - 1)) + (math.random() * 0.15)
			task.wait(backoff)
		end
	end
	return false, lastErr
end

local function defaultProfile(): PlayerProfile
	return {
		Wins = 0,
		WinStreak = 0,
		BestStreak = 0,
		Volts = 150,
		DailyStreak = 0,
		LastLoginDay = 0,
		FreeReviveTickets = 1, -- Every new player starts with 1 free Revive Ticket so they feel the comeback rush!
		UnlockedChairs = { CYBER_BLUE = true },
		UnlockedBeams = { PLASMA_RED = true },
		EquippedChair = "CYBER_BLUE",
		EquippedBeam = "PLASMA_RED",
		BoughtStarterPack = false,
		ProcessedReceipts = {},
		ReceiptOrder = {},
	}
end

local function normalizeProfile(profile: PlayerProfile)
	if type(profile.UnlockedChairs) ~= "table" then
		profile.UnlockedChairs = { CYBER_BLUE = true }
	end
	profile.UnlockedChairs.CYBER_BLUE = true

	if type(profile.UnlockedBeams) ~= "table" then
		profile.UnlockedBeams = { PLASMA_RED = true }
	end
	profile.UnlockedBeams.PLASMA_RED = true

	if not CosmeticCatalog.CHAIRS[profile.EquippedChair] or profile.UnlockedChairs[profile.EquippedChair] ~= true then
		profile.EquippedChair = "CYBER_BLUE"
	end
	if not CosmeticCatalog.BEAMS[profile.EquippedBeam] or profile.UnlockedBeams[profile.EquippedBeam] ~= true then
		profile.EquippedBeam = "PLASMA_RED"
	end

	if type(profile.ProcessedReceipts) ~= "table" then
		profile.ProcessedReceipts = {}
	end
	if type(profile.ReceiptOrder) ~= "table" then
		profile.ReceiptOrder = {}
		for id, done in pairs(profile.ProcessedReceipts) do
			if done then
				table.insert(profile.ReceiptOrder, id)
			end
		end
	end

	-- Prune receipt ring buffer to keep DataStore payloads compact
	local maxReceipts = GameConfig.MAX_PROCESSED_RECEIPTS or 200
	while #profile.ReceiptOrder > maxReceipts do
		local oldest = table.remove(profile.ReceiptOrder, 1)
		if oldest then
			profile.ProcessedReceipts[oldest] = nil
		end
	end
end

local function syncLeaderstats(player: Player, profile: PlayerProfile)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local wins = Instance.new("IntValue")
		wins.Name = "Wins"
		wins.Parent = ls

		local streak = Instance.new("IntValue")
		streak.Name = "Streak"
		streak.Parent = ls

		local volts = Instance.new("IntValue")
		volts.Name = "Volts"
		volts.Parent = ls
	end

	local winsVal = ls:FindFirstChild("Wins") :: IntValue?
	local streakVal = ls:FindFirstChild("Streak") :: IntValue?
	local voltsVal = ls:FindFirstChild("Volts") :: IntValue?
	if winsVal then
		winsVal.Value = profile.Wins
	end
	if streakVal then
		streakVal.Value = profile.WinStreak
	end
	if voltsVal then
		voltsVal.Value = profile.Volts
	end

	local rank = CosmeticCatalog.GetRankForWins(profile.Wins)
	player:SetAttribute("Volts", profile.Volts)
	player:SetAttribute("Wins", profile.Wins)
	player:SetAttribute("RankTitle", rank.title)
	player:SetAttribute("EquippedChair", profile.EquippedChair)
	player:SetAttribute("EquippedBeam", profile.EquippedBeam)
	player:SetAttribute("FreeReviveTickets", profile.FreeReviveTickets)
end

function PlayerDataService.LoadPlayer(player: Player): PlayerProfile
	local uid = player.UserId
	if profiles[uid] then
		return profiles[uid]
	end
	-- Coalesce concurrent LoadPlayer callers on a single in-flight fetch (fixes DATA-01 race)
	if loadingProfiles[uid] then
		local waitUntil = os.clock() + 8
		while loadingProfiles[uid] and player.Parent and os.clock() < waitUntil do
			task.wait(0.05)
		end
		if profiles[uid] then
			return profiles[uid]
		end
	end

	loadingProfiles[uid] = true
	local key = "p_" .. tostring(uid)
	local profile = defaultProfile()
	local fetchedOk = (profileStore == nil)

	if profileStore then
		local ok, saved = retryAsync(3, 0.4, function()
			return (profileStore :: DataStore):GetAsync(key)
		end)
		fetchedOk = ok
		if ok and type(saved) == "table" then
			for k, v in pairs(saved) do
				(profile :: any)[k] = v
			end
		end
	end

	loadingProfiles[uid] = nil
	if not player.Parent then
		return profile -- Player left mid-fetch: do not leak into profiles cache
	end

	loadSucceeded[uid] = fetchedOk
	normalizeProfile(profile)

	-- 7-Day Login Streak Retention Reward (100 -> 1,000 Volts + Day-7 Free Revive Ticket)
	local today = math.floor(os.time() / 86400)
	if profile.LastLoginDay ~= today then
		if profile.LastLoginDay == today - 1 then
			profile.DailyStreak = math.min(7, profile.DailyStreak + 1)
		else
			profile.DailyStreak = 1
		end
		profile.LastLoginDay = today
		local reward = GameConfig.DAILY_LOGIN_VOLTS[profile.DailyStreak] or 100
		profile.Volts += reward
		if profile.DailyStreak == 7 then
			profile.FreeReviveTickets += 1
		end
		dirtyProfiles[uid] = true

		task.delay(2.5, function()
			if player.Parent then
				local bonusSuffix = if profile.DailyStreak == 7 then " + 1 FREE REVIVE TICKET!" else "!"
				Remotes.Get().BannerToast:FireClient(
					player,
					string.format("🎁 DAY %d LOGIN STREAK! +%d VOLTS%s", profile.DailyStreak, reward, bonusSuffix),
					Color3.fromRGB(234, 179, 8)
				)
			end
		end)
	end

	profiles[uid] = profile
	syncLeaderstats(player, profile)
	return profile
end

function PlayerDataService.GetProfile(player: Player): PlayerProfile
	local p = profiles[player.UserId]
	if not p then
		return PlayerDataService.LoadPlayer(player)
	end
	return p
end

function PlayerDataService.GetCosmeticState(player: Player): CosmeticSnapshot
	local profile = PlayerDataService.GetProfile(player)
	local rank = CosmeticCatalog.GetRankForWins(profile.Wins)
	local chairsCopy: { [string]: boolean } = {}
	for id, owned in pairs(profile.UnlockedChairs) do
		if owned then
			chairsCopy[id] = true
		end
	end
	local beamsCopy: { [string]: boolean } = {}
	for id, owned in pairs(profile.UnlockedBeams) do
		if owned then
			beamsCopy[id] = true
		end
	end
	return {
		volts = profile.Volts,
		wins = profile.Wins,
		rankTitle = rank.title,
		freeReviveTickets = profile.FreeReviveTickets,
		equippedChair = profile.EquippedChair,
		equippedBeam = profile.EquippedBeam,
		unlockedChairs = chairsCopy,
		unlockedBeams = beamsCopy,
	}
end

function PlayerDataService.BuyOrEquipCosmetic(player: Player, category: string, itemId: string, isVip: boolean): (boolean, string)
	local profile = PlayerDataService.GetProfile(player)

	if category == "CHAIR" then
		local meta = CosmeticCatalog.CHAIRS[itemId]
		if not meta then
			return false, "Unknown Chair Skin."
		end
		local owned = profile.UnlockedChairs[itemId] == true or (meta.vipFree and isVip)
		if owned then
			profile.UnlockedChairs[itemId] = true
			profile.EquippedChair = itemId
			dirtyProfiles[player.UserId] = true
			syncLeaderstats(player, profile)
			return true, "Equipped " .. meta.name .. " Chair!"
		end
		if profile.Volts < meta.voltsCost then
			local shortfall = meta.voltsCost - profile.Volts
			return false, string.format("Need %d more Volts to unlock %s!", shortfall, meta.name)
		end
		profile.Volts -= meta.voltsCost
		profile.UnlockedChairs[itemId] = true
		profile.EquippedChair = itemId
		dirtyProfiles[player.UserId] = true
		syncLeaderstats(player, profile)
		return true, string.format("Unlocked & Equipped %s (-%d Volts)!", meta.name, meta.voltsCost)
	elseif category == "BEAM" then
		local meta = CosmeticCatalog.BEAMS[itemId]
		if not meta then
			return false, "Unknown Laser Beam Skin."
		end
		if profile.UnlockedBeams[itemId] == true then
			profile.EquippedBeam = itemId
			dirtyProfiles[player.UserId] = true
			syncLeaderstats(player, profile)
			return true, "Equipped " .. meta.name .. " Beam!"
		end
		if profile.Volts < meta.voltsCost then
			local shortfall = meta.voltsCost - profile.Volts
			return false, string.format("Need %d more Volts to unlock %s!", shortfall, meta.name)
		end
		profile.Volts -= meta.voltsCost
		profile.UnlockedBeams[itemId] = true
		profile.EquippedBeam = itemId
		dirtyProfiles[player.UserId] = true
		syncLeaderstats(player, profile)
		return true, string.format("Unlocked & Equipped %s (-%d Volts)!", meta.name, meta.voltsCost)
	end

	return false, "Invalid cosmetic category."
end

function PlayerDataService.IsServerBoostActive(): boolean
	return os.clock() < serverBoostEndsAt
end

function PlayerDataService.ActivateServerBoost(buyerName: string)
	local now = os.clock()
	local base = if serverBoostEndsAt > now then serverBoostEndsAt else now
	serverBoostEndsAt = base + GameConfig.SERVER_BOOST_DURATION_SEC
	local remotes = Remotes.Get()
	for _, p in ipairs(Players:GetPlayers()) do
		remotes.BannerToast:FireClient(
			p,
			"🎉 " .. buyerName .. " ACTIVATED 15-MIN SERVER-WIDE 2X VOLTS PARTY BOOST!",
			Color3.fromRGB(168, 85, 247)
		)
	end
end

function PlayerDataService.GrantStarterPack(player: Player): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile.BoughtStarterPack then
		return false -- Strictly one-time per player (Mandate GL-MON-03)
	end
	profile.BoughtStarterPack = true
	profile.FreeReviveTickets += 2
	profile.Volts += 1000
	profile.UnlockedChairs.MOLTEN_CORE = true
	profile.EquippedChair = "MOLTEN_CORE"
	dirtyProfiles[player.UserId] = true
	syncLeaderstats(player, profile)
	Remotes.Get().BannerToast:FireClient(
		player,
		"🎁 STARTER PACK UNLOCKED! +2 REVIVES · +1,000 VOLTS · MOLTEN CORE CHAIR!",
		Color3.fromRGB(34, 197, 94)
	)
	return true
end

function PlayerDataService.AddVolts(player: Player, amount: number, isVip: boolean?)
	if type(amount) ~= "number" or amount <= 0 or amount ~= amount or math.abs(amount) == math.huge then
		return
	end
	local profile = PlayerDataService.GetProfile(player)
	local mult = if isVip then GameConfig.VIP_VOLTS_MULTIPLIER else 1.0
	if PlayerDataService.IsServerBoostActive() then
		mult *= 2.0
	end
	profile.Volts += math.floor(amount * mult + 0.5)
	dirtyProfiles[player.UserId] = true
	syncLeaderstats(player, profile)
end

function PlayerDataService.ConsumeFreeReviveTicket(player: Player): boolean
	local profile = PlayerDataService.GetProfile(player)
	if profile.FreeReviveTickets <= 0 then
		return false
	end
	profile.FreeReviveTickets -= 1
	dirtyProfiles[player.UserId] = true
	syncLeaderstats(player, profile)
	return true
end

function PlayerDataService.AddFreeReviveTickets(player: Player, count: number)
	if type(count) ~= "number" or count <= 0 or count ~= count or math.abs(count) == math.huge then
		return
	end
	local profile = PlayerDataService.GetProfile(player)
	profile.FreeReviveTickets += math.floor(count)
	dirtyProfiles[player.UserId] = true
	syncLeaderstats(player, profile)
end

function PlayerDataService.RecordWin(player: Player, isVip: boolean?)
	local profile = PlayerDataService.GetProfile(player)
	profile.Wins += 1
	profile.WinStreak += 1
	if profile.WinStreak > profile.BestStreak then
		profile.BestStreak = profile.WinStreak
	end
	dirtyProfiles[player.UserId] = true
	PlayerDataService.AddVolts(player, GameConfig.VOLTS_PER_WIN, isVip)
	syncLeaderstats(player, profile)
end

function PlayerDataService.ResetStreak(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	profile.WinStreak = 0
	dirtyProfiles[player.UserId] = true
	syncLeaderstats(player, profile)
end

function PlayerDataService.HasProcessedReceipt(player: Player, purchaseId: string): boolean
	local profile = PlayerDataService.GetProfile(player)
	return profile.ProcessedReceipts[purchaseId] == true
end

function PlayerDataService.MarkReceiptProcessed(player: Player, purchaseId: string)
	local profile = PlayerDataService.GetProfile(player)
	if not profile.ProcessedReceipts[purchaseId] then
		profile.ProcessedReceipts[purchaseId] = true
		table.insert(profile.ReceiptOrder, purchaseId)
		normalizeProfile(profile)
		dirtyProfiles[player.UserId] = true
	end
end

function PlayerDataService.SavePlayer(player: Player): boolean
	local uid = player.UserId
	local profile = profiles[uid]
	if not profile or not profileStore then
		return false
	end
	-- Never overwrite remote DataStore with blank defaults if initial GetAsync failed (fixes DATA-01)
	if loadSucceeded[uid] == false then
		return false
	end
	normalizeProfile(profile)
	local key = "p_" .. tostring(uid)
	local ok = retryAsync(3, 0.4, function()
		return (profileStore :: DataStore):UpdateAsync(key, function(oldData: any)
			local merged: any = {}
			if type(oldData) == "table" then
				for k, v in pairs(oldData) do
					merged[k] = v
				end
			end
			for k, v in pairs(profile :: any) do
				merged[k] = v
			end
			-- Deep-copy receipts & order so UpdateAsync never aliases in-memory tables
			local receiptsCopy: { [string]: boolean } = {}
			local orderCopy: { string } = {}
			if type(oldData) == "table" and type(oldData.ProcessedReceipts) == "table" then
				for rId, done in pairs(oldData.ProcessedReceipts) do
					if done then
						receiptsCopy[rId] = true
						table.insert(orderCopy, rId)
					end
				end
			end
			for _, rId in ipairs(profile.ReceiptOrder) do
				if profile.ProcessedReceipts[rId] and not receiptsCopy[rId] then
					receiptsCopy[rId] = true
					table.insert(orderCopy, rId)
				end
			end
			local maxReceipts = GameConfig.MAX_PROCESSED_RECEIPTS or 200
			while #orderCopy > maxReceipts do
				local oldest = table.remove(orderCopy, 1)
				if oldest then
					receiptsCopy[oldest] = nil
				end
			end
			merged.ProcessedReceipts = receiptsCopy
			merged.ReceiptOrder = orderCopy
			return merged
		end)
	end)
	if ok then
		dirtyProfiles[uid] = nil
	end
	return ok
end

function PlayerDataService.Init()
	Players.PlayerAdded:Connect(function(player)
		PlayerDataService.LoadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		PlayerDataService.SavePlayer(player)
		local uid = player.UserId
		profiles[uid] = nil
		dirtyProfiles[uid] = nil
		loadingProfiles[uid] = nil
		loadSucceeded[uid] = nil
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(PlayerDataService.LoadPlayer, player)
	end

	-- Periodic background autosave for dirty profiles (every 90s)
	task.spawn(function()
		while true do
			task.wait(90)
			for _, player in ipairs(Players:GetPlayers()) do
				if dirtyProfiles[player.UserId] then
					PlayerDataService.SavePlayer(player)
				end
			end
		end
	end)

	-- Parallel BindToClose save barrier (stays well within Roblox's 30s shutdown window at 30 players!)
	game:BindToClose(function()
		local activePlayers = Players:GetPlayers()
		local remaining = #activePlayers
		for _, player in ipairs(activePlayers) do
			task.spawn(function()
				PlayerDataService.SavePlayer(player)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + 24
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
	end)
end

return PlayerDataService
