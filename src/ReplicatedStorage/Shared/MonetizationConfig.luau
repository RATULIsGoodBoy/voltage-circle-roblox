--!strict
-- MonetizationConfig.luau
-- Deterministic Robux Developer Products & Gamepasses (100% Compliant — ZERO paid random mystery crates!)
-- Replace placeholder 0 IDs with your published Roblox Creator Dashboard Developer Product & Gamepass IDs.

export type DevProductMeta = {
	key: string,
	productId: number, -- Replace 0 with your real Developer Product ID after publishing!
	robuxPrice: number,
	title: string,
	shortLabel: string,
	description: string,
	icon: string,
	category: "SURVIVAL" | "OP_POWER",
	accentColor: Color3,
}

export type GamepassMeta = {
	key: string,
	gamepassId: number, -- Replace 0 with your real Gamepass ID after publishing!
	robuxPrice: number,
	title: string,
	description: string,
	icon: string,
}

local MonetizationConfig = {}

-- Developer Products: Impulse Survival Prompts (when stuck / about to lose) + OP Powers
MonetizationConfig.PRODUCTS = {
	EMERGENCY_REVIVE = {
		key = "EMERGENCY_REVIVE",
		productId = 0,
		robuxPrice = 39,
		title = "EMERGENCY DEFIB REVIVE",
		shortLabel = "⚡ REVIVE + SHIELD",
		description = "Jump back into the chair with 2 Hearts + an active Energy Shield for instant payback!",
		icon = "⚡",
		category = "SURVIVAL",
		accentColor = Color3.fromRGB(34, 197, 94),
	},
	PANIC_TITAN_SHIELD = {
		key = "PANIC_TITAN_SHIELD",
		productId = 0,
		robuxPrice = 25,
		title = "INSTANT TITAN SHIELD",
		shortLabel = "🛡 BLOCK THIS ZAP",
		description = "Deploy an indestructible plasma barrier right now — blocks 100% of this surge!",
		icon = "🛡",
		category = "SURVIVAL",
		accentColor = Color3.fromRGB(56, 189, 248),
	},
	PANIC_UNO_REFLECT = {
		key = "PANIC_UNO_REFLECT",
		productId = 0,
		robuxPrice = 49,
		title = "INSTANT UNO REFLECT",
		shortLabel = "🧲 BOUNCE BACK!",
		description = "Hijack the turret mirror right now and bounce this lethal blast 180 deg back at the attacker!",
		icon = "🧲",
		category = "SURVIVAL",
		accentColor = Color3.fromRGB(244, 63, 94),
	},
	OP_PERFECT_21 = {
		key = "OP_PERFECT_21",
		productId = 0,
		robuxPrice = 35,
		title = "PERFECT 21 OVERDRIVE",
		shortLabel = "👑 LOCK 21 + 2X",
		description = "Instantly set your Reactor Gauge to an exact 21 GW AND arm a 2X Voltage Coil!",
		icon = "👑",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(234, 179, 8),
	},
	OP_XRAY_VISION = {
		key = "OP_XRAY_VISION",
		productId = 0,
		robuxPrice = 29,
		title = "FULL X-RAY VISION",
		shortLabel = "👁️ X-RAY ALL",
		description = "Reveals the next 3 Plasma Pods (LIVE/DUD) AND reveals every rival's hidden Base Cell this round!",
		icon = "👁️",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(56, 189, 248),
	},
	OP_EMP_NUKE = {
		key = "OP_EMP_NUKE",
		productId = 0,
		robuxPrice = 99,
		title = "ORBITAL EMP TABLE NUKE",
		shortLabel = "💥 EMP NUKE ALL",
		description = "Unleash a massive lightning storm that zaps -1 Heart off EVERY rival at the table!",
		icon = "💥",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(239, 68, 68),
	},
	REVENGE_BOUNTY = {
		key = "REVENGE_BOUNTY",
		productId = 0,
		robuxPrice = 19,
		title = "REVENGE BOUNTY TARGET",
		shortLabel = "🎯 BOUNTY +75V",
		description = "Paint a crimson Bounty marker on the top rival — whoever eliminates them earns +75 Bonus Volts!",
		icon = "🎯",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(239, 68, 68),
	},
	SERVER_2X_VOLTS = {
		key = "SERVER_2X_VOLTS",
		productId = 0,
		robuxPrice = 45,
		title = "SERVER 2X VOLTS PARTY",
		shortLabel = "🎉 2X SERVER",
		description = "Activates a 15-minute 2X VOLTS boost for EVERY player in the server with a shoutout banner!",
		icon = "🎉",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(168, 85, 247),
	},
	STARTER_PACK = {
		key = "STARTER_PACK",
		productId = 0,
		robuxPrice = 79,
		title = "HIGH-VOLTAGE STARTER PACK",
		shortLabel = "🎁 STARTER PACK",
		description = "Instant +2 Free Revive Tickets, +1,000 Volts, and the Molten Core Chair Skin!",
		icon = "🎁",
		category = "OP_POWER",
		accentColor = Color3.fromRGB(34, 197, 94),
	},
} :: { [string]: DevProductMeta }

-- Permanent Gamepasses for steady recurring Robux revenue
MonetizationConfig.GAMEPASSES = {
	VIP_HIGH_VOLTAGE = {
		key = "VIP_HIGH_VOLTAGE",
		gamepassId = 0,
		robuxPrice = 299,
		title = "VIP High-Voltage Pass",
		description = "+1 Max Heart (4 Hearts), Golden Throne aura, [VIP] chat badge, and 1.5x Volts!",
		icon = "👑",
	},
	EXTRA_GADGET_SLOT = {
		key = "EXTRA_GADGET_SLOT",
		gamepassId = 0,
		robuxPrice = 199,
		title = "Tactical Loadout Pass",
		description = "Hold 5 gadgets at once + start every match with a free Energy Shield!",
		icon = "🎒",
	},
	POD_ODDS_TRACKER = {
		key = "POD_ODDS_TRACKER",
		gamepassId = 0,
		robuxPrice = 149,
		title = "Live Pod Probability HUD",
		description = "Always see the exact % LIVE vs % DUD chance right on your screen!",
		icon = "📊",
	},
} :: { [string]: GamepassMeta }

function MonetizationConfig.FindProductById(productId: number): DevProductMeta?
	if productId == 0 then
		return nil
	end
	for _, meta in pairs(MonetizationConfig.PRODUCTS) do
		if meta.productId == productId then
			return meta
		end
	end
	return nil
end

return MonetizationConfig
