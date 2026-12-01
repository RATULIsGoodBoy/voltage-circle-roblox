--!strict
-- Main.server.luau
-- Server bootstrapper for VOLTAGE CIRCLE v3.0 (Gold Master)
-- Enforces per-player RemoteEvent rate limiting, strict payload validation, OP eligibility checks,
-- and F2P Volts Cosmetics Shop routing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local MatchmakingService = require(script.Parent:WaitForChild("MatchmakingService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

-- 1. Create Remotes & Build 3D Neon Social Lobby + Spectator Sky-Bridge + 3 Voltage Arenas
local remotes = Remotes.Get()
local arenas, queuePads, lobbySpawn = ArenaBuilder.BuildWorld()

-- 2. Boot Player Data & Monetization
PlayerDataService.Init()
MonetizationService.Init()

-- 3. Wire Pre-Purchase Eligibility Gate & Robux Power Grant Callback -> Active Table Controller
MonetizationService.SetCanPurchaseCallback(function(player: Player, productKey: string): (boolean, string?)
	local ctrl = MatchmakingService.FindPlayerController(player)
	if not ctrl then
		return false, "Join an Arena match first to activate combat powers!"
	end
	if ctrl.CanUseMonetizationPower then
		return ctrl:CanUseMonetizationPower(player, productKey)
	end
	return true, nil
end)

MonetizationService.SetPowerGrantCallback(function(player: Player, productKey: string): boolean
	local ctrl = MatchmakingService.FindPlayerController(player)
	if not ctrl then
		return false
	end
	return ctrl:ApplyMonetizationPower(player, productKey)
end)

-- 4. Start Multi-Table Auto-Matchmaking
MatchmakingService.Init(arenas, queuePads, lobbySpawn)

-- 5. Anti-Exploit Sliding-Window Rate Limiter (max 8 actions/sec per player)
local actionWindows: { [number]: { count: number, resetAt: number } } = {}
Players.PlayerRemoving:Connect(function(player)
	actionWindows[player.UserId] = nil
end)

local function isRateAllowed(player: Player): boolean
	local now = os.clock()
	local w = actionWindows[player.UserId]
	if not w or now >= w.resetAt then
		actionWindows[player.UserId] = { count = 1, resetAt = now + 1.0 }
		return true
	end
	w.count += 1
	return w.count <= 8
end

local function isCleanShortString(v: any, maxLen: number): boolean
	return type(v) == "string" and #v > 0 and #v <= maxLen
end

-- 6. Route Client Actions securely on Server
remotes.PlayerAction.OnServerEvent:Connect(function(player: Player, payload: any)
	if not isRateAllowed(player) then
		return
	end
	if type(payload) ~= "table" or not isCleanShortString(payload.type, 32) then
		return
	end
	local act: string = payload.type
	if act == "AUTO_MATCH" then
		MatchmakingService.AutoMatch(player)
		return
	elseif act == "JOIN_QUEUE" and isCleanShortString(payload.modeId, 16) then
		MatchmakingService.JoinQueue(player, payload.modeId)
		return
	elseif act == "LEAVE_QUEUE" then
		MatchmakingService.LeaveQueue(player)
		return
	elseif act == "BUY_GAMEPASS" and isCleanShortString(payload.gamepassKey, 32) then
		MonetizationService.PromptGamepass(player, payload.gamepassKey)
		return
	elseif act == "BUY_GLOBAL_PRODUCT" and isCleanShortString(payload.productKey, 32) then
		if MonetizationService.IsGlobalProduct(payload.productKey) then
			MonetizationService.PromptProduct(player, payload.productKey)
		end
		return
	elseif act == "REQUEST_COSMETICS" then
		MatchmakingService.SendCosmeticSnapshot(player)
		return
	elseif act == "BUY_EQUIP_COSMETIC" and isCleanShortString(payload.category, 12) and isCleanShortString(payload.itemId, 32) then
		local isVip = MonetizationService.HasGamepass(player, "VIP_HIGH_VOLTAGE")
		local ok, msg = PlayerDataService.BuyOrEquipCosmetic(player, payload.category, payload.itemId, isVip)
		remotes.BannerToast:FireClient(
			player,
			msg,
			if ok then Color3.fromRGB(34, 197, 94) else Color3.fromRGB(249, 115, 22)
		)
		MatchmakingService.NotifyCosmeticChanged(player)
		return
	end

	local ctrl = MatchmakingService.FindPlayerController(player)
	if ctrl then
		ctrl:HandleClientAction(player, payload)
	end
end)

print("[VOLTAGE CIRCLE v3.0] Gold Master booted — 3 Arenas, Volts Cosmetics Shop, Capped OP Powers & Anti-Exploit Active!")
