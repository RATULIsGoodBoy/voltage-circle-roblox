# ⚡ VOLTAGE CIRCLE — `v3.0 Gold Master` Roblox Multi-Table Survival Arena

A **100% Roblox Terms-of-Use Compliant**, studio-hardened tabletop survival arena built specifically for **Roblox mechanics, 300+ CCU auto-matchmaking, mobile + PC + console playability, and fair deterministic Robux monetization**.

---

## 1. Roblox Terms of Service & Community Standards Lock

Audited and automatically verified across **21 prohibited patterns** (`tests/verify_roblox_project.py`) before every build:

| Concept | Roblox ToS Verdict | How **VOLTAGE CIRCLE** Solves It (100% Safe) |
|---|---|---|
| **Simulated Gambling / Playing Cards / Chips** | **BANNED** across all age ratings on Roblox. | **Reactor Charge (`0–21 GW`):** Pure sci-fi Energy Cell puzzle with a color-coded **Green / Yellow / Red Overload Risk Meter** — zero cards, zero suits, zero wagering (`0`-cost free Spectator Predictions). |
| **Firearms / Self-Harm** | **BANNED** under Roblox Community Standards. | **Tesla Plasma Core + "Drain Core" Coil Boost:** Players sit in neon containment chairs; the Turret Controller can **Zap a Rival** or **Drain the Core Coil** for an Extra Shot + `+1 DMG` (LIVE feedback zaps a Heart Battery). Zero firearms or self-harm. |
| **Paid Random Items / Mystery Crates** | **RESTRICTED** regionally for minors. | **100% Deterministic Robux Powers + F2P Volts Cosmetics Shop:** Every Robux button grants an exact, guaranteed power. `PolicyService` fail-closed attributes (`ArePaidRandomItemsRestricted`, `IsSubjectToChinaPolicies`) sync on join. |
| **Unfiltered Custom Broadcasts** | **MODERATION RISK** if unfiltered. | **Server-Allowlisted Quick-Taunts (`GameConfig.ALLOWED_TAUNTS`):** Only pre-approved sci-fi preset barks with a `2.0s` anti-spam cooldown are broadcast. |

---

## 2. How to Open & Play in Roblox Studio (2 Ways)

### Option A: 1-Click Open (Zero Setup Required)
1. Clone or download this repository.
2. Double-click **[`VoltageCircle.rbxlx`](VoltageCircle.rbxlx)** to open directly in **Roblox Studio** (embeds all **14 `--!strict` Luau scripts**).
3. Press **Play (F5)**!
   - `ArenaBuilder.luau` procedurally constructs the **Neon Social Lobby**, **Elevated Spectator Sky-Bridge**, **3 Glowing Queue Pads**, and **3 Future-Lit Voltage Arenas** with pooled `ParticleEmitter`s and spatial Reactor Core audio.
   - Unpublished `productId == 0` / `gamepassId == 0` items work **exclusively inside Roblox Studio (`RunService:IsStudio()`)** for instant monetization testing and are safely blocked on live servers until you configure your Creator Dashboard IDs.

### Option B: Sync with Rojo v7
```bash
rojo serve default.project.json
```

---

## 3. Gold Master (`v3.0`) Architecture — 14 `--!strict` Luau Modules

### `ReplicatedStorage/Shared`
- `GameConfig.luau` — Core `0–21 GW` tuning, 5 Round Modifiers, anti-churn OP caps (`1 EMP/round`, `2 Perfect 21/match`, `1 OP/round/player`), Overtime Boss (`WARDEN OVERSEER`), and `ALLOWED_TAUNTS`.
- `GadgetCatalog.luau` — 8 F2P tactical gadgets (`SCANNER`, `POLARITY_FLIP`, `OVERCHARGE_2X`, `EJECT_POD`, `SHOCK_CLAMPS`, `ENERGY_SHIELD`, `UNO_REFLECTOR`, `STEAL_CLAW`), capped at 2 gadgets/turn.
- `CosmeticCatalog.luau` — 5 Containment Chair Skins (`0–2,500 Volts`), 4 Tesla Laser Beam Skins (`0–1,100 Volts`), and 5 Win-Milestone Rank Tiers (`SPARK` -> `OVERLORD`).
- `MonetizationConfig.luau` — 9 deterministic Developer Products + 3 Gamepasses (`0` random items).
- `SoundCatalog.luau` — Centralized 15-cue 2D/3D spatial SFX manager with polyphony capping and `Debris:AddItem` zero-leak cleanup.
- `Remotes.luau` — Typed `VoltageRemotes` folder bootstrapper.

### `ServerScriptService`
- `Main.server.luau` — Server bootstrapper, 8 req/sec sliding-window rate limiter, strict payload sanitization, scoped product routing, and Volts Cosmetics Shop dispatch.
- `ArenaBuilder.luau` — `Future` Lighting, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect`, `DepthOfFieldEffect`, `<= 1` shadow light per Arena, pooled `:Emit()` `ParticleEmitter` chairs/cores, dual-face overhead Arena scoreboards, GW-reactive `UpdateCoreIntensity`, and Spectator Sky-Bridge.
- `PlayerDataService.luau` — Retry-hardened `UpdateAsync` persistence (`VoltageCircle_PlayerProfiles_v1`), outage save-guard, concurrent load coalescing, `200`-entry receipt ring buffer, parallel `BindToClose`, 7-day login streak (`100 -> 1,000 Volts` + Day-7 Free Revive Ticket), and `BuyOrEquipCosmetic`.
- `MonetizationService.luau` — Idempotent `ProcessReceipt` with fallback ticket/Volts protection, pre-purchase eligibility gate, one-time `STARTER_PACK` enforcement, fail-closed `PolicyService` sync, and strict `RunService:IsStudio()` gating.
- `MatchmakingService.luau` — Dual-layer 8s auto-matchmaking (`2P DUEL`, `4P CLASSIC`, `6P CHAOS`) with R15 Bot backfill, retry-hardened `MemoryStoreService` / `TeleportService:ReserveServer`, async overflow teleport, and `TeleportInitFailed` recovery.
- `BotBrain.luau` — 3 distinct AI personalities (`CALCULATOR`, `DAREDEVIL`, `TRICKSTER`) plus the `WARDEN OVERSEER` Overtime Boss, modifier/bounty-aware heuristics, and humanized variable think delays (`0.72s–1.65s`).
- `TableMatchController.luau` — Multi-table FSM with mid-round disconnect cleanup, `CharacterAdded` re-seating, anti-spoofing live survival windows, simultaneous-death concurrent 8s Defib Revive, anti-stall turn deadlines, `0.55s` Anticipation Pause, live Chair/Beam cosmetics, Overtime Boss Finale, and full idempotent `ResetTable()`.

### `StarterPlayer/StarterPlayerScripts`
- `ClientController.client.luau` — Exact viewport-normalized `HudRoot` + `UIScale` (`360px` phones -> `4K` monitors), `<= 2` primary Charge Turn controls, PC Keyboard + Console Gamepad bindings with `GuiService` modal focus, strict modal mutual exclusion, **Volts Cosmetics Shop (`🎨 SKINS`)**, 4-mode camera with Turret Focus Cuts, Hit-Stop FOV Punch, directional screen shake, pooled VFX bursts, and dynamic low-heart/countdown heartbeat audio.

---

## 4. Fair, High-Converting Monetization Setup

Paste your published Roblox Creator Dashboard IDs into [`src/ReplicatedStorage/Shared/MonetizationConfig.luau`](src/ReplicatedStorage/Shared/MonetizationConfig.luau):

- **Impulse Survival Windows (Live Server-Validated Windows Only):** `EMERGENCY_REVIVE` (39 R$, 8s window — new players start with 1 Free Revive Ticket), `PANIC_TITAN_SHIELD` (25 R$, 5s window), `PANIC_UNO_REFLECT` (49 R$, 5s rival-aim window).
- **Anti-Churn Capped OP Powers (`1 OP / round / player`):** `OP_PERFECT_21` (35 R$, max 2/match, Charge Phase only), `OP_XRAY_VISION` (29 R$), `OP_EMP_NUKE` (99 R$, max 1/round table-wide; fatal hits still honor human 8s Defib Revive), `REVENGE_BOUNTY` (19 R$).
- **Social Boosts & Bundles:** `STARTER_PACK` (79 R$, strictly one-time), `SERVER_2X_VOLTS` (45 R$, 15-min server-wide 2X party boost).
- **Permanent Gamepasses:** `VIP_HIGH_VOLTAGE` (299 R$), `EXTRA_GADGET_SLOT` (199 R$), `POD_ODDS_TRACKER` (149 R$).

---

## 5. Stage-Gate Studio Documentation (`docs/`)
- [`docs/REPO_AUDIT.md`](docs/REPO_AUDIT.md) — Gate 0 baseline audit & defect inventory
- [`docs/GDD.md`](docs/GDD.md) — Gate 1 Game Design Document (core loop, gadgets, modifiers, Overtime Boss, economy)
- [`docs/REVIEW_LOG.md`](docs/REVIEW_LOG.md) — Gate 1 Greenlight Review Board audit, 15 mandates & 6 rejected ideas
- [`docs/QA_REPORT.md`](docs/QA_REPORT.md) — Gate 4 adversarial Security, Optimization & QA findings & fixes (`15/15` mandates PASS)
- [`docs/STUDIO_LOG.md`](docs/STUDIO_LOG.md) — Full Stage-Gate handoff ledger, Rejected Ideas Register & Executive Producer Sign-Off
- [`docs/COUNCIL_1000_SUGGESTIONS.md`](docs/COUNCIL_1000_SUGGESTIONS.md) — 12-Agent Council 1,000-suggestion & 100-question matrix

---

## 6. Build & Automated Verification Gate
```bash
python3 scripts/build_rbxlx.py          # Rebuild VoltageCircle.rbxlx (14 embedded Luau scripts)
python3 tests/verify_roblox_project.py  # Run 21-pattern ToS audit, --!strict, zero-stub, security, RBXLX & edge-case tests
```
