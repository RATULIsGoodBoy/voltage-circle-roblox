# VOLTAGE CIRCLE — Gate 0 Repository Audit (`v2.0` Baseline -> `v3.0 Gold Master` Roadmap)

**Audit Target:** `/home/eyamim/Projects/voltage-circle-roblox` (commit `c8ab86d`, `v2.0 Council Edition`)  
**Audited Scope:** All 13 Luau modules under `src/`, `default.project.json`, `scripts/build_rbxlx.py`, `tests/verify_roblox_project.py`, `README.md`, and `docs/COUNCIL_1000_SUGGESTIONS.md`.

---

## 1. File-by-File Baseline Inventory

| Script | Location | Lines | `--!strict` | Baseline Role & Health |
|---|---|---:|:---:|---|
| `GameConfig.luau` | `ReplicatedStorage/Shared` | 85 | Yes | Core constants (`21 GW`, timers, 3 arenas, Volts faucets, 5 Round Modifiers). Missing OP power cap constants, Overtime Boss tuning, and anticipation pause timing. |
| `CosmeticCatalog.luau` | `ReplicatedStorage/Shared` | 117 | Yes | Defines 5 Chair Skins (`0–2,500V`), 4 Beam Skins (`0–1,100V`), and 5 Rank Tiers (`SPARK` -> `OVERLORD`). **Gap:** Never wired into a purchase/equip remote or beam color renderer. |
| `GadgetCatalog.luau` | `ReplicatedStorage/Shared` | 127 | Yes | Clean catalog of 8 sci-fi survival gadgets (`SCANNER`, `POLARITY_FLIP`, `OVERCHARGE_2X`, `EJECT_POD`, `SHOCK_CLAMPS`, `ENERGY_SHIELD`, `UNO_REFLECTOR`, `STEAL_CLAW`). ToS-clean. |
| `MonetizationConfig.luau` | `ReplicatedStorage/Shared` | 172 | Yes | 9 deterministic Developer Products + 3 Gamepasses (`productId = 0` placeholders for Creator Dashboard). Zero paid random lootboxes. |
| `Remotes.luau` | `ReplicatedStorage/Shared` | 66 | Yes | Typed creation/lookup of 6 RemoteEvents under `ReplicatedStorage.VoltageRemotes`. Clean and strict. |
| `ArenaBuilder.luau` | `ServerScriptService` | 453 | Yes | Procedural Neon Social Lobby + 3 Queue Pads + 3 six-seat Arenas. **Gaps:** No `Future` lighting, no `Atmosphere`/`ColorCorrection`/`DepthOfField`, no pooled `ParticleEmitter` bursts, no GW-reactive `PlasmaCoreOrb`, no overhead live arena status HUD, no Lobby Spectator Sky-Bridge. |
| `BotBrain.luau` | `ServerScriptService` | 190 | Yes | Stylized R15 bot rigs + Reactor/Turret heuristics. **Gaps:** Fixed robotic turn waits (`0.95s`/`1.0s`), single uniform AI personality, unaware of Round Modifiers (`DOUBLE_SURGE`, `SUPER_STORM`, `BLACKOUT_CORE`) or Bounty targets. |
| `MatchmakingService.luau` | `ServerScriptService` | 279 | Yes | Dual-layer local 8s queue + `MemoryStoreService` / `TeleportService:ReserveServer`. **Gaps:** No retry wrapper on MemoryStore/Teleport, no `TeleportService.TeleportInitFailed` recovery, and Studio 3-table overflow drops queued players without resetting client queue HUD. |
| `MonetizationService.luau` | `ServerScriptService` | 208 | Yes | `MarketplaceService` + `PolicyService` + idempotent `ProcessReceipt`. **Gaps:** Lacks pre-purchase eligibility hook (`CanUseMonetizationPower`) to prevent charging Robux when an OP cap is reached or round already ended; `PromptGamepass` silent in live servers when `gamepassId == 0`. |
| `PlayerDataService.luau` | `ServerScriptService` | 246 | Yes | `VoltageCircle_PlayerProfiles_v1` DataStore + `leaderstats` + 7-day login streak. **Gaps:** Single-shot `GetAsync`/`SetAsync` (no retry backoff or `UpdateAsync`), unbounded `ProcessedReceipts` dictionary growth, missing `UnlockedBeams` field and `BuyOrEquipCosmetic` transaction API. |
| `TableMatchController.luau` | `ServerScriptService` | 1,276 | Yes | Full table match FSM. **Critical defects cataloged in Section 2 below.** |
| `Main.server.luau` | `ServerScriptService` | 86 | Yes | Server bootstrapper + 8 req/sec sliding-window rate limiter. **Gaps:** Needs strict payload validation (`NaN`, integer ranges, string length caps) and cosmetic/pre-check hooks. |
| `ClientController.client.luau` | `StarterPlayerScripts` | 704 | Yes | 4-mode camera, Overload Danger Meter, Match/Lobby/Shop/Survival UI. **Gaps:** Inline 3-sound helper instead of centralized `SoundCatalog`, modal overlap (`passModal` stays visible under `survivalModal`), no responsive mobile `UIScale`, no Gamepad/keyboard turn shortcuts, no Volts Cosmetic Shop UI, no camera focus cuts/hit-stop/anticipation zoom. |

---

## 2. Critical & High-Priority Defects Identified for Gates 1–5

| ID | Severity | File & Location | Defect Description | Planned Fix Gate |
|---|---|---|---|---|
| **AUD-01** | **CRITICAL** | `TableMatchController.luau:505-527` | **Uncapped P2W `OP_EMP_NUKE` & Revive Bypass:** Players can spam `OP_EMP_NUKE` with zero per-round cap, AND victims dropped to `0` Hearts are set `eliminated = true` immediately, bypassing the 8s Second-Chance Defib Revive prompt and skipping Bounty payout. | Gate 1 (Policy) + Gate 3A/3B |
| **AUD-02** | **CRITICAL** | `TableMatchController.luau:401-436, 906-1153` | **Mid-Round Disconnect Deadlock / Delay:** No `Players.PlayerRemoving` listener on active matches; disconnecting during `RunSurvivalPrompt` stalls the table until timeout instead of aborting immediately and powering down the seat cleanly. | Gate 2 / Gate 3B |
| **AUD-03** | **HIGH** | `TableMatchController.luau:769-784, 1037-1046` | **`CHAIN_SPARK` & Tiebreaker Fatal Bypass:** Dropping a human contestant to `0` Hearts via Chain Spark splash or Tiebreaker spark skips the 8s Defib Revive prompt and skips elimination Volts/Bounty rewards. | Gate 3B |
| **AUD-04** | **HIGH** | `CosmeticCatalog.luau` / `PlayerDataService.luau` / `ClientController.client.luau` | **Dead F2P Volts Economy Sink:** `CosmeticCatalog` defines 5 Chair Skins & 4 Beam Skins, yet players cannot purchase or equip them with earned Volts, and `EquippedBeam` is never applied to `arena.laserBeam.Color`. | Gate 3A + Gate 3B + Gate 3D |
| **AUD-05** | **HIGH** | `TableMatchController.luau:61, 1235-1260` | **Unwired Overtime Boss (`overtimeTriggered`):** `self.overtimeTriggered` is initialized and serialized to clients, but no Overtime Boss (`WARDEN OVERSEER`) showdown is ever triggered in `StartMatch`. | Gate 3B |
| **AUD-06** | **HIGH** | `PlayerDataService.luau:93-102, 209-223` | **DataStore Resilience & Receipt Growth:** Single-shot `GetAsync`/`SetAsync` risks transient data loss on Roblox throttle spikes; `ProcessedReceipts` has no ring-buffer cap (could bloat over time). | Gate 3A |
| **AUD-07** | **HIGH** | `MatchmakingService.luau:133-203` | **MemoryStore/Teleport Recovery:** Missing retry backoff, missing `TeleportService.TeleportInitFailed` recovery handler, and Studio 3-table overflow drops dequeued players without clearing client `queued` UI. | Gate 3A |
| **AUD-08** | **MEDIUM** | `TableMatchController.luau:491, 636-663` | **Input Validation & Action Result Bugs:** `OP_PERFECT_21` sets `pendingAction.result = { action = "LOCK" }` instead of `{ type = "LOCK" }`; `UseGadget` does not reject `targetId == actor.id` on `SHOCK_CLAMPS`/`STEAL_CLAW`; `QUICK_TAUNT` has no per-player spam cooldown. | Gate 3B + Gate 4 |
| **AUD-09** | **MEDIUM** | `ArenaBuilder.luau` & `ClientController.client.luau` | **Shader, VFX & Spatial Audio Polish:** Missing `Future` lighting + `Atmosphere` + `ColorCorrection` + `DepthOfField`, no pooled chair/core `ParticleEmitter` FX, no centralized `SoundCatalog.luau`, no Lobby Spectator Sky-Bridge or live Arena Overhead status HUD. | Gate 3C |
| **AUD-10** | **MEDIUM** | `ClientController.client.luau:256-345, 558-618` | **Mobile UX Overlap & Game Feel:** `passModal` can overlap `survivalModal` during urgent 5s/8s countdowns; no responsive `UIScale` for compact phones; no Gamepad/keyboard turn shortcuts; no Turret focus camera cut, anticipation zoom, or hit-stop FOV punch. | Gate 3D + Gate 5A |

---

## 3. Baseline Roblox ToS Lock Status
- **Result:** PASS (`0` prohibited gambling, firearms/self-harm, alcohol, or paid random lootbox violations across all 13 baseline Luau scripts).
- **Invariant Action:** Every Gate 1–5 addition will preserve 100% ToS compliance and be verified automatically via `tests/verify_roblox_project.py`.
