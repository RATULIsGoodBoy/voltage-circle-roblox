--!strict
-- BotBrain.luau
-- Spawns stylized R15 AI Bot competitors (plus the WARDEN OVERSEER Overtime Boss) for instant zero-wait
-- matchmaking backfill, with 3 distinct tactical personalities and humanized variable turn pacing.

local Chat = game:GetService("Chat")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GadgetCatalog = require(Shared:WaitForChild("GadgetCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))

export type BotPersonality = "CALCULATOR" | "DAREDEVIL" | "TRICKSTER" | "BOSS"

local BOT_NAMES = {
	"VoltViper",
	"CyberSora",
	"NeonMarek",
	"TeslaVega",
	"ArcKain",
	"PulseNyx",
	"SparkZero",
	"OmegaBot",
}

local PERSONALITY_CYCLE: { BotPersonality } = { "CALCULATOR", "DAREDEVIL", "TRICKSTER" }

local BOT_ACCENTS = {
	Color3.fromRGB(239, 68, 68),
	Color3.fromRGB(56, 189, 248),
	Color3.fromRGB(34, 197, 94),
	Color3.fromRGB(234, 179, 8),
	Color3.fromRGB(168, 85, 247),
	Color3.fromRGB(244, 63, 94),
}

local BARKS = {
	charge = { "Charging up!", "Pushing higher.", "One more cell!", "Watch 21 GW." },
	lock = { "Locked in.", "Beat that charge.", "Holding steady.", "Your move." },
	taunt = { "Eat voltage!", "Lights out!", "My turret now!", "Zap time!" },
	cower = { "NOT ME!", "Aim away!", "Shield up?!", "Hold on!!" },
	celebrate = { "DUD! Still here!", "Clean dodge!", "Not today!", "Too smooth!" },
	boss = { "SYSTEM OVERRIDE.", "CONTAINMENT ENGAGED.", "21 GW IS MINE.", "INSUFFICIENT VOLTAGE." },
}

local BotBrain = {}

function BotBrain.PickName(index: number): string
	return BOT_NAMES[((index - 1) % #BOT_NAMES) + 1]
end

function BotBrain.PickPersonality(index: number): BotPersonality
	return PERSONALITY_CYCLE[((index - 1) % #PERSONALITY_CYCLE) + 1]
end

-- Humanized variable think delay (0.75s-1.60s) so bots feel tense and natural, never robotic
function BotBrain.GetThinkDelay(
	actionKind: "CHARGE" | "GADGET" | "AIM",
	personality: BotPersonality?,
	charge: number?,
	hearts: number?
): number
	local p = personality or "CALCULATOR"
	local base = 0.85
	if actionKind == "AIM" then
		base = 0.95
	elseif actionKind == "GADGET" then
		base = 0.72
	end
	if p == "DAREDEVIL" then
		base -= 0.1
	elseif p == "CALCULATOR" then
		base += 0.14
	elseif p == "BOSS" then
		base -= 0.05
	end
	if charge and charge >= 16 and charge < GameConfig.MAX_CHARGE then
		base += 0.24 -- Noticeable hesitation in the high-tension Red zone!
	end
	if hearts and hearts <= 1 then
		base += 0.16
	end
	local jitter = (math.random() * 0.42) - 0.12
	return math.clamp(base + jitter, 0.72, 1.65)
end

-- Spawns a clean blocky stylized Roblox R15-proportioned Bot sitting directly on the Arena Seat
function BotBrain.SpawnBotRig(name: string, seat: Seat, colorIndex: number, isBoss: boolean?): Model
	local bossMode = isBoss == true
	local accent = if bossMode then Color3.fromRGB(250, 204, 21) else BOT_ACCENTS[((colorIndex - 1) % #BOT_ACCENTS) + 1]
	local bodyColor = if bossMode then Color3.fromRGB(48, 16, 20) else Color3.fromRGB(24, 28, 40)
	local rig = Instance.new("Model")
	rig.Name = if bossMode then "Boss_" .. name else "Bot_" .. name

	local scale = if bossMode then 1.15 else 1.0

	local torso = Instance.new("Part")
	torso.Name = "UpperTorso"
	torso.Size = Vector3.new(2.0, 2.2, 1.1) * scale
	torso.Color = bodyColor
	torso.Material = Enum.Material.SmoothPlastic
	torso.Anchored = true
	torso.CanCollide = false
	torso.CastShadow = false
	torso.CFrame = seat.CFrame * CFrame.new(0, 1.9 * scale, 0)
	torso.Parent = rig

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.35, 1.35, 1.35) * scale
	head.Color = if bossMode then Color3.fromRGB(64, 22, 26) else Color3.fromRGB(38, 44, 58)
	head.Material = Enum.Material.Metal
	head.Anchored = true
	head.CanCollide = false
	head.CastShadow = false
	head.CFrame = torso.CFrame * CFrame.new(0, 1.75 * scale, 0)
	head.Parent = rig

	-- Glowing Neon Visor Strip
	local visor = Instance.new("Part")
	visor.Name = "NeonVisor"
	visor.Size = Vector3.new(1.15, 0.3, 0.2) * scale
	visor.Color = accent
	visor.Material = Enum.Material.Neon
	visor.Anchored = true
	visor.CanCollide = false
	visor.CastShadow = false
	visor.CFrame = head.CFrame * CFrame.new(0, 0.1, -0.65 * scale)
	visor.Parent = rig

	if bossMode then
		-- Iconic Golden Warden Crest Plate
		local crest = Instance.new("Part")
		crest.Name = "BossCrest"
		crest.Size = Vector3.new(1.6, 0.42, 0.35)
		crest.Color = Color3.fromRGB(250, 204, 21)
		crest.Material = Enum.Material.Neon
		crest.Anchored = true
		crest.CanCollide = false
		crest.CastShadow = false
		crest.CFrame = head.CFrame * CFrame.new(0, 0.92, 0)
		crest.Parent = rig
	end

	-- Shoulders / Arms
	for _, side in ipairs({ -1, 1 }) do
		local arm = Instance.new("Part")
		arm.Name = if side == -1 then "LeftArm" else "RightArm"
		arm.Size = Vector3.new(0.85, 2.0, 0.85) * scale
		arm.Color = if bossMode then Color3.fromRGB(40, 18, 22) else Color3.fromRGB(30, 35, 48)
		arm.Material = Enum.Material.SmoothPlastic
		arm.Anchored = true
		arm.CanCollide = false
		arm.CastShadow = false
		arm.CFrame = torso.CFrame * CFrame.new(side * 1.45 * scale, -0.1, -0.35) * CFrame.Angles(math.rad(35), 0, 0)
		arm.Parent = rig
	end

	rig.PrimaryPart = torso
	rig.Parent = seat.Parent
	return rig
end

function BotBrain.Speak(rig: Model?, mood: string): string
	local pool = (BARKS :: any)[mood] or BARKS.charge
	local line = pool[math.random(1, #pool)]
	if rig then
		local head = rig:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			pcall(function()
				Chat:Chat(head, line, if mood == "boss" then Enum.ChatColor.Red else Enum.ChatColor.Blue)
			end)
		end
	end
	return line
end

-- Decide whether the Bot should use a gadget, Charge (+1..10 GW), or Lock In
function BotBrain.DecideChargeMove(
	botCharge: number,
	botHearts: number,
	hasShield: boolean,
	hasReflector: boolean,
	knownPod: string?,
	liveProb: number,
	gadgets: { GadgetCatalog.GadgetId },
	activeCount: number,
	canStealTarget: boolean,
	canClampTarget: boolean,
	personality: BotPersonality?,
	modifierId: string?
): (string, number?)
	local p = personality or "CALCULATOR"
	local mod = modifierId or "STANDARD"
	local urgentDefense = (mod == "DOUBLE_SURGE" or botHearts <= 2 or liveProb >= 0.45)

	-- 1. Personality & Modifier-aware gadget evaluation
	for idx, gId in ipairs(gadgets) do
		if gId == "SCANNER" and knownPod == nil and (mod == "BLACKOUT_CORE" or p == "CALCULATOR" or p == "BOSS") then
			return "GADGET", idx
		elseif gId == "UNO_REFLECTOR" and not hasReflector then
			return "GADGET", idx
		elseif gId == "ENERGY_SHIELD" and not hasShield and urgentDefense then
			return "GADGET", idx
		elseif gId == "STEAL_CLAW" and canStealTarget and (#gadgets <= 3 or p == "TRICKSTER") then
			return "GADGET", idx
		elseif gId == "SHOCK_CLAMPS" and canClampTarget and (p == "TRICKSTER" or p == "BOSS" or activeCount >= 2) then
			return "GADGET", idx
		elseif gId == "SCANNER" and knownPod == nil then
			return "GADGET", idx
		elseif gId == "EJECT_POD" and knownPod == "LIVE" and botCharge >= 15 then
			return "GADGET", idx
		end
	end

	-- 2. Reactor Charge math (avoids Coward Threshold <16 when 3+ players remain!)
	local overloadRisk = math.clamp((botCharge - 11) / 10, 0, 1)
	local adjustedThreshold = 0.44
	if p == "CALCULATOR" then
		adjustedThreshold = 0.41
	elseif p == "DAREDEVIL" then
		adjustedThreshold = 0.54
	elseif p == "TRICKSTER" then
		adjustedThreshold = 0.46
	elseif p == "BOSS" then
		adjustedThreshold = 0.49
	end

	if mod == "SUPER_STORM" and botCharge <= 15 then
		adjustedThreshold += 0.14 -- 3X Super Cell chance rewards aggressive draws!
	elseif mod == "DOUBLE_SURGE" and not hasShield then
		adjustedThreshold -= 0.08 -- Extra respect for 2-Heart overload risk
	end

	if activeCount >= 3 and botCharge < GameConfig.COWARD_CHARGE_THRESHOLD then
		adjustedThreshold += 0.12
	end
	if hasShield or knownPod == "DUD" then
		adjustedThreshold += 0.2
	elseif knownPod == "LIVE" then
		adjustedThreshold -= 0.14
	end

	local maxChargeCap = if p == "DAREDEVIL" then 19 else 18
	if botCharge <= 11 or (botCharge <= maxChargeCap and overloadRisk < adjustedThreshold) then
		return "CHARGE", nil
	end
	return "LOCK", nil
end

-- Decide Turret Control action: Gadget, Drain Core (extra shot gamble), or Fire at Rival
function BotBrain.DecideTurretMove(
	knownPod: string?,
	dudProb: number,
	canDrainCore: boolean,
	has2X: boolean,
	gadgets: { GadgetCatalog.GadgetId },
	personality: BotPersonality?,
	modifierId: string?
): (string, number?)
	local p = personality or "CALCULATOR"
	local mod = modifierId or "STANDARD"

	for idx, gId in ipairs(gadgets) do
		if gId == "SCANNER" and knownPod == nil then
			return "GADGET", idx
		elseif gId == "POLARITY_FLIP" and knownPod == "DUD" and not canDrainCore then
			return "GADGET", idx
		elseif gId == "OVERCHARGE_2X" and not has2X and (knownPod == "LIVE" or (knownPod == nil and dudProb <= 0.38)) then
			return "GADGET", idx
		elseif gId == "EJECT_POD" and knownPod == "DUD" and not canDrainCore then
			return "GADGET", idx
		end
	end

	local drainThreshold = if p == "DAREDEVIL" then 0.56 elseif p == "TRICKSTER" then 0.62 else 0.68
	if mod == "DOUBLE_SURGE" and knownPod == nil then
		drainThreshold += 0.12 -- Higher feedback penalty under Double Surge
	end

	if canDrainCore and (knownPod == "DUD" or (knownPod == nil and dudProb >= drainThreshold)) then
		return "DRAIN_CORE", nil
	end

	return "FIRE_RIVAL", nil
end

-- Smart Rival Target Selection (avoids Uno Reflectors, prioritizes Bounty targets & finishable rivals)
function BotBrain.ChooseTurretTarget(foes: { any }, personality: BotPersonality?): string?
	if #foes == 0 then
		return nil
	end
	local p = personality or "CALCULATOR"
	local bestFoe = foes[1]
	local bestScore = -1000
	for _, f in ipairs(foes) do
		local score = (5 - (f.hearts or 3)) * 2.2
		if f.reflector then
			score -= 12 -- Never knowingly fire into an active Uno Reflector!
		end
		if f.shield then
			score -= 3.5
		end
		if f.bountyActive then
			score += if p == "DAREDEVIL" or p == "TRICKSTER" then 4.5 else 3.0
		end
		if not f.isBot and p == "BOSS" then
			score += 5.0 -- Boss focuses down the challenger
		end
		score += math.random() * 0.6
		if score > bestScore then
			bestScore = score
			bestFoe = f
		end
	end
	return bestFoe.id
end

return BotBrain
