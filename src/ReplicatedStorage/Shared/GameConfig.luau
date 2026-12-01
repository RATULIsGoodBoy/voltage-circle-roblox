--!strict
-- GameConfig.luau
-- Core tuning constants for VOLTAGE CIRCLE (100% Roblox-compliant Reactor Survival Arena)

local GameConfig = {
	GAME_TITLE = "VOLTAGE CIRCLE",
	MAX_CHARGE = 21, -- Target Reactor Charge in Gigawatts (GW); exceeding 21 triggers Overload
	STARTING_HEARTS = 3,
	VIP_BONUS_HEARTS = 1,
	MAX_GADGETS = 4,
	EXTRA_SLOT_MAX_GADGETS = 5,
	MAX_GADGETS_PER_TURN = 2,

	-- Pacing & Anti-AFK Timers (tuned for snappy 300+ CCU retention)
	TURN_TIME_SEC = 14,
	TURRET_AIM_TIME_SEC = 12,
	QUEUE_COUNTDOWN_SEC = 8, -- Auto-fills unfilled seats with smart R15 AI Bots so players never wait
	PANIC_PROMPT_SEC = 5, -- Impulse survival window when targeted at 1 Heart or Overloaded
	REVIVE_WINDOW_SEC = 8, -- Second-chance defibrillator window when dropping to 0 Hearts
	ROUND_INTERMISSION_SEC = 3,
	ANTICIPATION_PAUSE_SEC = 0.55, -- Tension drumroll pause before Plasma Pod discharge
	TAUNT_COOLDOWN_SEC = 2.0, -- Anti-spam cooldown for Quick-Taunt speech bubbles
	ALLOWED_TAUNTS = {
		["IT'S LIVE!"] = true,
		["PURE DUD!"] = true,
		["GOT 21 GW!"] = true,
		["ZAP ME!"] = true,
	},

	-- Anti-Churn OP Power Caps (enforced server-side by Greenlight Mandate GL-MON-01)
	MAX_EMP_NUKES_PER_ROUND = 1, -- Table-wide cap per round so whales cannot wipe tables instantly
	MAX_PERFECT_21_PER_MATCH = 2, -- Per-player match cap
	MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1, -- Max 1 non-survival OP power per player per round

	-- Overtime Boss Finale ("WARDEN OVERSEER") & Persistence Bounds
	ENABLE_OVERTIME_BOSS = true,
	OVERTIME_BOSS_HEARTS = 2,
	OVERTIME_BOSS_REWARD_VOLTS = 150,
	MAX_PROCESSED_RECEIPTS = 200, -- Bounded receipt ring buffer for DataStore safety

	-- Multi-Table Server Capacity (3 arenas x 6 seats = 18 active players + lobby spectators)
	ARENA_COUNT = 3,
	MIN_PLAYERS_PER_TABLE = 2,
	MAX_PLAYERS_PER_TABLE = 6,

	-- Cross-server Auto-Matchmaking Queue Settings
	QUEUE_MODES = {
		DUEL = { id = "DUEL", label = "2P DUEL", seats = 2, color = Color3.fromRGB(56, 189, 248) },
		CLASSIC = { id = "CLASSIC", label = "4P CLASSIC", seats = 4, color = Color3.fromRGB(234, 179, 8) },
		CHAOS = { id = "CHAOS", label = "6P CHAOS", seats = 6, color = Color3.fromRGB(239, 68, 68) },
	},

	-- Free-to-Play Currency ("Volts") & Daily Streak Retention Rewards
	VOLTS_PER_ROUND_SURVIVED = 15,
	VOLTS_PER_ELIMINATION = 35,
	VOLTS_PER_WIN = 120,
	SPECTATOR_PREDICT_REWARD_VOLTS = 25, -- Free 0-cost prediction bonus so spectators stay engaged!
	BOUNTY_BONUS_VOLTS = 75, -- Extra Volts awarded for eliminating a Bounty-marked rival
	SERVER_BOOST_DURATION_SEC = 900, -- 15-minute Server-Wide 2X Volts party boost
	VIP_VOLTS_MULTIPLIER = 1.5,
	DAILY_LOGIN_VOLTS = { 100, 150, 225, 300, 400, 550, 1000 },
	COWARD_CHARGE_THRESHOLD = 16, -- Standing below 16 with 3+ players triggers Low-Power Surge Check

	-- Energy Cell Pool Values (1..10 GW, plus rare Super Cell = instant 21 GW!)
	CELL_VALUES = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10 },
	SUPER_CELL_CHANCE = 0.04,

	-- Council v2.0 Escalating Round Modifiers (Round 2+ keeps every round intense & clippable!)
	MODIFIER_ORDER = { "DOUBLE_SURGE", "CHAIN_SPARK", "SUPER_STORM", "BLACKOUT_CORE", "STANDARD" },
	ROUND_MODIFIERS = {
		STANDARD = {
			id = "STANDARD",
			name = "STANDARD CORE",
			shortDesc = "Closest to 21 GW commands the Tesla Turret!",
			color = Color3.fromRGB(250, 204, 21),
		},
		DOUBLE_SURGE = {
			id = "DOUBLE_SURGE",
			name = "DOUBLE SURGE",
			shortDesc = "All LIVE plasma blasts deal +1 extra Heart damage this round!",
			color = Color3.fromRGB(239, 68, 68),
		},
		CHAIN_SPARK = {
			id = "CHAIN_SPARK",
			name = "CHAIN SPARK",
			shortDesc = "LIVE blasts have a 35% chance to arc 1 splash damage to a neighbor!",
			color = Color3.fromRGB(249, 115, 22),
		},
		SUPER_STORM = {
			id = "SUPER_STORM",
			name = "SUPER CELL STORM",
			shortDesc = "3X chance to draw an instant 21 GW Super Cell!",
			color = Color3.fromRGB(168, 85, 247),
		},
		BLACKOUT_CORE = {
			id = "BLACKOUT_CORE",
			name = "BLACKOUT CORE",
			shortDesc = "Pod counts hidden on HUD — use Scanners or X-Ray Vision!",
			color = Color3.fromRGB(56, 189, 248),
		},
	},
}

return GameConfig
