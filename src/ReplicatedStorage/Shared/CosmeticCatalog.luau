--!strict
-- CosmeticCatalog.luau
-- Chair Skins, Tesla Beam FX, and Win-Milestone Rank Titles (Volts & VIP progression sinks)

export type ChairSkinMeta = {
	id: string,
	name: string,
	voltsCost: number,
	vipFree: boolean,
	ringColor: Color3,
	frameColor: Color3,
}

export type BeamSkinMeta = {
	id: string,
	name: string,
	voltsCost: number,
	beamColor: Color3,
}

export type RankTier = {
	minWins: number,
	title: string,
	color: Color3,
}

local CosmeticCatalog = {}

CosmeticCatalog.CHAIRS = {
	CYBER_BLUE = {
		id = "CYBER_BLUE",
		name = "Cyber Blue",
		voltsCost = 0,
		vipFree = false,
		ringColor = Color3.fromRGB(56, 189, 248),
		frameColor = Color3.fromRGB(24, 30, 44),
	},
	MOLTEN_CORE = {
		id = "MOLTEN_CORE",
		name = "Molten Core",
		voltsCost = 450,
		vipFree = false,
		ringColor = Color3.fromRGB(249, 115, 22),
		frameColor = Color3.fromRGB(48, 22, 16),
	},
	EMERALD_MATRIX = {
		id = "EMERALD_MATRIX",
		name = "Emerald Matrix",
		voltsCost = 650,
		vipFree = false,
		ringColor = Color3.fromRGB(34, 197, 94),
		frameColor = Color3.fromRGB(16, 40, 28),
	},
	VOID_MONARCH = {
		id = "VOID_MONARCH",
		name = "Void Monarch",
		voltsCost = 1200,
		vipFree = false,
		ringColor = Color3.fromRGB(168, 85, 247),
		frameColor = Color3.fromRGB(32, 18, 48),
	},
	SOLAR_VIP = {
		id = "SOLAR_VIP",
		name = "Solar VIP Throne",
		voltsCost = 2500,
		vipFree = true,
		ringColor = Color3.fromRGB(250, 204, 21),
		frameColor = Color3.fromRGB(54, 40, 12),
	},
} :: { [string]: ChairSkinMeta }

CosmeticCatalog.BEAMS = {
	PLASMA_RED = {
		id = "PLASMA_RED",
		name = "Plasma Crimson",
		voltsCost = 0,
		beamColor = Color3.fromRGB(239, 68, 68),
	},
	ARC_CYAN = {
		id = "ARC_CYAN",
		name = "Tesla Arc Cyan",
		voltsCost = 350,
		beamColor = Color3.fromRGB(56, 189, 248),
	},
	VENOM_GREEN = {
		id = "VENOM_GREEN",
		name = "Bio-Surge Green",
		voltsCost = 600,
		beamColor = Color3.fromRGB(34, 197, 94),
	},
	GOLD_OVERDRIVE = {
		id = "GOLD_OVERDRIVE",
		name = "Solar Overdrive",
		voltsCost = 1100,
		beamColor = Color3.fromRGB(250, 204, 21),
	},
} :: { [string]: BeamSkinMeta }

CosmeticCatalog.RANK_TIERS = {
	{ minWins = 0, title = "SPARK", color = Color3.fromRGB(148, 163, 184) },
	{ minWins = 3, title = "VOLT RUNNER", color = Color3.fromRGB(56, 189, 248) },
	{ minWins = 10, title = "SURGE MASTER", color = Color3.fromRGB(34, 197, 94) },
	{ minWins = 25, title = "TESLA TITAN", color = Color3.fromRGB(168, 85, 247) },
	{ minWins = 50, title = "OVERLORD", color = Color3.fromRGB(250, 204, 21) },
} :: { RankTier }

function CosmeticCatalog.GetRankForWins(wins: number): RankTier
	local best = CosmeticCatalog.RANK_TIERS[1]
	for _, tier in ipairs(CosmeticCatalog.RANK_TIERS) do
		if wins >= tier.minWins then
			best = tier
		end
	end
	return best
end

return CosmeticCatalog
