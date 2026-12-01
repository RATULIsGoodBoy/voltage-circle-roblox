--!strict
-- TableMatchController.luau
-- Server-authoritative match state machine for a single Voltage Circle Arena Table.
-- Hardened v3.0 Gold Master (Gate 4 Beta Hardened): strict allowlists, SurvivalPrompt anti-spoofing,
-- bot gadget-cap deadlock guard, turn-level anti-stall timers, simultaneous-death safe Defib Revive,
-- anti-churn OP Power caps, live Chair/Beam cosmetics, anticipation pause, and WARDEN OVERSEER Overtime Boss.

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
	isBoss: boolean,
	personality: BotBrain.BotPersonality?,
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
	equippedBeamId: string,
	equippedBeamColor: Color3,
}

type SurvivalPromptState = {
	playerId: string,
	kind: "PANIC" | "REVIVE",
	canReflect: boolean,
	resolved: boolean,
	choice: string?,
}

export type TableMatch = {
	arena: ArenaBuilder.ArenaRig,
	lobbySpawn: Vector3,
	active: boolean,
	round: number,
	modifierId: string,
	phase: string,
	firingTurret: boolean,
	contestants: { SeatContestant },
	pods: { string },
	currentTurnIdx: number,
	turretControllerId: string?,
	turretBonusDmg: number,
	drainCoreUsed: boolean,
	cellsRevealed: boolean,
	overtimeTriggered: boolean,
	cowardCheckUsed: boolean,
	roundEmpCount: number,
	roundOpUsedByUser: { [number]: number },
	matchPerfect21ByUser: { [number]: number },
	tauntCooldownByUser: { [number]: number },
	spectatorPredictions: { [string]: string },
	pendingAction: {
		kind: string,
		actorId: string,
		resolved: boolean,
		result: any,
	}?,
	pendingSurvivals: { [string]: SurvivalPromptState },
	activeSurvivalPrompts: number,
	playerRemovingConn: RBXScriptConnection?,
	charAddedConns: { RBXScriptConnection },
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

local function isValidIntInRange(n: any, minVal: number, maxVal: number): boolean
	return type(n) == "number" and n == n and math.abs(n) ~= math.huge and math.floor(n) == n and n >= minVal and n <= maxVal
end

local function getBeamColor(beamId: string): Color3
	local meta = CosmeticCatalog.BEAMS[beamId]
	return if meta then meta.beamColor else Color3.fromRGB(239, 68, 68)
end

local function makePodBatch(): { string }
	local count = math.random(4, 6)
	local liveCount = math.random(math.max(1, math.floor(count / 3)), count - 1)
	local batch: { string } = {}
	for i = 1, count do
		table.insert(batch, if i <= liveCount then "LIVE" else "DUD")
	end
	for i = #batch, 2, -1 do
		local j = math.random(1, i)
		batch[i], batch[j] = batch[j], batch[i]
	end
	return batch
end

local function drawCell(allowSuper: boolean, superMult: number?): (number, boolean)
	local rate = GameConfig.SUPER_CELL_CHANCE * (superMult or 1.0)
	if allowSuper and math.random() < rate then
		return 0, true -- Super Cell -> auto-snaps charge to exact 21 GW!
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
		firingTurret = false,
		contestants = {},
		pods = {},
		currentTurnIdx = 1,
		turretControllerId = nil,
		turretBonusDmg = 0,
		drainCoreUsed = false,
		cellsRevealed = false,
		overtimeTriggered = false,
		cowardCheckUsed = false,
		roundEmpCount = 0,
		roundOpUsedByUser = {},
		matchPerfect21ByUser = {},
		tauntCooldownByUser = {},
		spectatorPredictions = {},
		pendingAction = nil,
		pendingSurvivals = {},
		activeSurvivalPrompts = 0,
		playerRemovingConn = nil,
		charAddedConns = {},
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

function TableMatchController:HasConnectedHuman(): boolean
	for _, c in ipairs(self.contestants) do
		if not c.isBot and c.player and c.player.Parent then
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
	fxPayload.arenaId = self.arena.arenaId
	local remotes = Remotes.Get()
	for _, c in ipairs(self.contestants) do
		if c.player and c.player.Parent then
			remotes.TableFX:FireClient(c.player, fxPayload)
		end
	end
end

function TableMatchController:RefreshPlayerCosmetics(player: Player)
	local actor = self:GetContestantByPlayer(player)
	if not actor then
		return
	end
	local profile = PlayerDataService.GetProfile(player)
	actor.chairSkinId = profile.EquippedChair
	actor.equippedBeamId = profile.EquippedBeam
	actor.equippedBeamColor = getBeamColor(profile.EquippedBeam)
	self:SyncAllClients()
end

function TableMatchController:HandlePlayerRemoving(player: Player)
	if not self.active then
		return
	end
	local seat = self:GetContestantByPlayer(player)
	if not seat then
		return
	end
	seat.eliminated = true
	seat.hearts = 0
	seat.shield = false
	seat.reflector = false
	seat.bountyActive = false
	seat.overcharge2X = false

	local surv = self.pendingSurvivals[seat.id]
	if surv and not surv.resolved then
		surv.choice = "SKIP"
		surv.resolved = true
	end

	if self.pendingAction and self.pendingAction.actorId == seat.id and not self.pendingAction.resolved then
		self.pendingAction.result = if self.pendingAction.kind == "CHARGE_TURN" then { type = "LOCK" } else { type = "FIRE_TARGET" }
		self.pendingAction.resolved = true
	end

	self:BroadcastToast("🔌 " .. seat.name .. " disconnected — Containment Chair powered down!", Color3.fromRGB(148, 163, 184))
	self:SyncAllClients()
end

function TableMatchController:UpdateArenaBillboards()
	local maxCharge = 0
	local aliveCount = 0
	for _, seatRig in ipairs(self.arena.seats) do
		local found: SeatContestant? = nil
		for _, c in ipairs(self.contestants) do
			if c.seatIndex == seatRig.seatIndex then
				-- Prefer active occupant if an eliminated entry ever shared an index
				if not found or (found.eliminated and not c.eliminated) then
					found = c
				end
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
			if not found.eliminated and found.hearts > 0 then
				aliveCount += 1
				if total > maxCharge and not found.overloaded then
					maxCharge = total
				end
			end
			local isTurn = (self.phase == "CHARGE_TURN" and self.contestants[self.currentTurnIdx] == found)
			local isCtrl = (self.phase == "TURRET_AIM" and self.turretControllerId == found.id)
			local bossTag = if found.isBoss then " [👑 BOSS]" else ""
			seatRig.statusLabel.Text = found.name
				.. bossTag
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
			seatRig.shieldDome.Transparency = if found.shield and not found.eliminated then 0.52 else 1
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

	-- Update Plasma Core intensity & BOTH faces of overhead Arena status signs (fixes PERF-01)
	if (ArenaBuilder :: any).UpdateCoreIntensity then
		(ArenaBuilder :: any).UpdateCoreIntensity(self.arena, maxCharge, self.overtimeTriggered)
	end
	local statusText: string
	if self.active then
		local modMeta = (GameConfig.ROUND_MODIFIERS :: any)[self.modifierId] or GameConfig.ROUND_MODIFIERS.STANDARD
		local prefix = if self.overtimeTriggered then "👑 BOSS OVERTIME" else ("ROUND " .. tostring(self.round))
		statusText = string.format("%s · %s · %d ALIVE · MAX %d/21 GW", prefix, modMeta.name, aliveCount, maxCharge)
	else
		statusText = "ARENA READY · STEP ON A QUEUE PAD TO PLAY!"
	end
	local labels = (self.arena :: any).statusLabels :: { TextLabel }?
	if labels then
		for _, lbl in ipairs(labels) do
			lbl.Text = statusText
		end
	elseif (self.arena :: any).statusLabel then
		((self.arena :: any).statusLabel :: TextLabel).Text = statusText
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
					isBoss = c.isBoss,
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
			local uid = viewer.player.UserId
			remotes.StateUpdate:FireClient(viewer.player, {
				inMatch = self.active,
				arenaId = self.arena.arenaId,
				arenaCenter = self.arena.center,
				round = self.round,
				modifierId = self.modifierId,
				modifierName = modMeta.name,
				modifierDesc = modMeta.shortDesc,
				phase = self.phase,
				cellsRevealed = self.cellsRevealed,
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
				empRemaining = math.max(0, GameConfig.MAX_EMP_NUKES_PER_ROUND - self.roundEmpCount),
				opRemainingThisRound = math.max(0, GameConfig.MAX_OP_POWERS_PER_ROUND_PER_PLAYER - (self.roundOpUsedByUser[uid] or 0)),
				perfect21Remaining = math.max(0, GameConfig.MAX_PERFECT_21_PER_MATCH - (self.matchPerfect21ByUser[uid] or 0)),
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
			if hum and hum.Parent and self.active then
				seatRig.seat:Sit(hum)
			end
		end)
	end
end

-- Complete idempotent Arena reset (Mandate GL-PERF-04 / PERF-01)
function TableMatchController:ResetTable()
	local remotes = Remotes.Get()
	for _, c in ipairs(self.contestants) do
		if c.botRig then
			c.botRig:Destroy()
			c.botRig = nil
		end
		if c.player and c.player.Parent then
			remotes.SurvivalPrompt:FireClient(c.player, { kind = "CLOSE" })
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

	-- Sweep any stray Bot_* or Boss_* models under this Arena
	for _, desc in ipairs(self.arena.model:GetDescendants()) do
		if desc:IsA("Model") and (string.sub(desc.Name, 1, 4) == "Bot_" or string.sub(desc.Name, 1, 5) == "Boss_") then
			desc:Destroy()
		end
	end

	self.arena.laserBeam.Enabled = false
	self.arena.laserBeam.Attachment1 = nil
	self.arena.laserBeam.Color = ColorSequence.new(Color3.fromRGB(239, 68, 68))
	for _, s in ipairs(self.arena.seats) do
		s.seat.Disabled = true
		s.shieldDome.Transparency = 1
		s.ringPart.Color = Color3.fromRGB(30, 41, 59)
		s.statusLabel.Text = "OPEN SEAT"
		s.chargeLabel.Text = "--"
		s.heartsLabel.Text = ""
	end

	if self.playerRemovingConn then
		self.playerRemovingConn:Disconnect()
		self.playerRemovingConn = nil
	end
	for _, conn in ipairs(self.charAddedConns) do
		conn:Disconnect()
	end
	self.charAddedConns = {}

	self.active = false
	self.round = 1
	self.modifierId = "STANDARD"
	self.phase = "IDLE"
	self.firingTurret = false
	self.currentTurnIdx = 1
	self.turretBonusDmg = 0
	self.drainCoreUsed = false
	self.cellsRevealed = false
	self.cowardCheckUsed = false
	self.contestants = {}
	self.pods = {}
	self.turretControllerId = nil
	self.pendingAction = nil
	self.pendingSurvivals = {}
	self.activeSurvivalPrompts = 0
	self.spectatorPredictions = {}
	self.roundEmpCount = 0
	self.roundOpUsedByUser = {}
	self.matchPerfect21ByUser = {}
	self.tauntCooldownByUser = {}
	self.overtimeTriggered = false

	self:UpdateArenaBillboards()
end

function TableMatchController:AimTurretAtSeat(seatIndex: number, beamColor: Color3?)
	local targetRig = self.arena.seats[seatIndex]
	if not targetRig then
		return
	end
	local pivotPos = self.arena.turretPivot.Position
	local look = CFrame.lookAt(pivotPos, Vector3.new(targetRig.worldPos.X, pivotPos.Y, targetRig.worldPos.Z))
	self.arena.turretPivot.CFrame = look
	self.arena.turretBarrel.CFrame = look * CFrame.new(0, 0.3, -2.4)
	self.arena.laserBeam.Color = ColorSequence.new(beamColor or Color3.fromRGB(239, 68, 68))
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
		local podText = if self.modifierId == "BLACKOUT_CORE" then "?? LIVE · ?? DUD (BLACKOUT!)" else string.format("%d LIVE · %d DUD PODS!", live, dud)
		self:BroadcastToast("🔋 CORE RELOADED: " .. podText, Color3.fromRGB(56, 189, 248))
	end
end

-- Impulse Survival Window ("Stuck / About to Die" Robux Prompt) — tracks exact window & canReflect (fixes SEC-02)
function TableMatchController:RunSurvivalPrompt(target: SeatContestant, kind: "PANIC" | "REVIVE", canReflect: boolean): boolean
	if target.isBot or not target.player or not target.player.Parent then
		return false
	end
	if self.pendingSurvivals[target.id] then
		return false
	end

	local duration = if kind == "REVIVE" then GameConfig.REVIVE_WINDOW_SEC else GameConfig.PANIC_PROMPT_SEC
	local promptState: SurvivalPromptState = {
		playerId = target.id,
		kind = kind,
		canReflect = canReflect,
		resolved = false,
		choice = nil,
	}
	self.pendingSurvivals[target.id] = promptState
	self.activeSurvivalPrompts += 1

	local profile = PlayerDataService.GetProfile(target.player)
	Remotes.Get().SurvivalPrompt:FireClient(target.player, {
		kind = kind,
		durationSec = duration,
		canReflect = canReflect,
		freeReviveTickets = profile.FreeReviveTickets,
	})

	local deadline = os.clock() + duration
	while self.active and not promptState.resolved and os.clock() < deadline do
		if not target.player or not target.player.Parent then
			promptState.choice = "SKIP"
			promptState.resolved = true
			break
		end
		task.wait(0.1)
	end

	local bought = (promptState.choice == "SAVED")
	self.pendingSurvivals[target.id] = nil
	self.activeSurvivalPrompts = math.max(0, self.activeSurvivalPrompts - 1)
	if target.player and target.player.Parent then
		Remotes.Get().SurvivalPrompt:FireClient(target.player, { kind = "CLOSE" })
	end
	return bought
end

function TableMatchController:WaitForActiveRevives()
	local guardDeadline = os.clock() + GameConfig.REVIVE_WINDOW_SEC + 1.5
	while self.active and self.activeSurvivalPrompts > 0 and os.clock() < guardDeadline do
		task.wait(0.1)
	end
end

-- Unified Fatal Hit Handler: guarantees 8s Defib Revive chance for humans & awards Elimination + Bounty Volts (fixes CONC-02)
function TableMatchController:ResolveFatalHit(victim: SeatContestant, killer: SeatContestant?)
	if victim.eliminated or victim.hearts > 0 then
		return
	end
	local existingPrompt = self.pendingSurvivals[victim.id]
	if existingPrompt and existingPrompt.kind == "REVIVE" and not existingPrompt.resolved then
		return -- Another concurrent lethal check is already hosting their 8s Revive countdown
	end

	local revived = false
	if not victim.isBot and not victim.revivedOnce and victim.player and victim.player.Parent then
		revived = self:RunSurvivalPrompt(victim, "REVIVE", false)
	end
	if revived or victim.hearts > 0 or victim.eliminated then
		return
	end

	victim.eliminated = true
	self:BroadcastToast("💀 " .. victim.name .. " WAS ELIMINATED!", Color3.fromRGB(239, 68, 68))

	if killer and killer.player and killer.player.Parent and killer.id ~= victim.id then
		local bonus = 0
		if victim.bountyActive then
			victim.bountyActive = false
			bonus = GameConfig.BOUNTY_BONUS_VOLTS
			self:BroadcastToast(
				"🎯 BOUNTY CLAIMED! " .. killer.name .. " collected +" .. tostring(bonus) .. " Bonus Volts!",
				Color3.fromRGB(250, 204, 21)
			)
		end
		PlayerDataService.AddVolts(
			killer.player,
			GameConfig.VOLTS_PER_ELIMINATION + bonus,
			MonetizationService.HasGamepass(killer.player, "VIP_HIGH_VOLTAGE")
		)
	end
	self:SyncAllClients()
end

-- Strict Pre-Purchase & Server-Authoritative Eligibility Check (fixes SEC-02, SEC-04, CONC-02)
function TableMatchController:CanUseMonetizationPower(player: Player, productKey: string): (boolean, string?)
	if not self.active then
		return false, "Match is not active right now!"
	end
	local actor = self:GetContestantByPlayer(player)
	if not actor then
		return false, "You are not seated at this Arena!"
	end

	local surv = self.pendingSurvivals[actor.id]

	-- 1. Survival Prompts: strictly gated to their live server-opened countdown window (SEC-02)
	if productKey == "EMERGENCY_REVIVE" then
		if actor.revivedOnce then
			return false, "Defib Revive can only be used once per match!"
		end
		if not surv or surv.resolved or surv.kind ~= "REVIVE" then
			return false, "Defib Revive is only available during the 8s Revive countdown!"
		end
		return true, nil
	elseif productKey == "PANIC_TITAN_SHIELD" then
		if actor.eliminated or actor.hearts <= 0 or actor.shield then
			return false, "Titan Shield cannot be deployed right now!"
		end
		if not surv or surv.resolved or surv.kind ~= "PANIC" then
			return false, "Instant Titan Shield is only available during a Panic warning!"
		end
		return true, nil
	elseif productKey == "PANIC_UNO_REFLECT" then
		if actor.eliminated or actor.hearts <= 0 or actor.reflector then
			return false, "Uno Reflector cannot be armed right now!"
		end
		if not surv or surv.resolved or surv.kind ~= "PANIC" or not surv.canReflect then
			return false, "Instant Uno Reflect is only available when a rival aims at you!"
		end
		return true, nil
	end

	-- 2. Offensive / Tactical OP Powers: only during active combat turns when no turret shot/revive is mid-flight (CONC-02)
	if self.phase ~= "CHARGE_TURN" and self.phase ~= "TURRET_AIM" then
		return false, "Wait for the active combat round to use OP powers!"
	end
	if self.firingTurret or self.activeSurvivalPrompts > 0 then
		return false, "Wait until the current Turret discharge finishes!"
	end
	if actor.eliminated or actor.hearts <= 0 then
		return false, "Eliminated spectators cannot activate combat OP powers!"
	end

	local uid = player.UserId
	local opThisRound = self.roundOpUsedByUser[uid] or 0
	if opThisRound >= GameConfig.MAX_OP_POWERS_PER_ROUND_PER_PLAYER then
		return false, "OP Power cooldown: max 1 OP Power per round!"
	end

	if productKey == "OP_EMP_NUKE" then
		if self.roundEmpCount >= GameConfig.MAX_EMP_NUKES_PER_ROUND then
			return false, "Table EMP limit reached (max 1 EMP Nuke per round)!"
		end
		return true, nil
	elseif productKey == "OP_PERFECT_21" then
		if self.phase ~= "CHARGE_TURN" then
			return false, "Perfect 21 can only be activated during the Charge Phase!"
		end
		if actor.overloaded or actor.clamped then
			return false, "Cannot use Perfect 21 while Overloaded or Shock-Clamped!"
		end
		if sumCells(actor.cells) >= GameConfig.MAX_CHARGE then
			return false, "You are already at 21 GW!"
		end
		local usedMatch = self.matchPerfect21ByUser[uid] or 0
		if usedMatch >= GameConfig.MAX_PERFECT_21_PER_MATCH then
			return false, "Perfect 21 limit reached (max 2 per match)!"
		end
		return true, nil
	elseif productKey == "OP_XRAY_VISION" then
		if actor.xrayActive then
			return false, "X-Ray Vision is already active this round!"
		end
		return true, nil
	elseif productKey == "REVENGE_BOUNTY" then
		for _, rival in ipairs(self:GetAlive()) do
			if rival.id ~= actor.id and not rival.bountyActive then
				return true, nil
			end
		end
		return false, "All active rivals already carry a Bounty marker!"
	end

	return false, "Unknown combat power."
end

-- Called by MonetizationService when a Robux Developer Product (or Studio Test) succeeds!
function TableMatchController:ApplyMonetizationPower(player: Player, productKey: string): boolean
	local allowed = self:CanUseMonetizationPower(player, productKey)
	if not allowed then
		return false
	end
	local actor = self:GetContestantByPlayer(player)
	if not actor then
		return false
	end
	local uid = player.UserId

	if productKey == "EMERGENCY_REVIVE" then
		local surv = self.pendingSurvivals[actor.id]
		if actor.revivedOnce or not surv or surv.resolved or surv.kind ~= "REVIVE" then
			return false
		end
		actor.revivedOnce = true
		actor.eliminated = false
		actor.hearts = math.min(actor.maxHearts, 2)
		actor.shield = true
		surv.choice = "SAVED"
		surv.resolved = true
		self:BroadcastToast("⚡ " .. actor.name .. " USED DEFIB REVIVE (+2 HEARTS + SHIELD)!", Color3.fromRGB(34, 197, 94))
		self:BroadcastFX({ kind = "REVIVE", seatIndex = actor.seatIndex })
		self:SyncAllClients()
		return true
	elseif productKey == "PANIC_TITAN_SHIELD" then
		local surv = self.pendingSurvivals[actor.id]
		if not surv or surv.resolved or surv.kind ~= "PANIC" then
			return false
		end
		actor.shield = true
		surv.choice = "SAVED"
		surv.resolved = true
		self:BroadcastToast("🛡 " .. actor.name .. " DEPLOYED INSTANT TITAN SHIELD!", Color3.fromRGB(56, 189, 248))
		self:BroadcastFX({ kind = "SHIELD_BLOCK", seatIndex = actor.seatIndex })
		self:SyncAllClients()
		return true
	elseif productKey == "PANIC_UNO_REFLECT" then
		local surv = self.pendingSurvivals[actor.id]
		if not surv or surv.resolved or surv.kind ~= "PANIC" or not surv.canReflect then
			return false
		end
		actor.reflector = true
		surv.choice = "SAVED"
		surv.resolved = true
		self:BroadcastToast("🧲 " .. actor.name .. " ARMED INSTANT UNO REFLECTOR!", Color3.fromRGB(244, 63, 94))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_PERFECT_21" then
		self.roundOpUsedByUser[uid] = (self.roundOpUsedByUser[uid] or 0) + 1
		self.matchPerfect21ByUser[uid] = (self.matchPerfect21ByUser[uid] or 0) + 1
		actor.cells = { 10, 11 }
		actor.locked = true
		actor.overloaded = false
		actor.overcharge2X = true
		if self.pendingAction and self.pendingAction.actorId == actor.id and self.pendingAction.kind == "CHARGE_TURN" then
			self.pendingAction.result = { type = "LOCK" }
			self.pendingAction.resolved = true
		end
		self:BroadcastToast("👑 " .. actor.name .. " ACTIVATED PERFECT 21 OVERDRIVE (+2X ZAP)!", Color3.fromRGB(234, 179, 8))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_XRAY_VISION" then
		self.roundOpUsedByUser[uid] = (self.roundOpUsedByUser[uid] or 0) + 1
		actor.xrayActive = true
		self:BroadcastToast("👁️ " .. actor.name .. " ACTIVATED FULL X-RAY VISION!", Color3.fromRGB(56, 189, 248))
		self:SyncAllClients()
		return true
	elseif productKey == "OP_EMP_NUKE" then
		self.roundEmpCount += 1
		self.roundOpUsedByUser[uid] = (self.roundOpUsedByUser[uid] or 0) + 1
		self:BroadcastToast("💥 " .. actor.name .. " LAUNCHED ORBITAL EMP TABLE NUKE (-1 HEART ALL RIVALS)!", Color3.fromRGB(239, 68, 68))
		self:BroadcastFX({ kind = "EMP_NUKE", shooterSeat = actor.seatIndex })
		local fatalRivals: { SeatContestant } = {}
		for _, rival in ipairs(self:GetAlive()) do
			if rival.id ~= actor.id then
				if rival.shield then
					rival.shield = false
					self:BroadcastFX({ kind = "SHIELD_BLOCK", seatIndex = rival.seatIndex })
				else
					rival.hearts = math.max(0, rival.hearts - 1)
					if rival.hearts <= 0 then
						table.insert(fatalRivals, rival)
					end
				end
			end
		end
		-- Honor 8s Second-Chance Defib Revive concurrently for all fatal human EMP victims (GL-MON-02)
		for _, victim in ipairs(fatalRivals) do
			if victim.isBot or victim.revivedOnce then
				self:ResolveFatalHit(victim, actor)
			else
				task.spawn(function()
					self:ResolveFatalHit(victim, actor)
				end)
			end
		end
		self:SyncAllClients()
		return true
	elseif productKey == "REVENGE_BOUNTY" then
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
		self.roundOpUsedByUser[uid] = (self.roundOpUsedByUser[uid] or 0) + 1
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
		local surv = self.pendingSurvivals[actor.id]
		if surv and not surv.resolved then
			surv.choice = "SKIP"
			surv.resolved = true
		end
		return
	end

	-- Spectator Free Prediction: strictly locked before Showdown reveal (fixes SEC-06)
	if actionType == "PREDICT_WINNER" and actor.eliminated and (self.phase == "POD_LOAD" or self.phase == "CHARGE_TURN") and not self.cellsRevealed and type(payload.targetId) == "string" and #payload.targetId <= 32 then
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

	-- Quick-Taunt: strictly server-allowlisted preset lines only (fixes SEC-01 Roblox ToS compliance!)
	if actionType == "QUICK_TAUNT" and type(payload.text) == "string" then
		if not (GameConfig.ALLOWED_TAUNTS :: any)[payload.text] then
			return
		end
		local now = os.clock()
		local lastAt = self.tauntCooldownByUser[player.UserId] or 0
		if now - lastAt < GameConfig.TAUNT_COOLDOWN_SEC then
			return
		end
		self.tauntCooldownByUser[player.UserId] = now
		self:BroadcastFX({ kind = "SPEECH", seatIndex = actor.seatIndex, name = actor.name, text = payload.text })
		return
	end

	-- Match-scoped OP / Survival product trigger (rejects global products to prevent scope mixing — SEC-07)
	if actionType == "BUY_OP_POWER" and type(payload.productKey) == "string" and #payload.productKey <= 32 then
		if not MonetizationService.IsGlobalProduct(payload.productKey) then
			MonetizationService.PromptProduct(player, payload.productKey)
		end
		return
	end

	if actor.eliminated or actor.hearts <= 0 then
		return
	end
	if not self.pendingAction or self.pendingAction.actorId ~= actor.id or self.pendingAction.resolved then
		return
	end

	if self.pendingAction.kind == "CHARGE_TURN" then
		if actionType == "CHARGE" or actionType == "LOCK" then
			self.pendingAction.result = { type = actionType }
			self.pendingAction.resolved = true
		elseif actionType == "USE_GADGET" and actor.gadgetsUsedThisTurn < GameConfig.MAX_GADGETS_PER_TURN and isValidIntInRange(payload.gadgetIndex, 1, #actor.gadgets) then
			local safeTarget: string? = if type(payload.targetId) == "string" and #payload.targetId <= 32 then payload.targetId else nil
			self.pendingAction.result = { type = "USE_GADGET", gadgetIndex = payload.gadgetIndex, targetId = safeTarget }
			self.pendingAction.resolved = true
		end
	elseif self.pendingAction.kind == "TURRET_AIM" then
		if actionType == "DRAIN_CORE" and not self.drainCoreUsed then
			self.pendingAction.result = { type = "DRAIN_CORE" }
			self.pendingAction.resolved = true
		elseif actionType == "FIRE_TARGET" then
			local safeTarget: string? = if type(payload.targetId) == "string" and #payload.targetId <= 32 then payload.targetId else nil
			self.pendingAction.result = { type = "FIRE_TARGET", targetId = safeTarget }
			self.pendingAction.resolved = true
		elseif actionType == "USE_GADGET" and actor.gadgetsUsedThisTurn < GameConfig.MAX_GADGETS_PER_TURN and isValidIntInRange(payload.gadgetIndex, 1, #actor.gadgets) then
			local safeTarget: string? = if type(payload.targetId) == "string" and #payload.targetId <= 32 then payload.targetId else nil
			self.pendingAction.result = { type = "USE_GADGET", gadgetIndex = payload.gadgetIndex, targetId = safeTarget }
			self.pendingAction.resolved = true
		end
	end
end

function TableMatchController:UseGadget(actor: SeatContestant, gadgetIndex: number, targetId: string?): boolean
	if actor.eliminated or actor.hearts <= 0 then
		return false
	end
	if not isValidIntInRange(gadgetIndex, 1, #actor.gadgets) then
		return false
	end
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
		if targetId and targetId ~= actor.id then
			target = self:GetContestant(targetId)
		end
		if not target or target.id == actor.id then
			target = nil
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
		if not target or target.eliminated or target.id == actor.id then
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
	self.firingTurret = true
	self:EnsurePodsLoaded()

	-- Check Uno Reflector before firing!
	local finalTarget = target
	local reflected = false
	local beamColor = shooter.equippedBeamColor
	if not isDrainCore and target.id ~= shooter.id and target.reflector then
		target.reflector = false
		finalTarget = shooter
		reflected = true
		beamColor = Color3.fromRGB(244, 63, 94)
		self:BroadcastToast("🧲 UNO REFLECTOR! " .. target.name .. " bounced the beam 180° back at " .. shooter.name .. "!", Color3.fromRGB(244, 63, 94))
		self:BroadcastFX({ kind = "UNO_REFLECT", fromSeat = target.seatIndex, seatIndex = shooter.seatIndex })
	end

	self:AimTurretAtSeat(finalTarget.seatIndex, beamColor)
	self:BroadcastFX({ kind = "AIM", shooterSeat = shooter.seatIndex, seatIndex = finalTarget.seatIndex })
	if finalTarget.isBot then
		BotBrain.Speak(finalTarget.botRig, if finalTarget.isBoss then "boss" else "cower")
	end

	-- Panic Survival Robux Prompt: if human is unshielded & at 1 Heart (or Overloaded), give 5s impulse shield/reflect chance!
	if not finalTarget.isBot and not finalTarget.shield and not finalTarget.eliminated and (finalTarget.hearts <= 1 or finalTarget.overloaded) then
		local canReflect = (finalTarget.id ~= shooter.id and not isDrainCore)
		self:RunSurvivalPrompt(finalTarget, "PANIC", canReflect)
		if canReflect and finalTarget.reflector then
			local reflectorSeat = finalTarget.seatIndex
			finalTarget.reflector = false
			finalTarget = shooter
			reflected = true
			beamColor = Color3.fromRGB(244, 63, 94)
			self:AimTurretAtSeat(finalTarget.seatIndex, beamColor)
			self:BroadcastToast("🧲 INSTANT REFLECT! Beam spins 180° back at " .. shooter.name .. "!", Color3.fromRGB(244, 63, 94))
			self:BroadcastFX({ kind = "UNO_REFLECT", fromSeat = reflectorSeat, seatIndex = finalTarget.seatIndex })
		end
	else
		task.wait(0.65)
	end

	-- Dramatic 0.55s Anticipation Pause before Plasma Pod discharges!
	self:BroadcastFX({
		kind = "ANTICIPATION",
		shooterSeat = shooter.seatIndex,
		seatIndex = finalTarget.seatIndex,
		duration = GameConfig.ANTICIPATION_PAUSE_SEC,
	})
	task.wait(GameConfig.ANTICIPATION_PAUSE_SEC)

	local pod = table.remove(self.pods, 1) :: string
	for _, c in ipairs(self.contestants) do
		c.knownPod = nil
	end
	local modBonus = if self.modifierId == "DOUBLE_SURGE" then 1 else 0
	local dmg = 1 + (if shooter.overcharge2X then 1 else 0) + self.turretBonusDmg + modBonus
	shooter.overcharge2X = false

	if pod == "LIVE" then
		self.turretBonusDmg = 0
		if finalTarget.eliminated then
			-- Target disconnected during countdown: safely skip damage
		elseif finalTarget.shield then
			finalTarget.shield = false
			self:BroadcastFX({ kind = "SHIELD_BLOCK", seatIndex = finalTarget.seatIndex })
			self:BroadcastToast("🛡 SHIELD BLOCKED THE LIVE SURGE on " .. finalTarget.name .. "!", Color3.fromRGB(34, 197, 94))
		else
			finalTarget.hearts = math.max(0, finalTarget.hearts - dmg)
			local fxKind = if reflected then "UNO_REFLECT" else "LIVE_ZAP"
			self:BroadcastFX({ kind = fxKind, seatIndex = finalTarget.seatIndex, damage = dmg })
			self:BroadcastToast(string.format("⚡ LIVE SURGE! %s -%d HEART!", finalTarget.name, dmg), Color3.fromRGB(239, 68, 68))

			-- Council Modifier: CHAIN SPARK (35% chance to arc -1 Heart splash to an unshielded neighbor!)
			local splashVictim: SeatContestant? = nil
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
					self:BroadcastFX({ kind = "LIVE_ZAP", seatIndex = splash.seatIndex, damage = 1 })
					self:BroadcastToast("⚡ CHAIN SPARK! Stray arc clipped " .. splash.name .. " (-1 Heart)!", Color3.fromRGB(249, 115, 22))
					if splash.hearts <= 0 then
						splashVictim = splash
					end
				end
			end

			-- Resolve simultaneous fatal hits concurrently so neither victim waits on the other (fixes CONC-04)
			local killer: SeatContestant? = if reflected then target else shooter
			local primaryFatal = (finalTarget.hearts <= 0 and not finalTarget.eliminated)
			local splashFatal = (splashVictim ~= nil and splashVictim.hearts <= 0 and not splashVictim.eliminated)
			if primaryFatal and splashFatal and splashVictim then
				task.spawn(function()
					self:ResolveFatalHit(finalTarget, killer)
				end)
				task.spawn(function()
					self:ResolveFatalHit(splashVictim, shooter)
				end)
				task.wait(0.15)
				self:WaitForActiveRevives()
			else
				if primaryFatal then
					self:ResolveFatalHit(finalTarget, killer)
				end
				if splashFatal and splashVictim then
					self:ResolveFatalHit(splashVictim, shooter)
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
			BotBrain.Speak(finalTarget.botRig, if finalTarget.isBoss then "boss" else "celebrate")
		end
	end

	self.arena.laserBeam.Enabled = false
	self.arena.laserBeam.Attachment1 = nil
	self.firingTurret = false
	self:EnsurePodsLoaded()
	self:SyncAllClients()
	task.wait(1.0)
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

	local deadline = os.clock() + math.max(0.2, timeoutSec)
	while self.active and self.pendingAction and not self.pendingAction.resolved and os.clock() < deadline do
		if actor.eliminated or (actor.player and not actor.player.Parent) then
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
	self.roundEmpCount = 0
	self.roundOpUsedByUser = {}
	self.spectatorPredictions = {}
	if self.overtimeTriggered then
		self.modifierId = "DOUBLE_SURGE"
	elseif self.round <= 1 then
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
	local roundPrefix = if self.overtimeTriggered then "👑 BOSS FINALE" else ("⚡ R" .. tostring(self.round))
	self:BroadcastToast(string.format("%s [%s] — %s", roundPrefix, modMeta.name, podText), modMeta.color)
	if self.modifierId ~= "STANDARD" then
		self:BroadcastFX({ kind = "MODIFIER_ALERT", modifierId = self.modifierId })
	end
	self:SyncAllClients()
	task.wait(1.5)

	-- CHARGE PHASE: Each alive contestant takes turns Charging or Locking In
	self.phase = "CHARGE_TURN"
	for idx, c in ipairs(self.contestants) do
		self:WaitForActiveRevives()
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
			task.wait(0.85)
			continue
		end

		-- Turn-level anti-stall deadline prevents infinite gadget-spam griefing (fixes SEC-05)
		local turnDeadline = os.clock() + GameConfig.TURN_TIME_SEC
		while self.active and not c.eliminated and not c.locked and not c.overloaded do
			self:WaitForActiveRevives()
			if #self:GetAlive() <= 1 or not self:HasAliveHuman() then
				return
			end
			local action: { [string]: any }
			if c.isBot then
				local curCharge = sumCells(c.cells)
				task.wait(BotBrain.GetThinkDelay("CHARGE", c.personality, curCharge, c.hearts))
				if not self.active or c.eliminated then
					break
				end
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
				-- Pass empty gadgets once bot hits MAX_GADGETS_PER_TURN (fixes CONC-01 infinite deadlock!)
				local botGadgets = if c.gadgetsUsedThisTurn < GameConfig.MAX_GADGETS_PER_TURN then c.gadgets else {}
				local move, gIdx = BotBrain.DecideChargeMove(
					curCharge,
					c.hearts,
					c.shield,
					c.reflector,
					c.knownPod,
					liveP,
					botGadgets,
					#self:GetAlive(),
					canSteal,
					canClamp,
					c.personality,
					self.modifierId
				)
				if move == "GADGET" and gIdx then
					action = { type = "USE_GADGET", gadgetIndex = gIdx }
				elseif move == "CHARGE" then
					BotBrain.Speak(c.botRig, if c.isBoss then "boss" else "charge")
					action = { type = "CHARGE" }
				else
					BotBrain.Speak(c.botRig, if c.isBoss then "boss" else "lock")
					action = { type = "LOCK" }
				end
			else
				local remSec = turnDeadline - os.clock()
				if remSec <= 0 then
					action = { type = "LOCK" }
				else
					action = self:WaitForTurnInput(c, "CHARGE_TURN", remSec)
				end
			end

			if action.type == "USE_GADGET" and type(action.gadgetIndex) == "number" then
				local used = self:UseGadget(c, action.gadgetIndex, action.targetId)
				if used then
					turnDeadline = math.min(turnDeadline + 3.0, os.clock() + GameConfig.TURN_TIME_SEC)
				elseif c.isBot then
					-- Safety breaker: if a bot's chosen gadget cannot fire, lock cleanly rather than looping
					c.locked = true
					self:SyncAllClients()
				end
			elseif action.type == "CHARGE" then
				turnDeadline = os.clock() + GameConfig.TURN_TIME_SEC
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
						self:BroadcastFX({ kind = "OVERLOAD", seatIndex = c.seatIndex })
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
	self:WaitForActiveRevives()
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
		task.wait(1.3)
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
		-- Extra Combat: Independent 50% Tiebreaker Voltage Spark (no pod-peek info leak, concurrent Revives — CONC-04!)
		self:BroadcastToast(string.format("⚔ TIE AT %d GW! %s claims Turret Control!", best, winner.name), Color3.fromRGB(234, 179, 8))
		if math.random() < 0.5 then
			local tieFatals: { SeatContestant } = {}
			for _, other in ipairs(tied) do
				if other.id ~= winner.id then
					if other.shield then
						other.shield = false
						self:BroadcastFX({ kind = "SHIELD_BLOCK", seatIndex = other.seatIndex })
					else
						other.hearts = math.max(0, other.hearts - 1)
						self:BroadcastFX({ kind = "LIVE_ZAP", seatIndex = other.seatIndex, damage = 1 })
						if other.hearts <= 0 then
							table.insert(tieFatals, other)
						end
					end
				end
			end
			for _, victim in ipairs(tieFatals) do
				if victim.isBot or victim.revivedOnce then
					self:ResolveFatalHit(victim, winner)
				else
					task.spawn(function()
						self:ResolveFatalHit(victim, winner)
					end)
				end
			end
			if #tieFatals > 0 then
				task.wait(0.15)
				self:WaitForActiveRevives()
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

	if #self:GetAlive() <= 1 or not self:HasAliveHuman() then
		return
	end

	self.phase = "TURRET_AIM"
	self.turretControllerId = winner.id
	winner.gadgetsUsedThisTurn = 0
	self:SyncAllClients()
	task.wait(0.75)

	-- Turret Controller Firing Loop (bounded aim deadline prevents gadget-spam stall — SEC-05)
	local aimDeadline = os.clock() + GameConfig.TURRET_AIM_TIME_SEC
	while self.active and not winner.eliminated and #self:GetAlive() > 1 and self:HasAliveHuman() do
		self:WaitForActiveRevives()
		if #self:GetAlive() <= 1 or not self:HasAliveHuman() then
			break
		end
		local action: { [string]: any }
		if winner.isBot then
			task.wait(BotBrain.GetThinkDelay("AIM", winner.personality, sumCells(winner.cells), winner.hearts))
			if not self.active or winner.eliminated then
				break
			end
			local liveN, dudN = self:GetPodCounts()
			local dudP = if (liveN + dudN) > 0 then dudN / (liveN + dudN) else 0.5
			local botGadgets = if winner.gadgetsUsedThisTurn < GameConfig.MAX_GADGETS_PER_TURN then winner.gadgets else {}
			local move, gIdx = BotBrain.DecideTurretMove(
				winner.knownPod,
				dudP,
				not self.drainCoreUsed,
				winner.overcharge2X,
				botGadgets,
				winner.personality,
				self.modifierId
			)
			if move == "GADGET" and gIdx then
				action = { type = "USE_GADGET", gadgetIndex = gIdx }
			elseif move == "DRAIN_CORE" then
				BotBrain.Speak(winner.botRig, if winner.isBoss then "boss" else "taunt")
				action = { type = "DRAIN_CORE" }
			else
				BotBrain.Speak(winner.botRig, if winner.isBoss then "boss" else "taunt")
				local foes: { SeatContestant } = {}
				for _, f in ipairs(self:GetAlive()) do
					if f.id ~= winner.id then
						table.insert(foes, f)
					end
				end
				local chosenId = BotBrain.ChooseTurretTarget(foes, winner.personality)
				action = { type = "FIRE_TARGET", targetId = chosenId }
			end
		else
			local remAim = aimDeadline - os.clock()
			if remAim <= 0 then
				action = { type = "FIRE_TARGET" }
			else
				action = self:WaitForTurnInput(winner, "TURRET_AIM", remAim)
			end
		end

		if action.type == "USE_GADGET" and type(action.gadgetIndex) == "number" then
			local used = self:UseGadget(winner, action.gadgetIndex, action.targetId)
			if used then
				aimDeadline = math.min(aimDeadline + 3.0, os.clock() + GameConfig.TURRET_AIM_TIME_SEC)
			elseif winner.isBot then
				-- Safety breaker for bot gadget failure: proceed straight to rival shot
				action = { type = "FIRE_TARGET" }
			end
		end

		if action.type == "DRAIN_CORE" and not self.drainCoreUsed then
			self.drainCoreUsed = true
			self:BroadcastToast("🔋 " .. winner.name .. " DRAINS THE CORE COIL FOR AN EXTRA SHOT!", Color3.fromRGB(234, 179, 8))
			local pod = self:FireTurret(winner, winner, true)
			if pod == "DUD" and not winner.eliminated then
				self.turretBonusDmg += 1
				aimDeadline = os.clock() + GameConfig.TURRET_AIM_TIME_SEC
				self:BroadcastToast("🔥 DUD DRAIN! " .. winner.name .. " EARNED AN EXTRA SHOT (+1 DMG)!", Color3.fromRGB(34, 197, 94))
			else
				break
			end
		elseif action.type ~= "USE_GADGET" then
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

function TableMatchController:SpawnOvertimeBoss(champ: SeatContestant)
	self.phase = "BOSS_INTRO"
	self.turretControllerId = nil

	-- Pick first seat opposite champ that is NOT occupied by any human contestant (fixes CONC-03)
	local preferredStart = ((champ.seatIndex + 2) % 6) + 1
	local bossSeatIdx = preferredStart
	for offset = 0, 5 do
		local cand = ((preferredStart - 1 + offset) % 6) + 1
		local blockedByHuman = false
		for _, c in ipairs(self.contestants) do
			if c.seatIndex == cand and not c.isBot then
				blockedByHuman = true
				break
			end
		end
		if not blockedByHuman then
			bossSeatIdx = cand
			break
		end
	end

	for i = #self.contestants, 1, -1 do
		if self.contestants[i].seatIndex == bossSeatIdx and self.contestants[i].isBot then
			if self.contestants[i].botRig then
				(self.contestants[i].botRig :: Model):Destroy()
			end
			table.remove(self.contestants, i)
		end
	end

	local bossRig = BotBrain.SpawnBotRig("WARDEN OVERSEER", self.arena.seats[bossSeatIdx].seat, 4, true)
	local boss: SeatContestant = {
		id = "boss_warden",
		name = "WARDEN OVERSEER",
		seatIndex = bossSeatIdx,
		isBot = true,
		isBoss = true,
		personality = "BOSS",
		player = nil,
		botRig = bossRig,
		hearts = GameConfig.OVERTIME_BOSS_HEARTS,
		maxHearts = GameConfig.OVERTIME_BOSS_HEARTS,
		cells = {},
		gadgets = { "SCANNER", "ENERGY_SHIELD" },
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
		revivedOnce = true,
		bountyActive = false,
		chairSkinId = "SOLAR_VIP",
		equippedBeamId = "GOLD_OVERDRIVE",
		equippedBeamColor = Color3.fromRGB(250, 204, 21),
	}
	table.insert(self.contestants, boss)
	BotBrain.Speak(bossRig, "boss")
	self:BroadcastToast(
		string.format("👑 OVERTIME BOSS! WARDEN OVERSEER ENTERS (+%d BONUS VOLTS)!", GameConfig.OVERTIME_BOSS_REWARD_VOLTS),
		Color3.fromRGB(250, 204, 21)
	)
	self:BroadcastFX({ kind = "OVERTIME_BOSS", seatIndex = bossSeatIdx })
	self:SyncAllClients()
	task.wait(2.2)
end

function TableMatchController:StartMatch(humans: { Player }, totalSeats: number)
	if self.active then
		return
	end
	self.active = true
	self.round = 1
	self.overtimeTriggered = false
	self.firingTurret = false
	self.contestants = {}
	self.pendingSurvivals = {}
	self.activeSurvivalPrompts = 0
	self.roundEmpCount = 0
	self.roundOpUsedByUser = {}
	self.matchPerfect21ByUser = {}
	self.tauntCooldownByUser = {}
	for _, conn in ipairs(self.charAddedConns) do
		conn:Disconnect()
	end
	self.charAddedConns = {}

	if self.playerRemovingConn then
		self.playerRemovingConn:Disconnect()
	end
	self.playerRemovingConn = Players.PlayerRemoving:Connect(function(leavingPlayer)
		self:HandlePlayerRemoving(leavingPlayer)
	end)

	local seatCount = math.clamp(totalSeats, GameConfig.MIN_PLAYERS_PER_TABLE, GameConfig.MAX_PLAYERS_PER_TABLE)
	local initialHumanCount = #humans
	for i = 1, #humans do
		local p = humans[i]
		local isVip = MonetizationService.HasGamepass(p, "VIP_HIGH_VOLTAGE")
		local hasStarterShield = MonetizationService.HasGamepass(p, "EXTRA_GADGET_SLOT")
		local profile = PlayerDataService.GetProfile(p)
		local maxH = GameConfig.STARTING_HEARTS + (if isVip then GameConfig.VIP_BONUS_HEARTS else 0)
		local entry: SeatContestant = {
			id = "p_" .. tostring(p.UserId),
			name = p.DisplayName,
			seatIndex = i,
			isBot = false,
			isBoss = false,
			personality = nil,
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
			chairSkinId = profile.EquippedChair,
			equippedBeamId = profile.EquippedBeam,
			equippedBeamColor = getBeamColor(profile.EquippedBeam),
		}
		table.insert(self.contestants, entry)
		local assignedSeatRig = self.arena.seats[i]
		self:SeatPlayer(p, assignedSeatRig)

		-- Re-seat human automatically if they reset their character mid-match (fixes CONC-05)
		local charConn = p.CharacterAdded:Connect(function()
			task.wait(0.25)
			if self.active and p.Parent then
				self:SeatPlayer(p, assignedSeatRig)
			end
		end)
		table.insert(self.charAddedConns, charConn)
	end

	-- Auto-backfill remaining seats with personality-driven R15 AI Bots so matches ALWAYS launch fast!
	local botCounter = 1
	for seatIdx = #humans + 1, seatCount do
		local bName = BotBrain.PickName(botCounter)
		local rig = BotBrain.SpawnBotRig(bName, self.arena.seats[seatIdx].seat, botCounter, false)
		table.insert(self.contestants, {
			id = "bot_" .. tostring(seatIdx),
			name = bName .. " [BOT]",
			seatIndex = seatIdx,
			isBot = true,
			isBoss = false,
			personality = BotBrain.PickPersonality(botCounter),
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
			equippedBeamId = "PLASMA_RED",
			equippedBeamColor = Color3.fromRGB(239, 68, 68),
		})
		botCounter += 1
	end

	task.spawn(function()
		while self.active and #self:GetAlive() > 1 and self:HasAliveHuman() do
			self:RunRound()
			self:WaitForActiveRevives()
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

			local aliveNow = self:GetAlive()
			local sole = aliveNow[1]
			local canTriggerBoss = GameConfig.ENABLE_OVERTIME_BOSS and not self.overtimeTriggered and initialHumanCount == 1 and #aliveNow == 1 and sole ~= nil and not sole.isBot and sole.hearts >= 2 and sole.player ~= nil and sole.player.Parent ~= nil
			if canTriggerBoss then
				self.overtimeTriggered = true
				self:SpawnOvertimeBoss(sole)
			elseif #aliveNow > 1 and self:HasAliveHuman() then
				self.phase = "INTERMISSION"
				self:SyncAllClients()
				task.wait(GameConfig.ROUND_INTERMISSION_SEC)
			end
		end

		self.phase = "MATCH_END"
		self:WaitForActiveRevives()
		local alive = self:GetAlive()
		if #alive == 1 and alive[1].player and alive[1].player.Parent then
			local champ = alive[1]
			local isVip = MonetizationService.HasGamepass(champ.player :: Player, "VIP_HIGH_VOLTAGE")
			PlayerDataService.RecordWin(champ.player :: Player, isVip)
			if self.overtimeTriggered then
				PlayerDataService.AddVolts(champ.player :: Player, GameConfig.OVERTIME_BOSS_REWARD_VOLTS, isVip)
				self:BroadcastToast(
					string.format("👑 %s DEFEATED WARDEN OVERSEER! (+%d VOLTS)", champ.name, GameConfig.VOLTS_PER_WIN + GameConfig.OVERTIME_BOSS_REWARD_VOLTS),
					Color3.fromRGB(250, 204, 21)
				)
			else
				self:BroadcastToast("🏆 " .. champ.name .. " WON THE VOLTAGE CIRCLE! (+120 VOLTS)", Color3.fromRGB(234, 179, 8))
			end
			self:BroadcastFX({ kind = "VICTORY", seatIndex = champ.seatIndex })
		else
			self:BroadcastToast("⚡ MATCH COMPLETE — RETURNING TO LOBBY!", Color3.fromRGB(56, 189, 248))
		end

		for _, c in ipairs(self.contestants) do
			if c.player and c.player.Parent and (#alive ~= 1 or alive[1].id ~= c.id) then
				PlayerDataService.ResetStreak(c.player)
			end
		end

		if self:HasConnectedHuman() then
			task.wait(3.2)
		end
		local arenaId = self.arena.arenaId
		self:ResetTable()
		if self.onMatchFinished then
			self.onMatchFinished(arenaId)
		end
	end)
end

return TableMatchController
