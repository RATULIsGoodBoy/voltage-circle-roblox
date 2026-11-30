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
	VIP_VOLTS_MULTIPLIER = 1.5,
	DAILY_LOGIN_VOLTS = { 100, 150, 225, 300, 400, 550, 1000 },
	COWARD_CHARGE_THRESHOLD = 16, -- Standing below 16 with 3+ players triggers Low-Power Surge Check

	-- Energy Cell Pool Values (1..10 GW, plus rare Super Cell = instant 21 GW!)
	CELL_VALUES = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10 },
	SUPER_CELL_CHANCE = 0.04,
}

return GameConfig
