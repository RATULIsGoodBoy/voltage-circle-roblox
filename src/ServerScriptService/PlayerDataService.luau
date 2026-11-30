--!strict
-- PlayerDataService.luau
-- Manages DataStore persistence, leaderstats (Wins, Streak, Volts), and Daily Login Streak rewards

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
	EquippedChair: string,
	EquippedBeam: string,
	BoughtStarterPack: boolean,
	ProcessedReceipts: { [string]: boolean },
}

local STORE_NAME = "VoltageCircle_PlayerProfiles_v1"
local profileStore: DataStore? = nil
pcall(function()
	profileStore = DataStoreService:GetDataStore(STORE_NAME)
end)

local PlayerDataService = {}
local profiles: { [number]: PlayerProfile } = {}
local serverBoostEndsAt = 0

local function defaultProfile(): PlayerProfile
	return {
		Wins = 0,
		WinStreak = 0,
		BestStreak = 0,
		Volts = 150,
		DailyStreak = 0,
		LastLoginDay = 0,
		FreeReviveTickets = 1, -- Give every new player 1 free Revive Ticket so they feel the rush first!
		UnlockedChairs = { CYBER_BLUE = true },
		EquippedChair = "CYBER_BLUE",
		EquippedBeam = "PLASMA_RED",
		BoughtStarterPack = false,
		ProcessedReceipts = {},
	}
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
end

function PlayerDataService.LoadPlayer(player: Player): PlayerProfile
	local key = "p_" .. tostring(player.UserId)
	local profile = defaultProfile()

	if profileStore then
		local ok, saved = pcall(function()
			return (profileStore :: DataStore):GetAsync(key)
		end)
		if ok and type(saved) == "table" then
			for k, v in pairs(saved) do
				(profile :: any)[k] = v
			end
		end
	end

	-- Daily Login Streak Reward (huge retention boost for 300+ CCU!)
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

		task.delay(2.5, function()
			if player.Parent then
				Remotes.Get().BannerToast:FireClient(
					player,
					string.format("🎁 DAY %d LOGIN STREAK! +%d VOLTS!", profile.DailyStreak, reward),
					Color3.fromRGB(234, 179, 8)
				)
			end
		end)
	end

	profiles[player.UserId] = profile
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
	profile.BoughtStarterPack = true
	profile.FreeReviveTickets += 2
	profile.Volts += 1000
	profile.UnlockedChairs.MOLTEN_CORE = true
	profile.EquippedChair = "MOLTEN_CORE"
	syncLeaderstats(player, profile)
	Remotes.Get().BannerToast:FireClient(
		player,
		"🎁 STARTER PACK UNLOCKED! +2 REVIVES · +1,000 VOLTS · MOLTEN CORE CHAIR!",
		Color3.fromRGB(34, 197, 94)
	)
	return true
end

function PlayerDataService.AddVolts(player: Player, amount: number, isVip: boolean?)
	local profile = PlayerDataService.GetProfile(player)
	local mult = if isVip then GameConfig.VIP_VOLTS_MULTIPLIER else 1.0
	if PlayerDataService.IsServerBoostActive() then
		mult *= 2.0
	end
	profile.Volts += math.floor(amount * mult + 0.5)
	syncLeaderstats(player, profile)
end

function PlayerDataService.RecordWin(player: Player, isVip: boolean?)
	local profile = PlayerDataService.GetProfile(player)
	profile.Wins += 1
	profile.WinStreak += 1
	if profile.WinStreak > profile.BestStreak then
		profile.BestStreak = profile.WinStreak
	end
	PlayerDataService.AddVolts(player, GameConfig.VOLTS_PER_WIN, isVip)
	syncLeaderstats(player, profile)
end

function PlayerDataService.ResetStreak(player: Player)
	local profile = PlayerDataService.GetProfile(player)
	profile.WinStreak = 0
	syncLeaderstats(player, profile)
end

function PlayerDataService.HasProcessedReceipt(player: Player, purchaseId: string): boolean
	local profile = PlayerDataService.GetProfile(player)
	return profile.ProcessedReceipts[purchaseId] == true
end

function PlayerDataService.MarkReceiptProcessed(player: Player, purchaseId: string)
	local profile = PlayerDataService.GetProfile(player)
	profile.ProcessedReceipts[purchaseId] = true
end

function PlayerDataService.SavePlayer(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not profileStore then
		return
	end
	local key = "p_" .. tostring(player.UserId)
	pcall(function()
		(profileStore :: DataStore):SetAsync(key, profile)
	end)
end

function PlayerDataService.Init()
	Players.PlayerAdded:Connect(function(player)
		PlayerDataService.LoadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		PlayerDataService.SavePlayer(player)
		profiles[player.UserId] = nil
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(PlayerDataService.LoadPlayer, player)
	end

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			PlayerDataService.SavePlayer(player)
		end
	end)
end

return PlayerDataService
