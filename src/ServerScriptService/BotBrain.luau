--!strict
-- BotBrain.luau
-- Spawns stylized R15 AI Bot competitors for instant zero-wait matchmaking backfill and runs smart Reactor AI.

local Chat = game:GetService("Chat")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GadgetCatalog = require(Shared:WaitForChild("GadgetCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))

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

local BOT_ACCENTS = {
	Color3.fromRGB(239, 68, 68),
	Color3.fromRGB(56, 189, 248),
	Color3.fromRGB(34, 197, 94),
	Color3.fromRGB(234, 179, 8),
	Color3.fromRGB(168, 85, 247),
	Color3.fromRGB(244, 63, 94),
}

local BARKS = {
	charge = { "Charging!", "Going higher.", "Push it!", "Not scared." },
	lock = { "Locked in.", "Good enough.", "Beat that.", "Holding." },
	taunt = { "Eat voltage!", "Lights out!", "My turret!", "Zap time!" },
	cower = { "NOT ME!", "Aim away!", "Shield up?!", "Wait!!" },
	celebrate = { "DUD! YES!", "Still alive!", "Too lucky!", "Easy!" },
}

local BotBrain = {}

function BotBrain.PickName(index: number): string
	return BOT_NAMES[((index - 1) % #BOT_NAMES) + 1]
end

-- Spawns a clean blocky stylized Roblox R15-proportioned Bot sitting directly on the Arena Seat
function BotBrain.SpawnBotRig(name: string, seat: Seat, colorIndex: number): Model
	local accent = BOT_ACCENTS[((colorIndex - 1) % #BOT_ACCENTS) + 1]
	local rig = Instance.new("Model")
	rig.Name = "Bot_" .. name

	local torso = Instance.new("Part")
	torso.Name = "UpperTorso"
	torso.Size = Vector3.new(2.0, 2.2, 1.1)
	torso.Color = Color3.fromRGB(24, 28, 40)
	torso.Material = Enum.Material.SmoothPlastic
	torso.Anchored = true
	torso.CanCollide = false
	torso.CFrame = seat.CFrame * CFrame.new(0, 1.9, 0)
	torso.Parent = rig

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.35, 1.35, 1.35)
	head.Color = Color3.fromRGB(38, 44, 58)
	head.Material = Enum.Material.Metal
	head.Anchored = true
	head.CanCollide = false
	head.CFrame = torso.CFrame * CFrame.new(0, 1.75, 0)
	head.Parent = rig

	-- Glowing Neon Visor Strip
	local visor = Instance.new("Part")
	visor.Name = "NeonVisor"
	visor.Size = Vector3.new(1.15, 0.3, 0.2)
	visor.Color = accent
	visor.Material = Enum.Material.Neon
	visor.Anchored = true
	visor.CanCollide = false
	visor.CFrame = head.CFrame * CFrame.new(0, 0.1, -0.65)
	visor.Parent = rig

	-- Shoulders
	for _, side in ipairs({ -1, 1 }) do
		local arm = Instance.new("Part")
		arm.Name = if side == -1 then "LeftArm" else "RightArm"
		arm.Size = Vector3.new(0.85, 2.0, 0.85)
		arm.Color = Color3.fromRGB(30, 35, 48)
		arm.Material = Enum.Material.SmoothPlastic
		arm.Anchored = true
		arm.CanCollide = false
		arm.CFrame = torso.CFrame * CFrame.new(side * 1.45, -0.1, -0.35) * CFrame.Angles(math.rad(35), 0, 0)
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
				Chat:Chat(head, line, Enum.ChatColor.Blue)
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
	canClampTarget: boolean
): (string, number?)
	-- 1. Smart defensive / disruptive gadget check
	for idx, gId in ipairs(gadgets) do
		if gId == "UNO_REFLECTOR" and not hasReflector then
			return "GADGET", idx
		elseif gId == "ENERGY_SHIELD" and not hasShield and (botHearts <= 2 or liveProb >= 0.45) then
			return "GADGET", idx
		elseif gId == "SCANNER" and knownPod == nil then
			return "GADGET", idx
		elseif gId == "STEAL_CLAW" and canStealTarget and #gadgets <= 3 then
			return "GADGET", idx
		elseif gId == "SHOCK_CLAMPS" and canClampTarget then
			return "GADGET", idx
		elseif gId == "EJECT_POD" and knownPod == "LIVE" and botCharge >= 15 then
			return "GADGET", idx
		end
	end

	-- 2. Reactor Charge math (avoids Coward Threshold <16 when 3+ players remain!)
	local overloadRisk = math.clamp((botCharge - 11) / 10, 0, 1)
	local adjustedThreshold = 0.44
	if activeCount >= 3 and botCharge < GameConfig.COWARD_CHARGE_THRESHOLD then
		adjustedThreshold = 0.56
	end
	if hasShield or knownPod == "DUD" then
		adjustedThreshold += 0.2
	elseif knownPod == "LIVE" then
		adjustedThreshold -= 0.14
	end

	if botCharge <= 11 or (botCharge < 19 and overloadRisk < adjustedThreshold) then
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
	gadgets: { GadgetCatalog.GadgetId }
): (string, number?)
	for idx, gId in ipairs(gadgets) do
		if gId == "SCANNER" and knownPod == nil then
			return "GADGET", idx
		elseif gId == "POLARITY_FLIP" and knownPod == "DUD" and not canDrainCore then
			return "GADGET", idx
		elseif gId == "OVERCHARGE_2X" and not has2X and (knownPod == "LIVE" or (knownPod == nil and dudProb <= 0.35)) then
			return "GADGET", idx
		elseif gId == "EJECT_POD" and knownPod == "DUD" and not canDrainCore then
			return "GADGET", idx
		end
	end

	if canDrainCore and (knownPod == "DUD" or (knownPod == nil and dudProb >= 0.65)) then
		return "DRAIN_CORE", nil
	end

	return "FIRE_RIVAL", nil
end

return BotBrain
