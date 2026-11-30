--!strict
-- Main.server.luau
-- Server bootstrapper for VOLTAGE CIRCLE (Roblox Multi-Table Survival Arena)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local MatchmakingService = require(script.Parent:WaitForChild("MatchmakingService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

-- 1. Create Remotes & Build 3D Lobby + 3 Voltage Arenas
local remotes = Remotes.Get()
local arenas, queuePads, lobbySpawn = ArenaBuilder.BuildWorld()

-- 2. Boot Player Data & Monetization
PlayerDataService.Init()
MonetizationService.Init()

-- 3. Wire Robux Power Grant Callback -> Active Table Controller
MonetizationService.SetPowerGrantCallback(function(player: Player, productKey: string): boolean
	local ctrl = MatchmakingService.FindPlayerController(player)
	if not ctrl then
		return false
	end
	return ctrl:ApplyMonetizationPower(player, productKey)
end)

-- 4. Start Multi-Table Auto-Matchmaking
MatchmakingService.Init(arenas, queuePads, lobbySpawn)

-- 5. Route Client Actions securely on Server
remotes.PlayerAction.OnServerEvent:Connect(function(player: Player, payload: any)
	if type(payload) ~= "table" then
		return
	end
	local act = payload.type
	if act == "AUTO_MATCH" then
		MatchmakingService.AutoMatch(player)
		return
	elseif act == "JOIN_QUEUE" and type(payload.modeId) == "string" then
		MatchmakingService.JoinQueue(player, payload.modeId)
		return
	elseif act == "LEAVE_QUEUE" then
		MatchmakingService.LeaveQueue(player)
		return
	elseif act == "BUY_GAMEPASS" and type(payload.gamepassKey) == "string" then
		MonetizationService.PromptGamepass(player, payload.gamepassKey)
		return
	end

	local ctrl = MatchmakingService.FindPlayerController(player)
	if ctrl then
		ctrl:HandleClientAction(player, payload)
	end
end)

print("[VOLTAGE CIRCLE] Server booted cleanly — 3 Arenas + Auto-Matchmaking + Monetization ready!")
