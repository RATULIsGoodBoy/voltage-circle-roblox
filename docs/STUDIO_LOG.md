# VOLTAGE CIRCLE — Stage-Gate Studio Production Log

**Project:** `VOLTAGE CIRCLE` (`v3.0 Gold Master` Roblox Multi-Table Survival Arena)  
**Repository:** `/home/eyamim/Projects/voltage-circle-roblox` (`https://github.com/RATULIsGoodBoy/voltage-circle-roblox.git`)  
**Pipeline Standard:** Strict Stage-Gate Studio Pipeline (`Gate 0 -> Gate 1 -> Gate 2 -> Gate 3 -> Gate 4 -> Gate 5`)

---

## Non-Negotiable Hard Invariants
1. **Roblox ToS Lock:** Zero gambling/cards/suits/chips, zero firearms/self-harm, zero paid random lootboxes anywhere in `src/**/*.luau`. Everything remains strictly sci-fi **Reactor Charge (`0–21 GW`)**, **Tesla Plasma Core**, **Heart Batteries**, **Volts**, and **100% deterministic Robux powers**.
2. **Extend & Harden Policy:** Extend and harden the existing working `v2.0` Luau architecture without rewriting working foundations from scratch, preserving 100% backwards compatibility with `VoltageCircle_PlayerProfiles_v1`.
3. **Verification Gate (Mandatory After Every Department Pass):**
   - `python3 scripts/build_rbxlx.py`
   - `python3 tests/verify_roblox_project.py`
   No department may hand off while either command fails.

---

## Studio Department Roster
| Phase | Department / Team | Primary Ownership |
|---|---|---|
| Gate 0 | **Audit & Producer Desk** | Baseline codebase audit (`docs/REPO_AUDIT.md`) & Studio Log governance |
| Gate 1 | **Brainstorming / Creative & Systems Design Team** | Core loop, Plasma Pod mind-games, F2P gadget counterplay, Volts sinks, 7-day retention (`docs/GDD.md`) |
| Gate 1 | **Greenlight Review Board** | ToS audit, P2W churn caps, mobile HUD declutter, 3-arena frame budget & idea rejections (`docs/REVIEW_LOG.md`) |
| Gate 2 & 3A | **Systems Architecture + Economy & Monetization Teams** | `--!strict` typing, retry-hardened DataStore/MemoryStore/Teleport, `PolicyService`, Studio-only `productId == 0` guard, OP power caps, Volts Cosmetic Shop backend |
| Gate 2 & 3B | **Gameplay & AI Engineering + Implementation Teams** | Hardened 2P/4P/6P FSM, mid-round disconnect cleanup, Drain Core 2X feedback, Overtime Boss (`WARDEN OVERSEER`), non-robotic personality-driven `BotBrain.luau` |
| Gate 3C | **Shader, VFX & Lighting Team + Audio Design Team** | `Future` Lighting, `Atmosphere`, `ColorCorrectionEffect`, `DepthOfFieldEffect`, chair/core `ParticleEmitter` rigs, GW-reactive `PlasmaCoreOrb`, Lobby Spectator Sky-Bridge, centralized `SoundCatalog.luau` |
| Gate 3D & 5A | **UI/UX Engineering + Enhancement & Game Feel Team** | Responsive mobile `UIScale`, PC/Gamepad bindings, modal mutual-exclusion, Volts Cosmetic Shop UI, camera focus cuts, anticipation zoom, hit-stop FOV punch, directional screen shake |
| Gate 4 | **Security, Optimization & Debugging/QA Teams** | Anti-exploit remote sanitization, memory-leak sweep, expanded automated edge-case QA suite (`tests/verify_roblox_project.py`, `docs/QA_REPORT.md`) |
| Gate 5 | **Executive Producer** | Zero-TODO / zero-stub audit, GDD parity sign-off, final `VoltageCircle.rbxlx` build, git push |

---

## Stage-Gate Handoff Ledger

### Gate 0 — Repo Audit
- **Department:** Audit & Producer Desk
- **Deliverables:** `docs/REPO_AUDIT.md`, `docs/STUDIO_LOG.md`
- **Summary:** Completed line-by-line audit of all 13 `v2.0` Luau scripts, `default.project.json`, `scripts/build_rbxlx.py`, and `tests/verify_roblox_project.py`. Cataloged 10 concrete production/hardening defects (P2W OP spam & Revive bypass, unused F2P Volts cosmetic sink, DataStore/Teleport single-shot calls, mid-round disconnect stall risk, unwired Overtime Boss, missing Future lighting/VFX/SoundCatalog, modal overlap & mobile scaling gaps, `UseGadget` self-target edge case, Studio overflow queue drop).
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 135,973 bytes, 13 scripts; ToS 0 violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 0 APPROVED — Handing off to Gate 1 (Creative & Systems Design + Greenlight Review Board).**

### Gate 1 — Pre-Production & Greenlight
- **Departments:** Creative & Systems Design Team + Greenlight Review Board
- **Deliverables:** `docs/GDD.md`, `docs/REVIEW_LOG.md`
- **Summary:** Finalized `v3.0 Gold Master` GDD (Turn-1 5-second loop, Plasma Pod mind-games, Drain Core, Round 2+ Modifiers, `WARDEN OVERSEER` Overtime Boss, 8-gadget counterplay matrix, 3 Bot AI personalities, F2P Volts Cosmetics Shop sink, capped deterministic Robux monetization) and Greenlight Review Board sign-off with 15 enforceable mandates (`GL-TOS-01..02`, `GL-MON-01..05`, `GL-UX-01..04`, `GL-PERF-01..04`).
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 13 scripts; 0 ToS violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 1 GREENLIT — Handing off to Gate 3A (Systems Architecture + Economy & Monetization).**

### Gate 3A — Systems Architecture + Economy & Monetization
- **Departments:** Systems Architecture Team + Economy & Monetization Team
- **Modified Files:** `GameConfig.luau`, `PlayerDataService.luau`, `MonetizationService.luau`, `MatchmakingService.luau`, `Main.server.luau`
- **Summary:** Added OP power cap & Overtime Boss constants (`MAX_EMP_NUKES_PER_ROUND = 1`, `MAX_PERFECT_21_PER_MATCH = 2`, `MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1`); hardened `PlayerDataService.luau` with exponential-backoff retries, `UpdateAsync` receipt-preserving merges, `200`-entry receipt ring buffer, `UnlockedBeams` migration, and full `BuyOrEquipCosmetic` Volts sink; enforced strict `RunService:IsStudio()` gating on `productId == 0` / `gamepassId == 0`, fail-closed `PolicyService` attribute syncing, and pre-purchase eligibility hook in `MonetizationService.luau`; added `MemoryStoreService`/`TeleportService` retries, `TeleportInitFailed` recovery, Studio overflow feedback, and live cosmetic sync in `MatchmakingService.luau` and `Main.server.luau`.
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 151,275 bytes, 13 scripts; 0 ToS violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 3A APPROVED — Handing off to Gate 2 (Vertical Slice) & Gate 3B (Gameplay & AI Engineering).**

### Gate 2 (Vertical Slice) & Gate 3B — Gameplay & AI Engineering
- **Departments:** Gameplay & AI Engineering Team + Implementation Team
- **Modified Files:** `BotBrain.luau`, `TableMatchController.luau`
- **Summary:** Upgraded `BotBrain.luau` with 3 tactical personalities (`CALCULATOR`, `DAREDEVIL`, `TRICKSTER`) plus `BOSS` (`WARDEN OVERSEER`), humanized variable think delays (`0.72s–1.65s`), modifier-aware risk math, and bounty-aware target selection. Hardened `TableMatchController.luau` with mid-round `PlayerRemoving` seat power-down & prompt abort, simultaneous-death safe `pendingSurvivals` map (double-revive race proof), unified `ResolveFatalHit` guaranteeing 8s human Defib Revive & Bounty Volts on `OP_EMP_NUKE` / `CHAIN_SPARK` / Tiebreaker, server-enforced OP power caps (`CanUseMonetizationPower`), live `EquippedBeam` & `EquippedChair` rendering, `0.55s` Anticipation Pause FX, `WARDEN OVERSEER` Overtime Boss showdown, and leak-free idempotent `ResetTable()`.
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 172,271 bytes, 13 scripts; 0 ToS violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 2 & GATE 3B APPROVED — Handing off to Gate 3C (Shader, VFX & Lighting + Audio Design).**

### Gate 3C — Shaders, VFX, Lighting & Spatial Audio
- **Departments:** Shader, VFX & Lighting Team + Audio Design Team
- **Modified / Added Files:** `SoundCatalog.luau` (NEW), `ArenaBuilder.luau`, `scripts/build_rbxlx.py`, `tests/verify_roblox_project.py`
- **Summary:** Created centralized `SoundCatalog.luau` with 15 tuned 2D/3D spatial SFX cues, `Debris:AddItem` zero-leak cleanup, and looped spatial Reactor Core hum. Upgraded `ArenaBuilder.luau` with `Future` Lighting, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect`, `DepthOfFieldEffect`, `<= 1` shadow-casting light per arena (`CastShadow = false` on neon/domes), chair armrests/conduits, pre-allocated pooled `ParticleEmitter` rigs (`SparkBurst`, `ShieldMist`, `OverloadSmoke`, `CoreSparks`, `EmpWave`), GW-reactive `UpdateCoreIntensity`, overhead live Arena status signs, and the elevated glass **Spectator Sky-Bridge** spanning all 3 arenas.
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 185,115 bytes, 14 scripts; 0 ToS violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 3C APPROVED — Handing off to Gate 3D & Gate 5A (UI/UX Engineering + Polish & Game Feel).**

### Gate 3D & Gate 5A — UI/UX Engineering + Polish & Game Feel
- **Departments:** UI/UX Engineering Team + Enhancement & Game Feel Team
- **Modified Files:** `ClientController.client.luau`
- **Summary:** Added viewport-driven responsive `UIScale` (`0.70–1.05`) for compact phones to 4K displays, non-overlapping `TauntBar`, strict modal mutual exclusion (`SurvivalPrompt` auto-closes and locks out `PassModal`/`CosmeticModal`), full **Volts Cosmetics Shop UI (`🎨 SKINS`)** for Chair & Laser Beam skins, PC Keyboard + Console Gamepad bindings (`E`/`ButtonX`, `Q`/`ButtonY`, `C`/`ButtonR3`, `1–5`), OP Power cap indicator badges, centralized `SoundCatalog` 2D/3D spatial SFX & low-heart/countdown heartbeat loop, cinematic Camera Focus Cuts on Turret `AIM`/`ANTICIPATION`, Hit-Stop FOV punch (`63 -> 77 -> 70`), crimson/cyan screen flashes, and pooled chair/core `ParticleEmitter` emission.
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 201,574 bytes, 14 scripts; 0 ToS violations; Luau syntax & gameplay checks PASS).
- **Status:** **GATE 3D & GATE 5A APPROVED — Handing off to Gate 4 (Security, Optimization & Debugging/QA Hardening).**

### Gate 4 — Beta Hardening (Security, Optimization & Debugging/QA)
- **Departments:** Security & Anti-Exploit Team + Optimization & Profiling Team + Debugging & Automated QA Team
- **Modified / Added Files:** `GameConfig.luau`, `MonetizationConfig.luau`, `SoundCatalog.luau`, `PlayerDataService.luau`, `MonetizationService.luau`, `MatchmakingService.luau`, `ArenaBuilder.luau`, `TableMatchController.luau`, `Main.server.luau`, `ClientController.client.luau`, `tests/verify_roblox_project.py`, `docs/QA_REPORT.md`
- **Summary:** Adversarial read-only code audit uncovered 6 CRITICAL, 4 HIGH, 7 MEDIUM, and 5 LOW release blockers — all 22 resolved and verified: server-allowlisted `QUICK_TAUNT` (`SEC-01`), live `pendingSurvivals` window anti-spoofing (`SEC-02`), bot gadget-cap deadlock guard (`CONC-01`), turret/intermission OP concurrency lock (`CONC-02`), DataStore outage save-protection + concurrent `LoadPlayer` coalesce + parallel `BindToClose` (`DATA-01`/`DATA-02`), viewport-normalized `HudRoot` `UIScale` (`360px`->`4K`) + `CurrentCamera` re-bind + 6P scale-fitted buttons (`UX-01`), full PC & Gamepad `GuiService` bindings (`UX-02`), one-time `STARTER_PACK` gate (`SEC-03`), `REVENGE_BOUNTY` & `OP_PERFECT_21` phase/cap enforcement (`SEC-04`), turn-level anti-stall timer (`SEC-05`), pre-reveal Spectator Prediction lock (`SEC-06`), fail-closed join `PolicyService` attributes (`SEC-07`), complete `ResetTable()` & dual-face overhead signs (`PERF-01`), and `SoundCatalog` polyphony capping (`PERF-02`). Expanded `tests/verify_roblox_project.py` to 21 ToS patterns, zero-stub scan, 15 Greenlight invariants, 6 Stage-Gate docs, and edge-case simulations.
- **Verification Gate:** **PASS** (`VoltageCircle.rbxlx` rebuilt: 217,552 bytes, 14 scripts; 21 ToS patterns 0 violations; 0 stubs; 15/15 Greenlight mandates PASS; all edge-case simulations PASS).
- **Status:** **GATE 4 BETA HARDENED — Handing off to Gate 5 (Executive Producer Gold Master Sign-Off).**

### Gate 5 — Gold Master & Executive Producer Sign-Off
- **Department:** Executive Producer Desk
- **Deliverables:** `README.md` (`v3.0 Gold Master`), final `VoltageCircle.rbxlx`, final `docs/STUDIO_LOG.md` sign-off, GitHub push to `origin main`.
- **Gold Master Checklist:**
  - [x] **Gate 0 -> Gate 5 Complete:** Repo Audit (`REPO_AUDIT.md`), Greenlight (`GDD.md`, `REVIEW_LOG.md`), Vertical Slice, Alpha (all 6 Production Teams), Beta Hardening (`QA_REPORT.md`), Polish & Gold Master Sign-Off (`STUDIO_LOG.md`).
  - [x] **Roblox ToS Lock:** 21 prohibited patterns (`0` hits across all 14 `--!strict` Luau scripts), allowlisted taunts, fail-closed `PolicyService` attributes, 100% deterministic Robux catalog.
  - [x] **Zero TODOs / Stubs / Placeholder Logic:** Verified `0` `TODO`/`FIXME`/`HACK`/`XXX` markers across `src/`.
  - [x] **100% GDD Parity & Backwards-Compatible DataStore:** `VoltageCircle_PlayerProfiles_v1` preserved with safe additive migrations (`UnlockedBeams`, bounded `ReceiptOrder`).
  - [x] **Fresh Verified Place File:** `VoltageCircle.rbxlx` freshly rebuilt (`14` embedded scripts) and verified via `tests/verify_roblox_project.py`.
- **Final Verdict:** **GOLD MASTER APPROVED FOR SHIPPING (`v3.0`).**

---

## Rejected Ideas Register (Enforced by Greenlight Review Board)

| ID | Rejected Proposal | Risk Category | Reason for Rejection | Approved Safe Alternative |
|---|---|---|---|---|
| **R-01** | Paid Random Gadget / Skin Crates (Lootboxes) | Roblox ToS & Legal Compliance | Violates deterministic Robux invariant and minor paid-random-item restrictions. | 100% deterministic Robux catalog + direct-purchase F2P Volts Cosmetics Shop. |
| **R-02** | Uncapped `OP_EMP_NUKE` Spam & Un-revivable Instant Kills | P2W Churn & Fairness | Enables multi-nuke table wipes with zero counterplay and steals human Defib Revive opportunities. | Hard caps (`MAX_EMP_NUKES_PER_ROUND = 1`, `MAX_PERFECT_21_PER_MATCH = 2`, `MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1`) + universal 8s Defib Revive on fatal hits + pre-purchase eligibility guard. |
| **R-03** | Permanent `+2X Damage` Gamepass | Core Balance / P2W Lockout | Breaks 3-Heart TTK fairness for F2P lobbies. | Retain utility/prestige Gamepasses (`VIP_HIGH_VOLTAGE`, `EXTRA_GADGET_SLOT`, `POD_ODDS_TRACKER`); keep 2X bursts situational via F2P `OVERCHARGE_2X` or `DRAIN_CORE`. |
| **R-04** | Per-Seat Dynamic `PointLight`s on All 18 Chairs + High-Poly Meshes | Mobile 60-FPS Frame Budget | Exceeds mobile Future-lighting shadow/fillrate budget across 3 active arenas. | `<= 1` shadow-casting light per arena + `Neon` chair rings + `BloomEffect` + pre-allocated pooled `ParticleEmitter`s triggered via `:Emit()`. |
| **R-05** | Paid Volts Wagering / Ante Pot Tables | Roblox ToS (Simulated Gambling) | Prohibited simulated-gambling mechanic on Roblox regardless of currency source. | Zero-stake Volts faucets + `0`-cost `+25V` Spectator Predictions. |
| **R-06** | Robotic Instant `0.1s` Bot Turns | Game Feel & Clip Readability | Destroys tabletop suspense and reads as synthetic. | Personality-driven `BotBrain` (`CALCULATOR`, `DAREDEVIL`, `TRICKSTER`) with variable `0.75s–1.55s` humanized think delays. |
