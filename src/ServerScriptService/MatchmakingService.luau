--!strict
-- MatchmakingService.luau
-- Dual-Layer Auto-Matchmaking built for 300+ CCU liquidity:
-- 1. In-Server Instant Queue Pads & Auto-Play Button (8s countdown + automatic R15 AI Bot backfill).
-- 2. Retry-hardened Cross-Server Global Matchmaking via MemoryStoreService + TeleportService:ReserveServer
--    with TeleportInitFailed recovery and live Volts Cosmetic sync!

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local TableMatchController = require(script.Parent:WaitForChild("TableMatchController"))

type QueueEntry = {
	modeId: string,
	players: { Player },
	countdownEndsAt: number?,
}

local MatchmakingService = {}

local queues: { [string]: QueueEntry } = {}
local playerQueueMode: { [number]: string } = {}
local controllers: { any } = {}
local queuePads: { ArenaBuilder.QueuePadRig } = {}
local globalQueueMap: MemoryStoreSortedMap? = nil

local function retryAsync(attempts: number, baseDelaySec: number, fn: () -> any): (boolean, any)
	local lastErr: any = nil
	for attempt = 1, attempts do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		lastErr = res
		if attempt < attempts then
			task.wait(baseDelaySec * (2 ^ (attempt - 1)) + (math.random() * 0.12))
		end
	end
	return false, lastErr
end

local function initGlobalQueue()
	if RunService:IsStudio() then
		return
	end
	retryAsync(2, 0.4, function()
		globalQueueMap = MemoryStoreService:GetSortedMap("VoltageCircle_GlobalQueue_v1")
		return true
	end)
end

local function updatePadDisplays()
	for _, padRig in ipairs(queuePads) do
		local q = queues[padRig.modeId]
		local meta = (GameConfig.QUEUE_MODES :: any)[padRig.modeId]
		if q and meta then
			if q.countdownEndsAt then
				local left = math.max(0, math.ceil(q.countdownEndsAt - os.clock()))
				padRig.statusLabel.Text = string.format("%d/%d · STARTING %ds", #q.players, meta.seats, left)
			else
				padRig.statusLabel.Text = string.format("%d / %d READY", #q.players, meta.seats)
			end
		end
	end
end

local function notifyQueueClients(modeId: string)
	local q = queues[modeId]
	local meta = (GameConfig.QUEUE_MODES :: any)[modeId]
	if not q or not meta then
		return
	end
	local remotes = Remotes.Get()
	local left = if q.countdownEndsAt then math.max(0, math.ceil(q.countdownEndsAt - os.clock())) else GameConfig.QUEUE_COUNTDOWN_SEC
	for _, p in ipairs(q.players) do
		if p.Parent then
			remotes.MatchmakingUpdate:FireClient(p, {
				queued = true,
				modeId = modeId,
				label = meta.label,
				count = #q.players,
				needed = meta.seats,
				countdown = left,
			})
		end
	end
end

function MatchmakingService.SendCosmeticSnapshot(player: Player)
	if not player.Parent then
		return
	end
	local snap = PlayerDataService.GetCosmeticState(player)
	Remotes.Get().MatchmakingUpdate:FireClient(player, {
		cosmeticSync = true,
		cosmetics = snap,
	})
end

function MatchmakingService.NotifyCosmeticChanged(player: Player)
	MatchmakingService.SendCosmeticSnapshot(player)
	local ctrl = MatchmakingService.FindPlayerController(player)
	if ctrl and ctrl.RefreshPlayerCosmetics then
		ctrl:RefreshPlayerCosmetics(player)
	end
end

function MatchmakingService.FindPlayerController(player: Player): any?
	for _, ctrl in ipairs(controllers) do
		if ctrl.active and ctrl:GetContestantByPlayer(player) then
			return ctrl
		end
	end
	return nil
end

function MatchmakingService.LeaveQueue(player: Player)
	local modeId = playerQueueMode[player.UserId]
	if not modeId then
		return
	end
	playerQueueMode[player.UserId] = nil
	local q = queues[modeId]
	if q then
		for i = #q.players, 1, -1 do
			if q.players[i] == player then
				table.remove(q.players, i)
			end
		end
		if #q.players == 0 then
			q.countdownEndsAt = nil
		end
	end
	if globalQueueMap then
		local key = modeId .. "_" .. tostring(player.UserId)
		task.spawn(function()
			retryAsync(2, 0.3, function()
				(globalQueueMap :: MemoryStoreSortedMap):RemoveAsync(key)
				return true
			end)
		end)
	end
	if player.Parent then
		Remotes.Get().MatchmakingUpdate:FireClient(player, { queued = false })
	end
	updatePadDisplays()
end

function MatchmakingService.JoinQueue(player: Player, modeId: string)
	if MatchmakingService.FindPlayerController(player) then
		return -- Already in an active match!
	end
	local targetMode = if (GameConfig.QUEUE_MODES :: any)[modeId] then modeId else "CLASSIC"
	if playerQueueMode[player.UserId] == targetMode then
		return
	end
	MatchmakingService.LeaveQueue(player)

	local q = queues[targetMode]
	local meta = (GameConfig.QUEUE_MODES :: any)[targetMode]
	table.insert(q.players, player)
	playerQueueMode[player.UserId] = targetMode

	if not q.countdownEndsAt then
		q.countdownEndsAt = os.clock() + GameConfig.QUEUE_COUNTDOWN_SEC
	end

	-- Publish ticket into MemoryStoreService with bounded retries for cross-server awareness
	if globalQueueMap then
		local key = targetMode .. "_" .. tostring(player.UserId)
		task.spawn(function()
			retryAsync(2, 0.35, function()
				(globalQueueMap :: MemoryStoreSortedMap):SetAsync(
					key,
					{ userId = player.UserId, jobId = game.JobId, mode = targetMode },
					20
				)
				return true
			end)
		end)
	end

	-- Launch instantly if the queue hit exact seat count!
	if #q.players >= meta.seats then
		MatchmakingService.LaunchQueue(targetMode)
	else
		notifyQueueClients(targetMode)
		updatePadDisplays()
	end
end

-- Auto-Matchmaking: picks the fullest active queue automatically (fastest human PvP!)
function MatchmakingService.AutoMatch(player: Player)
	local bestMode = "CLASSIC"
	local bestCount = -1
	for modeId, q in pairs(queues) do
		local meta = (GameConfig.QUEUE_MODES :: any)[modeId]
		if #q.players > bestCount and #q.players < meta.seats then
			bestCount = #q.players
			bestMode = modeId
		end
	end
	MatchmakingService.JoinQueue(player, bestMode)
end

function MatchmakingService.LaunchQueue(modeId: string)
	local q = queues[modeId]
	local meta = (GameConfig.QUEUE_MODES :: any)[modeId]
	if not q or not meta or #q.players == 0 then
		return
	end

	-- Pick first idle Arena Table inside this server
	local freeCtrl: any = nil
	for _, ctrl in ipairs(controllers) do
		if not ctrl.active then
			freeCtrl = ctrl
			break
		end
	end

	-- If all 3 tables in this server are full (18+ players!), reserve a fresh match server via TeleportService!
	if not freeCtrl then
		local batch: { Player } = {}
		for _ = 1, math.min(meta.seats, #q.players) do
			local p = table.remove(q.players, 1) :: Player
			playerQueueMode[p.UserId] = nil
			if p.Parent then
				table.insert(batch, p)
			end
		end
		if #q.players == 0 then
			q.countdownEndsAt = nil
		end
		if #batch > 0 then
			if RunService:IsStudio() then
				-- Graceful Studio feedback when all 3 local tables are occupied
				for _, p in ipairs(batch) do
					Remotes.Get().MatchmakingUpdate:FireClient(p, { queued = false })
					Remotes.Get().BannerToast:FireClient(
						p,
						"All 3 Arenas are busy — spectate from the Sky-Bridge or retry in a moment!",
						Color3.fromRGB(249, 115, 22)
					)
				end
			else
				-- Spawn overflow teleport asynchronously so 1Hz matchmaking loop never stalls (fixes CONC-05)
				task.spawn(function()
					local okReserve, code = retryAsync(3, 0.5, function()
						return TeleportService:ReserveServer(game.PlaceId)
					end)
					if okReserve and type(code) == "string" then
						local okTp = retryAsync(2, 0.6, function()
							TeleportService:TeleportToPrivateServer(game.PlaceId, code, batch)
							return true
						end)
						if not okTp then
							for _, p in ipairs(batch) do
								if p.Parent then
									Remotes.Get().MatchmakingUpdate:FireClient(p, { queued = false })
									Remotes.Get().BannerToast:FireClient(
										p,
										"Overflow server busy — please tap PLAY NOW again!",
										Color3.fromRGB(249, 115, 22)
									)
								end
							end
						end
					else
						for _, p in ipairs(batch) do
							if p.Parent then
								Remotes.Get().MatchmakingUpdate:FireClient(p, { queued = false })
								Remotes.Get().BannerToast:FireClient(
									p,
									"Matchmaking servers busy — tap PLAY NOW to retry!",
									Color3.fromRGB(249, 115, 22)
								)
							end
						end
					end
				end)
			end
		end
		updatePadDisplays()
		return
	end

	local humans: { Player } = {}
	while #humans < meta.seats and #q.players > 0 do
		local p = table.remove(q.players, 1) :: Player
		playerQueueMode[p.UserId] = nil
		if p.Parent then
			table.insert(humans, p)
			Remotes.Get().MatchmakingUpdate:FireClient(p, { queued = false })
		end
	end
	q.countdownEndsAt = if #q.players > 0 then os.clock() + GameConfig.QUEUE_COUNTDOWN_SEC else nil
	updatePadDisplays()

	if #humans > 0 then
		freeCtrl:StartMatch(humans, meta.seats)
	end
end

function MatchmakingService.Init(arenas: { ArenaBuilder.ArenaRig }, pads: { ArenaBuilder.QueuePadRig }, lobbySpawn: Vector3)
	initGlobalQueue()
	queuePads = pads

	for modeId, _ in pairs(GameConfig.QUEUE_MODES) do
		queues[modeId] = { modeId = modeId, players = {}, countdownEndsAt = nil }
	end

	for _, arena in ipairs(arenas) do
		local ctrl = TableMatchController.new(arena, lobbySpawn)
		table.insert(controllers, ctrl)
	end

	-- Teleport failure recovery so players never get stuck in a limbo queue
	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result: Enum.TeleportResult, _errMsg: string)
		if player and player.Parent then
			playerQueueMode[player.UserId] = nil
			Remotes.Get().MatchmakingUpdate:FireClient(player, { queued = false })
			Remotes.Get().BannerToast:FireClient(
				player,
				"Teleport retry needed — returned safely to Lobby!",
				Color3.fromRGB(249, 115, 22)
			)
		end
	end)

	-- Wire physical Queue Pad touch zones in the Neon Lobby!
	local debounce: { [number]: number } = {}
	for _, padRig in ipairs(queuePads) do
		padRig.pad.Touched:Connect(function(hit)
			local char = hit.Parent
			if not char then
				return
			end
			local p = Players:GetPlayerFromCharacter(char)
			if not p then
				return
			end
			local now = os.clock()
			if debounce[p.UserId] and now - debounce[p.UserId] < 1.5 then
				return
			end
			debounce[p.UserId] = now
			MatchmakingService.JoinQueue(p, padRig.modeId)
		end)
	end

	Players.PlayerAdded:Connect(function(player)
		task.delay(1.2, function()
			if player.Parent then
				MatchmakingService.SendCosmeticSnapshot(player)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		MatchmakingService.LeaveQueue(player)
		debounce[player.UserId] = nil
	end)

	-- 1Hz Matchmaking heartbeat: advances countdowns and launches with Bot backfill at 0s!
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for modeId, q in pairs(queues) do
				if #q.players > 0 and q.countdownEndsAt then
					if now >= q.countdownEndsAt then
						MatchmakingService.LaunchQueue(modeId)
					else
						notifyQueueClients(modeId)
					end
				end
			end
			updatePadDisplays()
		end
	end)
end

return MatchmakingService
