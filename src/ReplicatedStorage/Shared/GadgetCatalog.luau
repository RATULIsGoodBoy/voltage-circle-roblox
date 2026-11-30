--!strict
-- GadgetCatalog.luau
-- 8 Roblox-safe futuristic survival gadgets earned each round or unlocked with free Volts

export type GadgetId =
	"SCANNER"
	| "POLARITY_FLIP"
	| "OVERCHARGE_2X"
	| "EJECT_POD"
	| "SHOCK_CLAMPS"
	| "ENERGY_SHIELD"
	| "UNO_REFLECTOR"
	| "STEAL_CLAW"

export type GadgetMeta = {
	id: GadgetId,
	name: string,
	shortCode: string,
	icon: string,
	description: string,
	color: Color3,
	requiresTarget: boolean,
	chargePhaseOnly: boolean,
}

local GadgetCatalog = {}

GadgetCatalog.ORDER = {
	"SCANNER",
	"POLARITY_FLIP",
	"OVERCHARGE_2X",
	"EJECT_POD",
	"SHOCK_CLAMPS",
	"ENERGY_SHIELD",
	"UNO_REFLECTOR",
	"STEAL_CLAW",
} :: { GadgetId }

GadgetCatalog.ITEMS = {
	SCANNER = {
		id = "SCANNER",
		name = "X-Ray Scanner",
		shortCode = "SCAN",
		icon = "🔍",
		description = "Peek inside the Tesla Turret to see if the next Plasma Pod is LIVE or DUD.",
		color = Color3.fromRGB(56, 189, 248),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	POLARITY_FLIP = {
		id = "POLARITY_FLIP",
		name = "Polarity Inverter",
		shortCode = "FLIP",
		icon = "🔄",
		description = "Invert the current Plasma Pod polarity (LIVE <-> DUD).",
		color = Color3.fromRGB(168, 85, 247),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	OVERCHARGE_2X = {
		id = "OVERCHARGE_2X",
		name = "2X Voltage Coil",
		shortCode = "2X ZAP",
		icon = "⚡",
		description = "Supercharge the turret beam: your next LIVE surge zaps 2 Hearts!",
		color = Color3.fromRGB(249, 115, 22),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	EJECT_POD = {
		id = "EJECT_POD",
		name = "Pod Ejector",
		shortCode = "EJECT",
		icon = "💨",
		description = "Vent the current Plasma Pod out of the turret harmlessly.",
		color = Color3.fromRGB(234, 179, 8),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	SHOCK_CLAMPS = {
		id = "SHOCK_CLAMPS",
		name = "Shock Clamps",
		shortCode = "CLAMP",
		icon = "⛓",
		description = "Clamp a rival's chair: skips their charge turn and locks them out of Turret Control.",
		color = Color3.fromRGB(148, 163, 184),
		requiresTarget = true,
		chargePhaseOnly = true,
	},
	ENERGY_SHIELD = {
		id = "ENERGY_SHIELD",
		name = "Energy Shield",
		shortCode = "SHIELD",
		icon = "🛡",
		description = "Deploys a personal dome that blocks 100% of the next LIVE surge (even 2X!).",
		color = Color3.fromRGB(34, 197, 94),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	UNO_REFLECTOR = {
		id = "UNO_REFLECTOR",
		name = "Uno Reflector",
		shortCode = "REFLECT",
		icon = "🧲",
		description = "Next time a rival aims the Tesla Turret at you, the beam bounces 180 deg back at THEM!",
		color = Color3.fromRGB(244, 63, 94),
		requiresTarget = false,
		chargePhaseOnly = false,
	},
	STEAL_CLAW = {
		id = "STEAL_CLAW",
		name = "Magnet Claw",
		shortCode = "STEAL",
		icon = "🦾",
		description = "Snatch a random gadget straight off a rival's control tray!",
		color = Color3.fromRGB(16, 185, 129),
		requiresTarget = true,
		chargePhaseOnly = false,
	},
} :: { [GadgetId]: GadgetMeta }

function GadgetCatalog.PickRandom(): GadgetId
	local idx = math.random(1, #GadgetCatalog.ORDER)
	return GadgetCatalog.ORDER[idx]
end

return GadgetCatalog
