--!strict
-- TableMatchController.luau
-- Server-authoritative match state machine for a single Voltage Circle Arena Table.
-- Includes Hidden Base Cell, Turret Control, Drain Core Extra-Shot, Panic Survival Prompts,
-- Second-Chance Defib Revive, OP Robux Powers, Tiebreaker Graze, and Coward Surge Check.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticCatalog = require(Shared:WaitForChild("CosmeticCatalog"))
local GadgetCatalog = require(Shared:WaitForChild("GadgetCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local ArenaBuilder = require(script.Parent:WaitForChild("ArenaBuilder"))
local BotBrain = require(script.Parent:WaitForChild("BotBrain"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

export type SeatContestant = {
	id: string,
	name: string,
	seatIndex: number,
	isBot: boolean,
	player: Player?,
	botRig: Model?,
	hearts: number,
	maxHearts: number,
	cells: { number },
	gadgets: { GadgetCatalog.GadgetId },
	gadgetsUsedThisTurn: number,
	locked: boolean,
	overloaded: boolean,
	eliminated: boolean,
	clamped: boolean,
	shield: boolean,
	reflector: boolean,
	overcharge2X: boolean,
	knownPod: string?,
	xrayActive: boolean,
	revivedOnce: boolean,
	bountyActive: boolean,
	chairSkinId: string,
}

export type TableMatch = {
	arena: ArenaBuilder.ArenaRig,
	lobbySpawn: Vector3,
	active: boolean,
	round: number,
	modifierId: string,
	phase: string,
	contestants: { SeatContestant },
	pods: { string },
	currentTurnIdx: number,
	turretControllerId: string?,
	turretBonusDmg: number,
	drainCoreUsed: boolean,
	cellsRevealed: boolean,
	overtimeTriggered: boolean,
	cowardCheckUsed: boolean,
	spectatorPredictions: { [string]: string },
	pendingAction: {
		kind: string,
		actorId: string,
		resolved: boolean,
		result: any,
	}?,
	pendingSurvival: {
		playerId: string,
		kind: "PANIC" | "REVIVE",
		resolved: boolean,
		choice: string?,
	}?,
	onMatchFinished: ((arenaId: number) -> ())?,
}

local TableMatchController = {}
TableMatchController.__index = TableMatchController

local function sumCells(cells: { number }): number
	local total = 0
	for _, v in ipairs(cells) do
		total += v
	end
	return total
end

local function makePodBatch(): { string }
	local count = math.random(4, 6)
	local liveCount = math.random(math.max(1, math.floor(count / 3)), count - 1)
	local batch: { string } = {}
	for i = 1, count do
		table.insert(batch, if i <= liveCount then "LIVE" else "DUD")
	end
	-- Fisher-Yates shuffle
	for i = #batch, 2, -1 do
		local j = math.random(1, i)
		batch[i], batch[j] = batch[j], batch[i]
	end
	return batch
end

local function drawCell(allowSuper: boolean, superMult: number?): (number, boolean)
	local rate = GameConfig.SUPER_CELL_CHANCE * (superMult or 1.0)
	if allowSuper and math.random() < rate then
		return 0, true -- Super Cell -> auto-snaps hand to 21 GW!
	end
	local idx = math.random(1, #GameConfig.CELL_VALUES)
	return GameConfig.CELL_VALUES[idx], false
end

function TableMatchController.new(arena: ArenaBuilder.ArenaRig, lobbySpawn: Vector3)
	local self = setmetatable({
		arena = arena,
		lobbySpawn = lobbySpawn,
		active = false,
		round = 1,
		modifierId = "STANDARD",
		phase = "IDLE",
		contestants = {},
		pods = {},
		currentTurnIdx = 1,
		turretControllerId = nil,
		turretBonusDmg = 0,
		drainCoreUsed = false,
		cellsRevealed = false,
		overtimeTriggered = false,
		cowardCheckUsed = false,
		spectatorPredictions = {},
		pendingAction = nil,
		pendingSurvival = nil,
		onMatchFinished = nil,
	}, TableMatchController)
	return self
end

function TableMatchController:GetContestant(id: string): SeatContestant?
	for _, c in ipairs(self.contestants) do
		if c.id == id then
			return c
		end
	end
	return nil
end

function TableMatchController:GetContestantByPlayer(player: Player): SeatContestant?
	return self:GetContestant("p_" .. tostring(player.UserId))
end

function TableMatchController:GetAlive(): { SeatContestant }
	local out: { SeatContestant } = {}
	for _, c in ipairs(self.contestants) do
		if not c.eliminated and c.hearts > 0 then
			table.insert(out, c)
		end
	end
	return out
end

function TableMatchController:HasAliveHuman(): boolean
	for _, c in ipairs(self.contestants) do
		if not c.isBot and not c.eliminated and c.hearts > 0 and c.player and c.player.Parent then
			return true
		end
	end
	return false
end

function TableMatchController:GetPodCounts(): (number, number)
	local live, dud = 0, 0
	for _, p in ipairs(self.pods) do
		if p == "LIVE" then
			live += 1
		else
			dud += 1
		end
	end
	return live, dud
end

function TableMatchController:BroadcastToast(text: string, color: Color3)
	local remotes = Remotes.Get()
	for _, c in ipairs(self.contestants) do
		if c.player and c.player.Parent then
			remotes.BannerToast:FireClient(c.player, text, color)
		end
	end
end

function TableMatchController:BroadcastFX(fxPayload: { [string]: any })
	local remotes = Remotes.Get()
	for _, c in ipairs(self.contestants) do
		if c.player and c.player.Parent then
			remotes.TableFX:FireClient(c.player, fxPayload)
		end
	end
end

function TableMatchController:UpdateArenaBillboards()
	for _, seatRig in ipairs(self.arena.seats) do
		local found: SeatContestant? = nil
		for _, c in ipairs(self.contestants) do
			if c.seatIndex == seatRig.seatIndex then
				found = c
				break
			end
		end

		if not found then
			seatRig.statusLabel.Text = "OPEN SEAT"
			seatRig.chargeLabel.Text = "--"
			seatRig.heartsLabel.Text = ""
			seatRig.shieldDome.Transparency = 1
			seatRig.ringPart.Color = Color3.fromRGB(30, 41, 59)
		else
			local total = sumCells(found.cells)
			local isTurn = (self.phase == "CHARGE_TURN" and self.contestants[self.currentTurnIdx] == found)
			local isCtrl = (self.phase == "TURRET_AIM" and self.turretControllerId == found.id)
			seatRig.statusLabel.Text = found.name
				.. (if found.bountyActive and not found.eliminated then " [🎯 BOUNTY]" else "")
				.. (if found.eliminated then " [OUT]" elseif isCtrl then " [TURRET]" elseif isTurn then " [TURN]" elseif found.clamped then " [CLAMPED]" else "")
			if found.eliminated then
				seatRig.chargeLabel.Text = "OFFLINE"
			elseif self.cellsRevealed or found.overloaded or total == GameConfig.MAX_CHARGE or #found.cells <= 1 then
				seatRig.chargeLabel.Text = tostring(total) .. " / 21 GW"
			else
				local vis = 0
				for i = 2, #found.cells do
					vis += found.cells[i]
				end
				seatRig.chargeLabel.Text = "? + " .. tostring(vis) .. " GW"
			end
			seatRig.heartsLabel.Text = string.rep("❤️", math.max(0, found.hearts))
				.. string.rep("🖤", math.max(0, found.maxHearts - found.hearts))
			seatRig.shieldDome.Transparency = if found.shield and not found.eliminated then 0.55 else 1
			local chairSkin = CosmeticCatalog.CHAIRS[found.chairSkinId]
			local defaultRing = if chairSkin then chairSkin.ringColor else Color3.fromRGB(34, 197, 94)
			seatRig.ringPart.Color = if found.eliminated
				then Color3.fromRGB(127, 29, 29)
				elseif found.bountyActive then Color3.fromRGB(239, 68, 68)
				elseif isCtrl then Color3.fromRGB(250, 204, 21)
				elseif isTurn then Color3.fromRGB(56, 189, 248)
				elseif found.reflector then Color3.fromRGB(244, 63, 94)
				else defaultRing
		end
	end
end

function TableMatchController:SyncAllClients()
	self:UpdateArenaBillboards()
	local remotes = Remotes.Get()
	local live, dud = self:GetPodCounts()

	for _, viewer in ipairs(self.contestants) do
		if viewer.player and viewer.player.Parent then
			local playersSnap = {}
			for _, c in ipairs(self.contestants) do
				local fullCharge = sumCells(c.cells)
				local canSeeAll = self.cellsRevealed or viewer.xrayActive or c.id == viewer.id or c.overloaded or fullCharge == GameConfig.MAX_CHARGE or #c.cells <= 1
				local visCharge = fullCharge
				if not canSeeAll then
					visCharge = 0
					for i = 2, #c.cells do
						visCharge += c.cells[i]
					end
				end

				table.insert(playersSnap, {
					id = c.id,
					name = c.name,
					seatIndex = c.seatIndex,
					isBot = c.isBot,
					hearts = c.hearts,
					maxHearts = c.maxHearts,
					charge = visCharge,
					hiddenBase = not canSeeAll,
					gadgetCount = #c.gadgets,
					gadgets = if c.id == viewer.id then c.gadgets else {},
					locked = c.locked,
					overloaded = c.overloaded,
					eliminated = c.eliminated,
					clamped = c.clamped,
					shield = c.shield,
					reflector = c.reflector,
					overcharge2X = c.overcharge2X,
					bountyActive = c.bountyActive,
					knownPod = if c.id == viewer.id then c.knownPod else nil,
				})
			end

			local nextThree: { string } = {}
			if viewer.xrayActive then
				for i = 1, math.min(3, #self.pods) do
					table.insert(nextThree, self.pods[i])
				end
			end

			local modMeta = (GameConfig.ROUND_MODIFIERS :: any)[self.modifierId] or GameConfig.ROUND_MODIFIERS.STANDARD
			local hidePods = (self.modifierId == "BLACKOUT_CORE" and not viewer.xrayActive)
			local activeTurnC = self.contestants[self.currentTurnIdx]
			remotes.StateUpdate:FireClient(viewer.player, {
				inMatch = self.active,
				arenaId = self.arena.arenaId,
				arenaCenter = self.arena.center,
				round = self.round,
				modifierId = self.modifierId,
				modifierName = modMeta.name,
				modifierDesc = modMeta.shortDesc,
				phase = self.phase,
				viewerId = viewer.id,
				viewerSeatIndex = viewer.seatIndex,
				activeTurnId = if activeTurnC then activeTurnC.id else nil,
				turretControllerId = self.turretControllerId,
				livePods = if hidePods then -1 else live,
				dudPods = if hidePods then -1 else dud,
				canDrainCore = not self.drainCoreUsed,
				turretBonusDmg = self.turretBonusDmg,
				hasOddsTracker = MonetizationService.HasGamepass(viewer.player, "POD_ODDS_TRACKER"),
				serverBoostActive = PlayerDataService.IsServerBoostActive(),
				myPrediction = self.spectatorPredictions[viewer.id],
				xrayPods = nextThree,
				overtime = self.overtimeTriggered,
				players = playersSnap,
			})
		end
	end
end

function TableMatchController:SeatPlayer(player: Player, seatRig: ArenaBuilder.SeatRig)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hrp and hum then
		hrp.CFrame = seatRig.seat.CFrame * CFrame.new(0, 2.6, 0)
		seatRig.seat.Disabled = false
		task.defer(function()
			if hum and hum.Parent then
				seatRig.seat:Sit(hum)
			end
		end)
	end
end

function TableMatchController:ReturnPlayersToLobby()
	local remotes = Remotes.Get()
	for _, c in ipairs(self.contestants) do
		if c.botRig then
			c.botRig:Destroy()
			c.botRig = nil
		end
		if c.player and c.player.Parent then
			remotes.StateUpdate:FireClient(c.player, { inMatch = false, phase = "LOBBY" })
			local char = c.player.Character
			if char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.Sit = false
				end
				local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					hrp.CFrame = CFrame.new(self.lobbySpawn + Vector3.new(math.random(-6, 6), 2, math.random(-6, 6)))
				end
			end
		end
	end
	for _, s in ipairs(self.arena.seats) do
		s.seat.Disabled = true
	end
end

function TableMatchController:AimTurretAtSeat(seatIndex: number)
	local targetRig = self.arena.seats[seatIndex]
	if not targetRig then
		return
	end
	local pivotPos = self.arena.turretPivot.Position
	local look = CFrame.lookAt(pivotPos, Vector3.new(targetRig.worldPos.X, pivotPos.Y, targetRig.worldPos.Z))
	self.arena.turretPivot.CFrame = look
	self.arena.turretBarrel.CFrame = look * CFrame.new(0, 0.3, -2.4)
	self.arena.laserBeam.Attachment1 = targetRig.targetAttach
	self.arena.laserBeam.Enabled = true
end

function TableMatchController:EnsurePodsLoaded()
	if #self.pods == 0 then
		self.pods = makePodBatch()
		for _, c in ipairs(self.contestants) do
			c.knownPod = nil
		end
		local live, dud = self:GetPodCounts()
		self:BroadcastToast(string.format("🔋 CORE RELOADED: %d LIVE · %d DUD PODS!", live, dud), Color3.fromRGB(56, 189, 248))
	end
end

-- Impulse Survival Window ("Stuck / About to Die" Robux Prompt)
function TableMatchController:RunSurvivalPrompt(target: SeatContestant, kind: "PANIC" | "REVIVE", canReflect: boolean): boolean
	if target.isBot or not target.player or not target.player.Parent then
		return false
	end

	local duration = if kind == "REVIVE" then GameConfig.REVIVE_WINDOW_SEC else GameConfig.PANIC_PROMPT_SEC
	self.pendingSurvival = {
		playerId = target.id,
		kind = kind,
		resolved = false,
		choice = nil,
	}

	local profile = PlayerDataService.GetProfile(target.player)
	Remotes.Get().SurvivalPrompt:FireClient(target.player, {
		kind = kind,
		durationSec = duration,
		canReflect = canReflect,
		freeReviveTickets = profile.FreeReviveTickets,
	})

	local deadline = os.clock() + duration
	while self.active and self.pendingSurvival and not self.pendingSurvival.resolved and os.clock() < deadline do
		task.wait(0.1)
	end

	local bought = false
	if self.pendingSurvival and self.pendingSurvival.choice == "SAVED" then
		bought = true
	end
	self.pendingSurvival = nil
	if target.player and target.player.Parent then
		Remotes.Get().SurvivalPrompt:FireClient(target.player, { kind = "CLOSE" })
	end
	return bought
end

-- Called by MonetizationService when a Robux Developer Product (or Studio Test) succeeds!
function TableMatchController:ApplyMonetizationPower(player: Player, productKey: string): boolean
	if not self.active then
		return false
	end
	local actor = self:GetContestantByPlayer(player)
	if not actor then
		return false
	end

	if productKey == "EMERGENCY_REVIVE" then
		if actor.hearts > 0 and not actor.eliminated then
			return false
		end
		actor.eliminated = false
		actor.hearts = math.min(actor.maxHearts, 2)
		actor.shield = true
		actor.revivedOnce = true
		if self.pendingSurvival and self.pendingSurvival.playerId == actor.id and self.pendingSurvival.kind == "REVIVE" then
			self.pendingSurvival.choice = "SAVED"
			self.pendingSurvival.resolved = true
		end
		self:BroadcastToast("⚡ " .. actor.name .. " USED DEFIB REVIVE (+2 HEARTS + SHIELD)!", Color3.fromRGB(34, 197, 94))
		self:BroadcastFX({ kind = "REVIVE", seatIndex = actor.seatIndex })
		self:SyncAllClients()
		return true
	elseif productKey == "PANIC_TITAN_SHIELD" then
		actor.shield = true
		if self.pendingSurvival and self.pendingSurvival.playerId == actor.id and self.pendingSurvival.kind == "PANIC" then
			self.pendingSurvival.choice = "SAVED"
			self.pendingSurvival.resolved = true
		end
		self:BroadcastToast("🛡 " .. actor.name .. " DEPLOYED INSTANT TITAN SHIELD!", Color3.fromRGB(56, 189, 248))
		self:SyncAllClients()
		return true
	elseif productKey == "PANIC_UNO_REFLECT" then
		actor.reflector = true
		if self.pendingSurvival and self.pendingSurvival.playerId == actor.id and self.pendingSurvival.kind == "PANIC" then
			self.pendingSurvival.choice = "SAVED"
			self.pendingSurvival.resolved = true
		end
		self:BroadcastToast("🧲 " .. actor.name .. " ARMED INSTANT UNO REFLECTOR!", Color3.fromRGB(244, 63, 94))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_PERFECT_21" then
		if actor.eliminated then
			return false
		end
		actor.cells = { 10, 11 }
		actor.locked = true
		actor.overloaded = false
		actor.overcharge2X = true
		if self.pendingAction and self.pendingAction.actorId == actor.id and self.pendingAction.kind == "CHARGE_TURN" then
			self.pendingAction.result = { action = "LOCK" }
			self.pendingAction.resolved = true
		end
		self:BroadcastToast("👑 " .. actor.name .. " ACTIVATED PERFECT 21 OVERDRIVE (+2X ZAP)!", Color3.fromRGB(234, 179, 8))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_XRAY_VISION" then
		if actor.eliminated then
			return false
		end
		actor.xrayActive = true
		self:BroadcastToast("👁️ " .. actor.name .. " ACTIVATED FULL X-RAY VISION!", Color3.fromRGB(56, 189, 248))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_EMP_NUKE" then
		if actor.eliminated then
			return false
		end
		self:BroadcastToast("💥 " .. actor.name .. " LAUNCHED ORBITAL EMP TABLE NUKE (-1 HEART ALL RIVALS)!", Color3.fromRGB(239, 68, 68))
		self:BroadcastFX({ kind = "EMP_NUKE", shooterSeat = actor.seatIndex })
		for _, rival in ipairs(self:GetAlive()) do
			if rival.id ~= actor.id then
				if rival.shield then
					rival.shield = false
				else
					rival.hearts = math.max(0, rival.hearts - 1)
					if rival.hearts <= 0 then
						rival.eliminated = true
						if rival.player then
							PlayerDataService.AddVolts(player, GameConfig.VOLTS_PER_ELIMINATION, MonetizationService.HasGamepass(player, "VIP_HIGH_VOLTAGE"))
						end
					end
				end
			end
		end
		self:SyncAllClients()
		return true
	elseif productKey == "REVENGE_BOUNTY" then
		-- Paint a crimson +75 Volts Bounty marker on the healthiest rival at the table!
		local bestTarget: SeatContestant? = nil
		for _, rival in ipairs(self:GetAlive()) do
			if rival.id ~= actor.id and not rival.bountyActive then
				if not bestTarget or rival.hearts > bestTarget.hearts then
					bestTarget = rival
				end
			end
		end
		if not bestTarget then
			return false
		end
		bestTarget.bountyActive = true
		self:BroadcastToast(
			string.format("🎯 %s PLACED A +%d VOLTS BOUNTY ON %s! ZAP THEM!", actor.name, GameConfig.BOUNTY_BONUS_VOLTS, bestTarget.name),
			Color3.fromRGB(239, 68, 68)
		)
		self:BroadcastFX({ kind = "BOUNTY", seatIndex = bestTarget.seatIndex })
		self:SyncAllClients()
		return true
	end

	return false
end

function TableMatchController:HandleClientAction(player: Player, payload: { [string]: any })
	local actor = self:GetContestantByPlayer(player)
	if not actor or not self.active then
		return
	end

	local actionType = payload.type
	if actionType == "SKIP_PROMPT" then
		if self.pendingSurvival and self.pendingSurvival.playerId == actor.id then
			self.pendingSurvival.choice = "SKIP"
			self.pendingSurvival.resolved = true
		end
		return
	end

	if actionType == "PREDICT_WINNER" and actor.eliminated and type(payload.targetId) == "string" then
		local picked = self:GetContestant(payload.targetId)
		if picked and not picked.eliminated then
			self.spectatorPredictions[actor.id] = picked.id
			Remotes.Get().BannerToast:FireClient(
				player,
				"🔮 FREE PREDICTION LOCKED: " .. picked.name .. " (+25 Volts if they win Turret Control!)",
				Color3.fromRGB(56, 189, 248)
			)
			self:SyncAllClients()
		end
		return
	end

	if actionType == "QUICK_TAUNT" and type(payload.text) == "string" then
		local txt = string.sub(payload.text, 1, 48)
		self:BroadcastFX({ kind = "SPEECH", seatIndex = actor.seatIndex, name = actor.name, text = txt })
		return
	end

	if actionType == "BUY_OP_POWER" and type(payload.productKey) == "string" then
		MonetizationService.PromptProduct(player, payload.productKey)
		return
	end

	if not self.pendingAction or self.pendingAction.actorId ~= actor.id or self.pendingAction.resolved then
		return
	end

	if self.pendingAction.kind == "CHARGE_TURN" then
		if actionType == "CHARGE" or actionType == "LOCK" or actionType == "USE_GADGET" then
			self.pendingAction.result = payload
			self.pendingAction.resolved = true
		end
	elseif self.pendingAction.kind == "TURRET_AIM" then
		if actionType == "FIRE_TARGET" or actionType == "DRAIN_CORE" or actionType == "USE_GADGET" then
			self.pendingAction.result = payload
			self.pendingAction.resolved = true
		end
	end
end

function TableMatchController:UseGadget(actor: SeatContestant, gadgetIndex: number, targetId: string?): boolean
	if actor.gadgetsUsedThisTurn >= GameConfig.MAX_GADGETS_PER_TURN then
		return false
	end
	local gId = actor.gadgets[gadgetIndex]
	if not gId then
		return false
	end
	local meta = GadgetCatalog.ITEMS[gId]
	if not meta then
		return false
	end
	if self.phase ~= "CHARGE_TURN" and meta.chargePhaseOnly then
		return false
	end
	if gId == "ENERGY_SHIELD" and actor.shield then
		return false
	end
	if gId == "OVERCHARGE_2X" and actor.overcharge2X then
		return false
	end
	if gId == "UNO_REFLECTOR" and actor.reflector then
		return false
	end

	local target: SeatContestant? = nil
	if meta.requiresTarget then
		if targetId then
			target = self:GetContestant(targetId)
		end
		if not target then
			for _, candidate in ipairs(self:GetAlive()) do
				if candidate.id ~= actor.id then
					if gId == "SHOCK_CLAMPS" and not candidate.clamped and not candidate.overloaded then
						target = candidate
						break
					elseif gId == "STEAL_CLAW" and #candidate.gadgets > 0 then
						target = candidate
						break
					end
				end
			end
		end
		if not target or target.eliminated then
			return false
		end
		if gId == "SHOCK_CLAMPS" and (target.clamped or target.overloaded) then
			return false
		end
		if gId == "STEAL_CLAW" and #target.gadgets == 0 then
			return false
		end
	end

	table.remove(actor.gadgets, gadgetIndex)
	actor.gadgetsUsedThisTurn += 1

	if gId == "SCANNER" then
		self:EnsurePodsLoaded()
		actor.knownPod = self.pods[1]
		if actor.player then
			Remotes.Get().BannerToast:FireClient(actor.player, "🔍 SCANNER: NEXT POD IS " .. self.pods[1] .. "!", Color3.fromRGB(56, 189, 248))
		end
	elseif gId == "POLARITY_FLIP" then
		self:EnsurePodsLoaded()
		self.pods[1] = if self.pods[1] == "LIVE" then "DUD" else "LIVE"
		for _, c in ipairs(self.contestants) do
			c.knownPod = if c.id == actor.id and c.knownPod then self.pods[1] else nil
		end
		self:BroadcastToast("🔄 " .. actor.name .. " INVERTED THE PLASMA POD!", Color3.fromRGB(168, 85, 247))
	elseif gId == "OVERCHARGE_2X" then
		actor.overcharge2X = true
		self:BroadcastToast("⚡ " .. actor.name .. " ARMED 2X VOLTAGE COIL!", Color3.fromRGB(249, 115, 22))
	elseif gId == "EJECT_POD" then
		self:EnsurePodsLoaded()
		local ejected = table.remove(self.pods, 1) :: string
		for _, c in ipairs(self.contestants) do
			c.knownPod = nil
		end
		self:BroadcastToast("💨 " .. actor.name .. " EJECTED A " .. ejected .. " POD!", Color3.fromRGB(234, 179, 8))
		self:EnsurePodsLoaded()
	elseif gId == "SHOCK_CLAMPS" and target then
		target.clamped = true
		self:BroadcastToast("⛓ " .. actor.name .. " CLAMPED " .. target.name .. "!", Color3.fromRGB(148, 163, 184))
	elseif gId == "ENERGY_SHIELD" then
		actor.shield = true
		self:BroadcastToast("🛡 " .. actor.name .. " DEPLOYED ENERGY SHIELD!", Color3.fromRGB(34, 197, 94))
	elseif gId == "UNO_REFLECTOR" then
		actor.reflector = true
		self:BroadcastToast("🧲 " .. actor.name .. " ARMED UNO REFLECTOR!", Color3.fromRGB(244, 63, 94))
	elseif gId == "STEAL_CLAW" and target and #target.gadgets > 0 then
		local stolenIdx = math.random(1, #target.gadgets)
		local stolen = table.remove(target.gadgets, stolenIdx) :: GadgetCatalog.GadgetId
		local maxG = if actor.player and MonetizationService.HasGamepass(actor.player, "EXTRA_GADGET_SLOT")
			then GameConfig.EXTRA_SLOT_MAX_GADGETS
			else GameConfig.MAX_GADGETS
		if #actor.gadgets < maxG then
			table.insert(actor.gadgets, stolen)
		end
		self:BroadcastToast("🦾 " .. actor.name .. " STOLE " .. GadgetCatalog.ITEMS[stolen].name .. " from " .. target.name .. "!", Color3.fromRGB(16, 185, 129))
	end

	self:SyncAllClients()
	return true
end

function TableMatchController:FireTurret(shooter: SeatContestant, target: SeatContestant, isDrainCore: boolean): string
	self:EnsurePodsLoaded()

	-- Check Uno Reflector before firing!
	local finalTarget = target
	if not isDrainCore and target.id ~= shooter.id and target.reflector then
		target.reflector = false
		finalTarget = shooter
		self:BroadcastToast("🧲 UNO REFLECTOR! " .. target.name .. " bounced the beam back at " .. shooter.name .. "!", Color3.fromRGB(244, 63, 94))
	end

	self:AimTurretAtSeat(finalTarget.seatIndex)
	self:BroadcastFX({ kind = "AIM", seatIndex = finalTarget.seatIndex })
	if finalTarget.isBot then
		BotBrain.Speak(finalTarget.botRig, "cower")
	end

	-- Panic Survival Robux Prompt: if human is unshielded & at 1 Heart (or Overloaded), give 5s impulse shield/reflect chance!
	if not finalTarget.isBot and not finalTarget.shield and (finalTarget.hearts <= 1 or finalTarget.overloaded) then
		local canReflect = (finalTarget.id ~= shooter.id and not isDrainCore)
		self:RunSurvivalPrompt(finalTarget, "PANIC", canReflect)
		-- Re-check Uno Reflector if they just bought PANIC_UNO_REFLECT!
		if canReflect and finalTarget.reflector then
			finalTarget.reflector = false
			finalTarget = shooter
			self:AimTurretAtSeat(finalTarget.seatIndex)
			self:BroadcastToast("🧲 INSTANT REFLECT! Beam spins back at " .. shooter.name .. "!", Color3.fromRGB(244, 63, 94))
		end
	else
		task.wait(1.0)
	end

	local pod = table.remove(self.pods, 1) :: string
	for _, c in ipairs(self.contestants) do
		c.knownPod = nil
	end
	local modBonus = if self.modifierId == "DOUBLE_SURGE" then 1 else 0
	local dmg = 1 + (if shooter.overcharge2X then 1 else 0) + self.turretBonusDmg + modBonus
	shooter.overcharge2X = false

	if pod == "LIVE" then
		self.turretBonusDmg = 0
		if finalTarget.shield then
			finalTarget.shield = false
			self:BroadcastFX({ kind = "SHIELD_BLOCK", seatIndex = finalTarget.seatIndex })
			self:BroadcastToast("🛡 SHIELD BLOCKED THE LIVE SURGE on " .. finalTarget.name .. "!", Color3.fromRGB(34, 197, 94))
		else
			finalTarget.hearts = math.max(0, finalTarget.hearts - dmg)
			self:BroadcastFX({ kind = "LIVE_ZAP", seatIndex = finalTarget.seatIndex, damage = dmg })
			self:BroadcastToast(string.format("⚡ LIVE SURGE! %s -%d HEART!", finalTarget.name, dmg), Color3.fromRGB(239, 68, 68))

			-- Council v2.0 Modifier: CHAIN SPARK (35% chance to arc -1 Heart splash to an unshielded neighbor!)
			if self.modifierId == "CHAIN_SPARK" and math.random() < 0.35 then
				local neighbors: { SeatContestant } = {}
				for _, nb in ipairs(self:GetAlive()) do
					if nb.id ~= finalTarget.id and not nb.shield then
						table.insert(neighbors, nb)
					end
				end
				if #neighbors > 0 then
					local splash = neighbors[math.random(1, #neighbors)]
					splash.hearts = math.max(0, splash.hearts - 1)
					if splash.hearts <= 0 then
						splash.eliminated = true
					end
					self:BroadcastToast("⚡ CHAIN SPARK! Stray arc clipped " .. splash.name .. " (-1 Heart)!", Color3.fromRGB(249, 115, 22))
				end
			end

			if finalTarget.hearts <= 0 then
				-- Second-Chance Defib Revive Window for Human Players!
				local revived = false
				if not finalTarget.isBot and not finalTarget.revivedOnce then
					revived = self:RunSurvivalPrompt(finalTarget, "REVIVE", false)
				end
				if not revived and finalTarget.hearts <= 0 then
					finalTarget.eliminated = true
					self:BroadcastToast("💀 " .. finalTarget.name .. " WAS ELIMINATED!", Color3.fromRGB(239, 68, 68))
					if shooter.player and shooter.id ~= finalTarget.id then
						local bonus = if finalTarget.bountyActive then GameConfig.BOUNTY_BONUS_VOLTS else 0
						if finalTarget.bountyActive then
							finalTarget.bountyActive = false
							self:BroadcastToast("🎯 BOUNTY CLAIMED! " .. shooter.name .. " collected +" .. tostring(bonus) .. " Bonus Volts!", Color3.fromRGB(250, 204, 21))
						end
						PlayerDataService.AddVolts(
							shooter.player,
							GameConfig.VOLTS_PER_ELIMINATION + bonus,
							MonetizationService.HasGamepass(shooter.player, "VIP_HIGH_VOLTAGE")
						)
					end
				end
			end
		end
	else
		if not isDrainCore then
			self.turretBonusDmg = 0
		end
		self:BroadcastFX({ kind = "DUD_CLICK", seatIndex = finalTarget.seatIndex })
		self:BroadcastToast("💨 DUD POD! " .. finalTarget.name .. " stays charged!", Color3.fromRGB(56, 189, 248))
		if finalTarget.isBot then
			BotBrain.Speak(finalTarget.botRig, "celebrate")
		end
	end

	self.arena.laserBeam.Enabled = false
	self:EnsurePodsLoaded()
	self:SyncAllClients()
	task.wait(1.1)
	return pod
end

function TableMatchController:WaitForTurnInput(actor: SeatContestant, kind: string, timeoutSec: number): { [string]: any }
	self.pendingAction = {
		kind = kind,
		actorId = actor.id,
		resolved = false,
		result = nil,
	}
	self:SyncAllClients()

	local deadline = os.clock() + timeoutSec
	while self.active and self.pendingAction and not self.pendingAction.resolved and os.clock() < deadline do
		if actor.player and not actor.player.Parent then
			break
		end
		task.wait(0.1)
	end

	local res = if self.pendingAction and self.pendingAction.result then self.pendingAction.result else nil
	self.pendingAction = nil
	if res then
		return res
	end
	return if kind == "CHARGE_TURN" then { type = "LOCK" } else { type = "FIRE_TARGET" }
end

function TableMatchController:RunRound()
	self.phase = "POD_LOAD"
	self.cellsRevealed = false
	self.turretControllerId = nil
	self.turretBonusDmg = 0
	self.drainCoreUsed = false
	self.cowardCheckUsed = false
	self.spectatorPredictions = {}
	if self.round <= 1 then
		self.modifierId = "STANDARD"
	else
		self.modifierId = GameConfig.MODIFIER_ORDER[math.random(1, #GameConfig.MODIFIER_ORDER)]
	end
	local modMeta = (GameConfig.ROUND_MODIFIERS :: any)[self.modifierId] or GameConfig.ROUND_MODIFIERS.STANDARD
	self.pods = makePodBatch()

	for _, c in ipairs(self.contestants) do
		c.cells = {}
		c.locked = false
		c.overloaded = false
		c.clamped = false
		c.overcharge2X = false
		c.knownPod = nil
		c.xrayActive = false
		c.gadgetsUsedThisTurn = 0
		if not c.eliminated then
			local maxG = if c.player and MonetizationService.HasGamepass(c.player, "EXTRA_GADGET_SLOT")
				then GameConfig.EXTRA_SLOT_MAX_GADGETS
				else GameConfig.MAX_GADGETS
			for _ = 1, 2 do
				if #c.gadgets < maxG then
					table.insert(c.gadgets, GadgetCatalog.PickRandom())
				end
			end
			-- Deal 2 starter Energy Cells (cells[1] is hidden Base Cell!)
			local c1 = drawCell(false)
			local c2 = drawCell(false)
			table.insert(c.cells, c1)
			table.insert(c.cells, c2)
			if sumCells(c.cells) == GameConfig.MAX_CHARGE then
				c.locked = true
			end
		end
	end

	local live, dud = self:GetPodCounts()
	local podText = if self.modifierId == "BLACKOUT_CORE" then "?? LIVE · ?? DUD (BLACKOUT!)" else string.format("%d LIVE · %d DUD", live, dud)
	self:BroadcastToast(string.format("⚡ R%d [%s] — %s", self.round, modMeta.name, podText), modMeta.color)
	self:SyncAllClients()
	task.wait(1.6)

	-- CHARGE PHASE: Each alive contestant takes turns Charging or Locking In
	self.phase = "CHARGE_TURN"
	for idx, c in ipairs(self.contestants) do
		if not self.active or #self:GetAlive() <= 1 or not self:HasAliveHuman() then
			return
		end
		if c.eliminated or c.locked or c.overloaded then
			continue
		end

		self.currentTurnIdx = idx
		c.gadgetsUsedThisTurn = 0

		if c.clamped then
			c.locked = true
			self:BroadcastToast("⛓ " .. c.name .. " is SHOCK-CLAMPED (turn skipped)!", Color3.fromRGB(249, 115, 22))
			self:SyncAllClients()
			task.wait(0.9)
			continue
		end

		while self.active and not c.eliminated and not c.locked and not c.overloaded do
			if #self:GetAlive() <= 1 or not self:HasAliveHuman() then
				return
			end
			local action: { [string]: any }
			if c.isBot then
				task.wait(0.95)
				local liveN, dudN = self:GetPodCounts()
				local liveP = if (liveN + dudN) > 0 then liveN / (liveN + dudN) else 0.5
				local canSteal, canClamp = false, false
				for _, foe in ipairs(self:GetAlive()) do
					if foe.id ~= c.id then
						if #foe.gadgets > 0 then
							canSteal = true
						end
						if not foe.clamped and not foe.overloaded then
							canClamp = true
						end
					end
				end
				local move, gIdx = BotBrain.DecideChargeMove(
					sumCells(c.cells),
					c.hearts,
					c.shield,
					c.reflector,
					c.knownPod,
					liveP,
					c.gadgets,
					#self:GetAlive(),
					canSteal,
					canClamp
				)
				if move == "GADGET" and gIdx then
					action = { type = "USE_GADGET", gadgetIndex = gIdx }
				elseif move == "CHARGE" then
					BotBrain.Speak(c.botRig, "charge")
					action = { type = "CHARGE" }
				else
					BotBrain.Speak(c.botRig, "lock")
					action = { type = "LOCK" }
				end
			else
				action = self:WaitForTurnInput(c, "CHARGE_TURN", GameConfig.TURN_TIME_SEC)
			end

			if action.type == "USE_GADGET" and type(action.gadgetIndex) == "number" then
				self:UseGadget(c, action.gadgetIndex, action.targetId)
			elseif action.type == "CHARGE" then
				local superMult = if self.modifierId == "SUPER_STORM" then 3.0 else 1.0
				local val, isSuper = drawCell(true, superMult)
				if isSuper then
					local need = math.max(1, GameConfig.MAX_CHARGE - sumCells(c.cells))
					table.insert(c.cells, need)
					c.locked = true
					self:BroadcastToast("🌟 SUPER CELL! " .. c.name .. " HIT EXACT 21 GW!", Color3.fromRGB(234, 179, 8))
				else
					table.insert(c.cells, val)
					local total = sumCells(c.cells)
					if total == GameConfig.MAX_CHARGE then
						c.locked = true
						self:BroadcastToast("⚡ PERFECT 21 GW! " .. c.name .. " locks in!", Color3.fromRGB(34, 197, 94))
					elseif total > GameConfig.MAX_CHARGE then
						c.overloaded = true
						self.phase = "OVERLOAD_ZAP"
						self:BroadcastToast(string.format("💥 OVERLOAD (%d GW)! Turret locks on %s!", total, c.name), Color3.fromRGB(239, 68, 68))
						self:SyncAllClients()
						self:FireTurret(c, c, true)
						self.phase = "CHARGE_TURN"
					end
				end
				self:SyncAllClients()
			else
				c.locked = true
				self:SyncAllClients()
			end
		end
	end

	-- SHOWDOWN: Reveal all hidden Base Cells & Crown Turret Controller!
	self.cellsRevealed = true
	self:SyncAllClients()
	if #self:GetAlive() <= 1 or not self:HasAliveHuman() then
		return
	end

	local eligible: { SeatContestant } = {}
	for _, c in ipairs(self:GetAlive()) do
		if c.locked and not c.overloaded and not c.clamped then
			table.insert(eligible, c)
		end
	end
	if #eligible == 0 then
		self:BroadcastToast("Everyone overloaded! Turret resetting...", Color3.fromRGB(249, 115, 22))
		task.wait(1.4)
		return
	end

	table.sort(eligible, function(a, b)
		return sumCells(a.cells) > sumCells(b.cells)
	end)
	local best = sumCells(eligible[1].cells)
	local tied: { SeatContestant } = {}
	for _, c in ipairs(eligible) do
		if sumCells(c.cells) == best then
			table.insert(tied, c)
		end
	end

	local winner = tied[math.random(1, #tied)]
	if #tied > 1 then
		-- Extra Combat: Tiebreaker voltage spark on losing tied contenders if next pod is LIVE
		self:BroadcastToast(string.format("⚔ TIE AT %d GW! %s claims Turret Control!", best, winner.name), Color3.fromRGB(234, 179, 8))
		if self.pods[1] == "LIVE" then
			for _, other in ipairs(tied) do
				if other.id ~= winner.id and not other.shield then
					other.hearts = math.max(0, other.hearts - 1)
					if other.hearts <= 0 then
						other.eliminated = true
					end
				end
			end
		end
	else
		self:BroadcastToast(string.format("🎯 %s WINS (%d GW) — TURRET CONTROL!", winner.name, best), Color3.fromRGB(34, 197, 94))
	end

	-- Reward eliminated spectators who made a correct FREE round-winner prediction!
	for spectatorId, predictedWinnerId in pairs(self.spectatorPredictions) do
		if predictedWinnerId == winner.id then
			local spec = self:GetContestant(spectatorId)
			if spec and spec.player and spec.player.Parent then
				PlayerDataService.AddVolts(
					spec.player,
					GameConfig.SPECTATOR_PREDICT_REWARD_VOLTS,
					MonetizationService.HasGamepass(spec.player, "VIP_HIGH_VOLTAGE")
				)
				Remotes.Get().BannerToast:FireClient(
					spec.player,
					string.format("🔮 PREDICTION HIT! +%d FREE VOLTS!", GameConfig.SPECTATOR_PREDICT_REWARD_VOLTS),
					Color3.fromRGB(34, 197, 94)
				)
			end
		end
	end

	self.phase = "TURRET_AIM"
	self.turretControllerId = winner.id
	winner.gadgetsUsedThisTurn = 0
	self:SyncAllClients()
	task.wait(0.8)

	-- Turret Controller Firing Loop (supports Drain Core Extra-Shot Gamble!)
	while self.active and not winner.eliminated and #self:GetAlive() > 1 and self:HasAliveHuman() do
		local action: { [string]: any }
		if winner.isBot then
			task.wait(1.0)
			local liveN, dudN = self:GetPodCounts()
			local dudP = if (liveN + dudN) > 0 then dudN / (liveN + dudN) else 0.5
			local move, gIdx = BotBrain.DecideTurretMove(winner.knownPod, dudP, not self.drainCoreUsed, winner.overcharge2X, winner.gadgets)
			if move == "GADGET" and gIdx then
				action = { type = "USE_GADGET", gadgetIndex = gIdx }
			elseif move == "DRAIN_CORE" then
				BotBrain.Speak(winner.botRig, "taunt")
				action = { type = "DRAIN_CORE" }
			else
				BotBrain.Speak(winner.botRig, "taunt")
				local foes: { SeatContestant } = {}
				for _, f in ipairs(self:GetAlive()) do
					if f.id ~= winner.id then
						table.insert(foes, f)
					end
				end
				table.sort(foes, function(a, b)
					local sa = (if a.reflector then -10 else 0) + (if a.shield then -3 else 0) + (5 - a.hearts) * 2
					local sb = (if b.reflector then -10 else 0) + (if b.shield then -3 else 0) + (5 - b.hearts) * 2
					return sa > sb
				end)
				action = { type = "FIRE_TARGET", targetId = foes[1].id }
			end
		else
			action = self:WaitForTurnInput(winner, "TURRET_AIM", GameConfig.TURRET_AIM_TIME_SEC)
		end

		if action.type == "USE_GADGET" and type(action.gadgetIndex) == "number" then
			self:UseGadget(winner, action.gadgetIndex, action.targetId)
		elseif action.type == "DRAIN_CORE" and not self.drainCoreUsed then
			self.drainCoreUsed = true
			self:BroadcastToast("🔋 " .. winner.name .. " DRAINS THE CORE COIL FOR AN EXTRA SHOT!", Color3.fromRGB(234, 179, 8))
			local pod = self:FireTurret(winner, winner, true)
			if pod == "DUD" and not winner.eliminated then
				self.turretBonusDmg += 1
				self:BroadcastToast("🔥 DUD DRAIN! " .. winner.name .. " EARNED AN EXTRA SHOT (+1 DMG)!", Color3.fromRGB(34, 197, 94))
			else
				break
			end
		else
			local tgt: SeatContestant? = if type(action.targetId) == "string" then self:GetContestant(action.targetId) else nil
			if not tgt or tgt.eliminated or tgt.id == winner.id then
				for _, f in ipairs(self:GetAlive()) do
					if f.id ~= winner.id then
						tgt = f
						break
					end
				end
			end
			if tgt then
				self:FireTurret(winner, tgt, false)

				-- Extra Combat: Coward's Low-Power Surge Check if 3+ survivors remain!
				if not self.cowardCheckUsed and #self:GetAlive() >= 3 then
					local lowest: SeatContestant? = nil
					for _, p in ipairs(self:GetAlive()) do
						if p.id ~= winner.id and p.id ~= tgt.id and p.locked and not p.overloaded and sumCells(p.cells) < GameConfig.COWARD_CHARGE_THRESHOLD then
							if not lowest or sumCells(p.cells) < sumCells(lowest.cells) then
								lowest = p
							end
						end
					end
					if lowest then
						self.cowardCheckUsed = true
						self:BroadcastToast("⚠ LOW-POWER SURGE CHECK! " .. lowest.name .. " hid under 16 GW!", Color3.fromRGB(239, 68, 68))
						self:FireTurret(lowest, lowest, true)
					end
				end
			end
			break
		end
	end
end

function TableMatchController:StartMatch(humans: { Player }, totalSeats: number)
	if self.active then
		return
	end
	self.active = true
	self.round = 1
	self.overtimeTriggered = false
	self.contestants = {}

	local seatCount = math.clamp(totalSeats, GameConfig.MIN_PLAYERS_PER_TABLE, GameConfig.MAX_PLAYERS_PER_TABLE)
	for i = 1, #humans do
		local p = humans[i]
		local isVip = MonetizationService.HasGamepass(p, "VIP_HIGH_VOLTAGE")
		local hasStarterShield = MonetizationService.HasGamepass(p, "EXTRA_GADGET_SLOT")
		local profile = PlayerDataService.GetProfile(p)
		local chairSkinId = if isVip and profile.EquippedChair == "CYBER_BLUE" then "SOLAR_VIP" else profile.EquippedChair
		local maxH = GameConfig.STARTING_HEARTS + (if isVip then GameConfig.VIP_BONUS_HEARTS else 0)
		local entry: SeatContestant = {
			id = "p_" .. tostring(p.UserId),
			name = p.DisplayName,
			seatIndex = i,
			isBot = false,
			player = p,
			botRig = nil,
			hearts = maxH,
			maxHearts = maxH,
			cells = {},
			gadgets = {},
			gadgetsUsedThisTurn = 0,
			locked = false,
			overloaded = false,
			eliminated = false,
			clamped = false,
			shield = hasStarterShield,
			reflector = false,
			overcharge2X = false,
			knownPod = nil,
			xrayActive = false,
			revivedOnce = false,
			bountyActive = false,
			chairSkinId = chairSkinId,
		}
		table.insert(self.contestants, entry)
		self:SeatPlayer(p, self.arena.seats[i])
	end

	-- Auto-backfill remaining seats with smart R15 AI Bots so matches ALWAYS launch fast!
	local botCounter = 1
	for seatIdx = #humans + 1, seatCount do
		local bName = BotBrain.PickName(botCounter)
		local rig = BotBrain.SpawnBotRig(bName, self.arena.seats[seatIdx].seat, botCounter)
		table.insert(self.contestants, {
			id = "bot_" .. tostring(seatIdx),
			name = bName .. " [BOT]",
			seatIndex = seatIdx,
			isBot = true,
			player = nil,
			botRig = rig,
			hearts = GameConfig.STARTING_HEARTS,
			maxHearts = GameConfig.STARTING_HEARTS,
			cells = {},
			gadgets = {},
			gadgetsUsedThisTurn = 0,
			locked = false,
			overloaded = false,
			eliminated = false,
			clamped = false,
			shield = false,
			reflector = false,
			overcharge2X = false,
			knownPod = nil,
			xrayActive = false,
			revivedOnce = false,
			bountyActive = false,
			chairSkinId = "CYBER_BLUE",
		})
		botCounter += 1
	end

	task.spawn(function()
		while self.active and #self:GetAlive() > 1 and self:HasAliveHuman() do
			self:RunRound()
			-- Reward surviving humans with free Volts every round
			for _, c in ipairs(self:GetAlive()) do
				if c.player and c.player.Parent then
					PlayerDataService.AddVolts(
						c.player,
						GameConfig.VOLTS_PER_ROUND_SURVIVED,
						MonetizationService.HasGamepass(c.player, "VIP_HIGH_VOLTAGE")
					)
				end
			end
			self.round += 1
			task.wait(GameConfig.ROUND_INTERMISSION_SEC)
		end

		local alive = self:GetAlive()
		if #alive == 1 and alive[1].player then
			local champ = alive[1]
			PlayerDataService.RecordWin(champ.player :: Player, MonetizationService.HasGamepass(champ.player :: Player, "VIP_HIGH_VOLTAGE"))
			self:BroadcastToast("🏆 " .. champ.name .. " WON THE VOLTAGE CIRCLE! (+120 VOLTS)", Color3.fromRGB(234, 179, 8))
		else
			self:BroadcastToast("⚡ MATCH COMPLETE — RETURNING TO LOBBY!", Color3.fromRGB(56, 189, 248))
		end

		for _, c in ipairs(self.contestants) do
			if c.player and c.player.Parent and (#alive ~= 1 or alive[1].id ~= c.id) then
				PlayerDataService.ResetStreak(c.player)
			end
		end

		task.wait(3.2)
		self.active = false
		self.phase = "IDLE"
		self:ReturnPlayersToLobby()
		if self.onMatchFinished then
			self.onMatchFinished(self.arena.arenaId)
		end
	end)
end

return TableMatchController
