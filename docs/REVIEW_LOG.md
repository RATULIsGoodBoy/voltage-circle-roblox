# VOLTAGE CIRCLE (`v3.0 Gold Master`) — Gate 1 Greenlight Review Log

**Review Board:** Greenlight Review Board (Compliance, Economy Fairness, Mobile Ergonomics & Performance Governance)  
**Target Repository:** `/home/eyamim/Projects/voltage-circle-roblox` (Audited Baseline: `v2.0 Council Edition`, commit `c8ab86d`)  
**Audited Evidence:** `docs/REPO_AUDIT.md`, `src/ReplicatedStorage/Shared/GameConfig.luau`, `src/ReplicatedStorage/Shared/MonetizationConfig.luau`, `src/ReplicatedStorage/Shared/CosmeticCatalog.luau`, `src/ServerScriptService/ArenaBuilder.luau`, `src/ServerScriptService/MonetizationService.luau`, `src/ServerScriptService/TableMatchController.luau`, `src/ServerScriptService/PlayerDataService.luau`, `src/ServerScriptService/BotBrain.luau`, `src/ServerScriptService/Main.server.luau`, `src/StarterPlayer/StarterPlayerScripts/ClientController.client.luau`, and `tests/verify_roblox_project.py`.  
**Board Verdict:** **CONDITIONAL PASS** (Promotes to **GREENLIT** once Gates 3A–3D & Gate 4 verify every mandatory condition below).

---

## 1. Greenlight Verdict & Gate 1 Sign-Off Criteria

### 1.1 Official Board Determination
- **Status:** **`CONDITIONAL PASS -> GREENLIT` (Pending Gate 3A–3D Implementation & Gate 4 Verification)**
- **Rationale:** The `v2.0` baseline establishes a ToS-clean sci-fi Reactor Survival architecture (`0–21 GW` Charge, Plasma Pods, Tesla Turret, deterministic Robux products, 3-arena procedural layout) with **zero prohibited gambling, firearm, alcohol, or paid lootbox violations**. However, production release to 300+ CCU mobile/PC/console traffic is **blocked from unconditional Greenlight** until the critical P2W churn loopholes (`AUD-01`, `AUD-03`), dead F2P Volts sink (`AUD-04`), pre-purchase Robux validation gap, compact-mobile UI overflows & modal overlap (`AUD-10`), and 3-arena `Future`-lighting / FX / audio cleanup guardrails (`AUD-09`) are enforced in code.

### 1.2 Mandatory Sign-Off Matrix (Conditions for Promotion to `GREENLIT`)

| Mandate ID | Audit Domain | Enforcing Gate(s) | Primary Target Modules | Pass Condition for `GREENLIT` |
|---|---|---|---|---|
| **GL-TOS-01** | Roblox ToS Lock | Gate 3A–3D, Gate 4 | All `src/**/*.luau`, `tests/verify_roblox_project.py` | Zero prohibited gambling/card/suit/chip/wager, firearm/self-harm, alcohol, or paid RNG lootbox terms or mechanics; automated scanner passes with `0` hits. |
| **GL-TOS-02** | PolicyService Attribute Sync | Gate 3A | `MonetizationService.luau` | `PolicyService:GetPolicyInfoForPlayerAsync` runs on join (fail-closed) and syncs compliance attributes (`ArePaidRandomItemsRestricted`, `PolicyLoaded`) onto `Player` via `SetAttribute`. |
| **GL-MON-01** | OP Power Caps | Gate 3A, Gate 3B | `GameConfig.luau`, `TableMatchController.luau` | Enforces `MAX_EMP_NUKES_PER_ROUND = 1` (table-wide), `MAX_PERFECT_21_PER_MATCH = 2` (per player), and `MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1` (per player). |
| **GL-MON-02** | Universal 8s Defib Revive | Gate 3B | `TableMatchController.luau` | Every un-revived human reaching `0` Hearts — including via `OP_EMP_NUKE`, `CHAIN_SPARK`, or Tiebreaker spark — receives the mandatory `8s` `REVIVE` prompt and unified elimination/Bounty payout path. |
| **GL-MON-03** | Pre-Purchase Eligibility Gate | Gate 3A, Gate 3B | `MonetizationService.luau`, `Main.server.luau`, `TableMatchController.luau` | Server validates table/cap/ownership eligibility (`CanUseMonetizationPower`) **before** calling `MarketplaceService:PromptProductPurchase` (or Studio Test grant / Free Revive Ticket consumption). |
| **GL-MON-04** | Studio-Only `productId == 0` Gate | Gate 3A, Gate 4 | `MonetizationService.luau`, `MonetizationConfig.luau` | `productId == 0` and `gamepassId == 0` can **never** grant perks outside `RunService:IsStudio()`; live servers emit a clear non-grant toast and log a startup warning if `0` IDs remain. |
| **GL-MON-05** | F2P Volts Cosmetic Shop Sink | Gate 3A, Gate 3B, Gate 3D | `PlayerDataService.luau`, `TableMatchController.luau`, `ClientController.client.luau` | Players can spend earned Volts on Chair Skins (`0–2,500V`) and Beam Skins (`0–1,100V`), persisted backwards-compatibly in `VoltageCircle_PlayerProfiles_v1`, with `EquippedBeam` applied to `arena.laserBeam.Color`. |
| **GL-UX-01** | Charge Turn `<= 2` Primary Actions | Gate 3D | `ClientController.client.luau` | Charge Turn primary action row contains strictly `<= 2` buttons (`CHARGE` and `LOCK IN`); gadgets and OP powers stay visually secondary and never crowd primary thumb targets. |
| **GL-UX-02** | Adaptive Mobile `UIScale` (`360–430px`) | Gate 3D | `ClientController.client.luau` | Dynamic `UIScale` reacts to `ViewportSize` changes so `TopBar`, `LobbyDock`, `MatchDock`, `TauntBar`, and all modals fit cleanly without clipping or collision on `360–430px` compact phones. |
| **GL-UX-03** | Modal Mutual Exclusion | Gate 3D | `ClientController.client.luau` | `SurvivalPrompt` (`PANIC` / `REVIVE`) automatically closes `PassModal` and `CosmeticModal` and blocks reopening until resolved; `PassModal` and `CosmeticModal` mutually exclude each other. |
| **GL-UX-04** | PC & Console Gamepad Bindings | Gate 3D | `ClientController.client.luau` | Full keyboard shortcuts (`C`, `E`/`Space`, `Q`, `1–5`, `Esc`) and Console Gamepad bindings (`ButtonX`, `ButtonB`, `ButtonY`, `ButtonL1`/`ButtonR1`, D-Pad navigation) wired with context-sensitive guards. |
| **GL-PERF-01** | 1 Shadow Light / Arena Cap | Gate 3C | `ArenaBuilder.luau` | Strictly `<= 1` shadow-casting light per arena (`<= 3` across all 3 arenas); **zero** per-seat dynamic `PointLight`s on the 18 chairs; decorative neon rings/domes set `CastShadow = false`. |
| **GL-PERF-02** | Pre-Allocated Pooled Particles | Gate 3C, Gate 3B | `ArenaBuilder.luau`, `TableMatchController.luau` | All combat/core `ParticleEmitter`s are pre-allocated at world build (`Enabled = false`) and triggered via `:Emit(count)` only; zero runtime emitter instantiation. |
| **GL-PERF-03** | `Debris:AddItem` Transient Audio | Gate 3C, Gate 3D, Gate 4 | `SoundCatalog.luau`, `ClientController.client.luau`, `TableMatchController.luau` | Every transient `Sound` uses `Debris:AddItem(sound, lifetime)` (replacing raw `task.delay` destruction) with bounded polyphony so 18-seat bursts never leak instances. |
| **GL-PERF-04** | Full `ResetTable` Bot & FX Cleanup | Gate 3B, Gate 4 | `TableMatchController.luau` | Idempotent `ResetTable()` destroys all `botRig` models, disables `laserBeam` + clears `Attachment1`, resets all 6 seats/billboards/shields/rings, resets `PlasmaCoreOrb`, and clears transient match state & OP counters. |

---

## 2. Roblox ToS Compliance Audit

### 2.1 Baseline Verification Findings (`v2.0`)
| Compliance Pillar | Baseline Inspection Result | Verified Evidence | v3.0 Mandatory Guardrail |
|---|---|---|---|
| **Zero Simulated Gambling / Cards / Suits / Chips** | **PASS** | `GameConfig.luau:7, 46` uses sci-fi Reactor Charge (`0–21 GW`) and Energy Cells (`1–10 GW` + Super Cell). Zero card decks, suits (`♠♥♦♣`), poker chips, roulette wheels, or wagering mechanics. Spectator prediction (`GameConfig.luau:38`) has `0` entry cost and awards `+25` free Volts. | Preserve pure sci-fi reactor terminology across all v3.0 UI copy, Overtime Boss (`WARDEN OVERSEER`), and Cosmetics. Forbid any paid entry fees, ante pots, or Volts wagering (see **R-05**). |
| **Zero Firearms / Self-Harm** | **PASS** | `ArenaBuilder.luau:215-261` and `TableMatchController.luau:720-826` use an automated central **Tesla Plasma Turret**, **Plasma Pods (`LIVE` / `DUD`)**, **Heart Batteries**, and **Drain Core** (extra-shot energy overload). Zero guns, revolvers, shells, blood, or self-harm framing. | Retain non-violent sci-fi plasma zap aesthetics (`Spark`, `Surge`, `Flatlined` / `Offline` seat power-down). Never depict realistic weaponry or self-directed harm. |
| **Zero Alcohol / Controlled Substances** | **PASS** | `GadgetCatalog.luau` contains 8 sci-fi tactical devices (`SCANNER`, `POLARITY_FLIP`, `OVERCHARGE_2X`, `EJECT_POD`, `SHOCK_CLAMPS`, `ENERGY_SHIELD`, `UNO_REFLECTOR`, `STEAL_CLAW`). Zero beer/bar/substance references. | All new v3.0 audio, bot barks, and UI strings must remain `All Ages / Minimal` sci-fi arcade appropriate. |
| **Zero Paid Random Lootboxes** | **PASS** | `MonetizationConfig.luau:30-158` defines 9 deterministic Developer Products (`19–99 R$`) and 3 deterministic Gamepasses (`149–299 R$`). Every Robux purchase grants a 100% known, explicit outcome. | Permanently reject random paid crates/spins (**R-01**). All Chair & Beam Skins in `CosmeticCatalog.luau` must be direct-purchase with F2P Volts (or deterministic Starter Pack / VIP unlocks). |
| **`PolicyService` Regional Compliance & Attribute Syncing** | **PARTIAL — ACTION REQUIRED (`GL-TOS-02`)** | `MonetizationService.luau:42-63` queries `PolicyService:GetPolicyInfoForPlayerAsync(player)` on join and caches `ArePaidRandomItemsRestricted` server-side (fail-closed `true` on pcall error), **but does not sync policy attributes onto the `Player` instance** for client/UI verification or audit telemetry. | **Gate 3A Mandate:** Inside `MonetizationService.RefreshPlayerAccess(player)`, write `player:SetAttribute("ArePaidRandomItemsRestricted", restricted)` and `player:SetAttribute("PolicyLoaded", true)` (defaulting fail-closed `true` immediately on `PlayerAdded` before async fetch completes). Never gate deterministic items behind RNG, and ensure clients can inspect synced policy attributes cleanly. |

### 2.2 Automated Compliance Scanner Expansion (Gate 4)
`tests/verify_roblox_project.py:21-33` currently enforces 11 regex patterns (`blackjack`, `roulette`, `casino`, `poker`, `slot machine`, `suicide`, `self-shot`, `shoot self`, `beer`, `gambling`, `[♠♥♦♣]`). Gate 4 must preserve all existing checks and extend the scanner to guard against regressions introducing `lootbox`, `wager`, `ante`, `poker chip`, `revolver`, `shotgun`, `firearm`, `alcohol`, `vodka`, and `whiskey` in `src/**/*.luau`.

---

## 3. P2W Churn Risk & Fair Monetization Mandates

### 3.1 Baseline Risk Audit (`MonetizationConfig.luau`, `MonetizationService.luau`, `TableMatchController.luau`)
Review of `v2.0` revealed **four severe P2W / buyer-trust defects** that will trigger F2P player churn and negative thumbs-down ratios at scale:

1. **Uncapped `OP_EMP_NUKE` & `OP_PERFECT_21` Spam (`AUD-01`, `TableMatchController.luau:482-527`):** A high-spending player can repeatedly trigger `OP_EMP_NUKE` (`99 R$`) in the same round to sweep an entire 6-player table, or chain `OP_PERFECT_21` (`35 R$`) every round to bypass the 21 GW push-your-luck core loop entirely.
2. **Un-Revivable Instant Eliminations (`AUD-01`, `AUD-03`):**
   - `OP_EMP_NUKE` (`TableMatchController.luau:517-522`) sets `rival.eliminated = true` immediately on `0` Hearts without triggering `RunSurvivalPrompt(rival, "REVIVE", false)` and skips Bounty payout.
   - `CHAIN_SPARK` splash (`TableMatchController.luau:778-781`) and Tiebreaker voltage sparks (`TableMatchController.luau:1040-1043`) also set `eliminated = true` directly, bypassing the `8s` Defib Revive window and skipping elimination/Bounty rewards.
3. **Missing Pre-Purchase Eligibility Gate (`MonetizationService.luau:79-124`):** `PromptProduct` calls `MarketplaceService:PromptProductPurchase` without checking if the player is alive, inside an active match, below OP caps, or targeting a valid unbountied rival (for `REVENGE_BOUNTY`), or whether `STARTER_PACK` is already owned (`profile.BoughtStarterPack`). Charging Robux only to fall back to a refund toast creates friction and refund complaints.
4. **Silent `gamepassId == 0` & Dead F2P Volts Sink (`MonetizationService.luau:131-142`, `CosmeticCatalog.luau`, `PlayerDataService.luau`):**
   - `PromptProduct` properly warns in live servers when `productId == 0`, whereas `PromptGamepass` silently returns without feedback if `gamepassId == 0`.
   - `CosmeticCatalog.luau` defines 5 Chair Skins (`0–2,500V`) and 4 Beam Skins (`0–1,100V`), but players have **zero UI or server API** to buy or equip them with earned Volts, leaving F2P progression without a spend loop.

### 3.2 Mandatory Fair Monetization Controls (Enforced in Gates 3A, 3B, 3D)

1. **Hard OP Power Caps (`GameConfig.luau` + `TableMatchController.luau`):**
   - `GameConfig.MAX_EMP_NUKES_PER_ROUND = 1` (**table-wide** across all contestants per round; once any contestant fires an EMP Nuke in Round *N*, further EMP Nukes are locked until Round *N+1*).
   - `GameConfig.MAX_PERFECT_21_PER_MATCH = 2` (**per player** across an entire match; prevents buying guaranteed turret control every round).
   - `GameConfig.MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1` (**per player** per round across `OP_PERFECT_21`, `OP_XRAY_VISION`, `OP_EMP_NUKE`, and `REVENGE_BOUNTY`; keeps survival prompts `PANIC_TITAN_SHIELD`, `PANIC_UNO_REFLECT`, and `EMERGENCY_REVIVE` independent of offensive OP caps).
   - Client HUD must surface cap/cooldown state cleanly (e.g., `"USED"` / `"MAXED"` tint) once reached.
2. **Mandatory 8-Second Defib Revive Window on ALL Fatal Damage (`TableMatchController.luau`):**
   - Centralize lethal-damage handling so **every** fatal hit dropping an un-revived human (`not target.isBot and not target.revivedOnce`) to `0` Hearts triggers `RunSurvivalPrompt(target, "REVIVE", false)` for the full `GameConfig.REVIVE_WINDOW_SEC` (`8` seconds) — explicitly covering:
     - Direct Turret `LIVE` blasts (existing),
     - `OP_EMP_NUKE` hits (`TableMatchController.luau:511-525` — note: if multiple humans hit `0` Hearts from one EMP Nuke, resolve each un-revived human's revive check cleanly without mutating live tables unsafely or deadlocking),
     - `CHAIN_SPARK` neighbor splash hits (`TableMatchController.luau:769-784`),
     - Tiebreaker voltage sparks (`TableMatchController.luau:1037-1046`),
     - Overtime Boss (`WARDEN OVERSEER`) lethal attacks when added in Gate 3B.
   - If the player skips or times out (or already used their 1 match revive), route elimination through the single helper that marks `eliminated = true`, awards `VOLTS_PER_ELIMINATION` + `BOUNTY_BONUS_VOLTS` (if applicable) to the attacker, and updates billboards/clients.
   - Preserve F2P fairness: every new player starts with `1` Free Revive Ticket (`PlayerDataService.luau:46`) and earns `+1` on Day 7 Login Streak (`PlayerDataService.luau:115-117`), so F2P players experience Defib Revives firsthand without paying Robux.
3. **Pre-Purchase Eligibility Check Before `PromptProductPurchase` (`MonetizationService.luau` + `Main.server.luau` + `TableMatchController.luau`):**
   - Register a server eligibility hook: `MonetizationService.SetEligibilityCallback((player: Player, productKey: string) -> (boolean, string?))`.
   - Before calling `MarketplaceService:PromptProductPurchase` (and before consuming Free Revive Tickets or executing Studio Test Mode), `PromptProduct` MUST verify:
     - For `STARTER_PACK`: reject if `profile.BoughtStarterPack == true` (`"Starter Pack already owned!"`).
     - For `SERVER_2X_VOLTS`: always eligible (stacks duration cleanly via `PlayerDataService.ActivateServerBoost`).
     - For table-scoped powers (`EMERGENCY_REVIVE`, `PANIC_TITAN_SHIELD`, `PANIC_UNO_REFLECT`, `OP_PERFECT_21`, `OP_XRAY_VISION`, `OP_EMP_NUKE`, `REVENGE_BOUNTY`): invoke `ctrl:CanUseMonetizationPower(player, productKey)` checking: match active, valid contestant, alive/revive-window state, OP round/match caps (`GL-MON-01`), not already holding active effect (`xrayActive`, `shield`, `reflector`), valid unbountied rival exists for `REVENGE_BOUNTY`, and `OP_PERFECT_21` only usable during `CHARGE_TURN` while not already at `21 GW` or overloaded.
   - If ineligible, fire a clear `BannerToast` with the reason and return **without** opening the Robux prompt. Retain `ProcessReceipt`'s mid-purchase credit fallback (`Volts + FreeReviveTicket`) strictly for asynchronous race conditions where the match ends while the Roblox purchase sheet is already open.
4. **Strict Studio-Only `RunService:IsStudio()` Gate on `productId == 0` / `gamepassId == 0` (`MonetizationService.luau` + `MonetizationConfig.luau`):**
   - `productId == 0` and `gamepassId == 0` may **only** auto-grant when `RunService:IsStudio() == true` (and STILL after passing `CanUseMonetizationPower` so Studio testing mirrors live rules).
   - In non-Studio live servers (`RunService:IsStudio() == false`):
     - `PromptProduct` and `PromptGamepass` MUST both refuse to grant and display a clear amber setup toast (`"Item unavailable — Creator Product/Gamepass ID not configured yet"`).
     - `MonetizationConfig.FindProductById(0)` MUST continue returning `nil` so `ProcessReceipt` can never match a placeholder ID.
     - `MonetizationService.Init()` should emit a single `warn(...)` in non-Studio servers if any configured product/gamepass still has ID `0`.
5. **Active F2P Volts Cosmetic Shop Sink (`PlayerDataService.luau`, `CosmeticCatalog.luau`, `TableMatchController.luau`, `ClientController.client.luau`):**
   - Extend `PlayerProfile` backwards-compatibly with `UnlockedBeams = { PLASMA_RED = true }` (hydrated safely for existing `VoltageCircle_PlayerProfiles_v1` saves).
   - Implement server-authoritative `PlayerDataService.BuyOrEquipCosmetic(player, category, itemId)` (validating Volts balance, VIP free unlock for `SOLAR_VIP`, preventing double-spend, syncing `leaderstats`, and saving).
   - Wire `EquippedBeam` into `TableMatchController:AimTurretAtSeat` / `FireTurret` so a turret controller's equipped Beam Skin tints `arena.laserBeam.Color` (pure cosmetic prestige, zero damage/odds advantage).
   - **Gamepass Balance Review (`MonetizationConfig.luau:133-158`):** Existing Gamepasses (`VIP_HIGH_VOLTAGE` +1 Max Heart / 1.5x Volts / Solar Chair, `EXTRA_GADGET_SLOT` 5 slots + match-start shield, `POD_ODDS_TRACKER` live `%` HUD) are **approved as-is** because F2P players can break shields via `DUD`/multi-target play, steal gadgets via `STEAL_CLAW`, reflect bursts via `UNO_REFLECTOR`, and earn equal rank prestige via Volts. No damage-boosting Gamepass is permitted (**R-03**).

---

## 4. Mobile UI Clutter & Ergonomics Audit

### 4.1 Baseline Ergonomic Defects (`ClientController.client.luau`)
Inspection of `ClientController.client.luau` against compact phone viewports (`360×640` portrait / `640×360`–`932×430` landscape) identified **five concrete mobile UX failures**:

| Location in `ClientController.client.luau` | Baseline Measurement | Compact Phone Failure (`360–430px`) |
|---|---|---|
| `TopBar` (`L101-130`) | `roundChip(220) + statusChip(220) + camBtn(130) + passBtn(110) + gaps(24) = 704px` | Clips buttons off both screen edges on `360–430px` phones and leaves no room for a new `Cosmetics` button. |
| `LobbyDock` (`L148`) & `MatchDock` (`L176`) | Fixed `460px × 116px` and `560px × 210px` with zero `UIScale` | Overflows horizontal edges on `360–430px` phones; shrinks touch margins and blocks center table visibility on short landscape viewports (`360–430px` height). |
| `TauntBar` (`L243-253`) | Fixed `146px × 160px` at bottom-left (`UDim2.new(0, 12, 1, -180)`) | Directly overlaps the left wing of `MatchDock` (`560px` wide) on any viewport narrower than `~880px` (100% of phones and many tablets). |
| `SurvivalModal` (`L256`) & `PassModal` (`L286, 369-371`) | Both centered (`440px` wide) with independent `.Visible` toggles | Opening `PassModal` then triggering a `5s` `PANIC` or `8s` `REVIVE` leaves `PassModal` overlapping/fighting `SurvivalModal` during high-stakes countdowns (`AUD-10`). |
| Input Handling (`L373-381`) | Only `Enum.KeyCode.C` camera cycle | Zero PC turn hotkeys (`Charge`/`Lock`/`Gadgets`) and zero Xbox/PlayStation Gamepad bindings. |

### 4.2 Mandatory Mobile & Cross-Platform Ergonomics Rules (Enforced in Gate 3D)

1. **`<= 2` Primary Action Buttons on Charge Turn (`GL-UX-01`):**
   - During `CHARGE_TURN`, `actionRow` MUST contain **at most 2 primary buttons**:
     - `⚡ CHARGE (+1..10 GW)`
     - `🔒 LOCK IN (X GW)`
   - Both buttons must maintain generous thumb-friendly sizing (`>= 44px` effective height after scaling, clear visual separation, color-coded against the Overload Danger Meter).
   - Gadgets stay isolated in the compact secondary `gadgetRow`, and the OP Powers strip must remain visually subordinate (lower visual weight or collapsible toggle on tiny viewports) so new players never mis-tap a Robux prompt while trying to tap `CHARGE` or `LOCK IN`.
2. **Adaptive `UIScale` for Compact Phones (`360–430px`) (`GL-UX-02`):**
   - Attach a managed `UIScale` (or per-container responsive `UIScale`s) driven by `Workspace.CurrentCamera.ViewportSize` and updated on `GetPropertyChangedSignal("ViewportSize")`.
   - Compute scale from both width and height constraints (e.g., `scale = math.clamp(math.min(vp.X / 820, vp.Y / 540), 0.52, 1.0)` for docks/modals and a dedicated compact layout threshold when `vp.X <= 460` or `vp.Y <= 430`) so:
     - Every element in `TopBar` (including `Cosmetics` and `Passes`), `LobbyDock`, `MatchDock`, `SurvivalModal`, `PassModal`, and `CosmeticModal` fits inside the safe viewport with `>= 8px` inset margin.
     - `TauntBar` either collapses behind a compact `💬` toggle chip or docks cleanly above `MatchDock`/side edge on viewports `< 900px` wide so it **never** overlaps `MatchDock` or `SurvivalModal`.
3. **Strict Modal Mutual Exclusion (`GL-UX-03`):**
   - Implement a centralized modal visibility coordinator in `ClientController.client.luau`:
     - When `SurvivalPrompt` opens (`kind == "PANIC"` or `kind == "REVIVE"`): **immediately set `passModal.Visible = false` and `cosmeticModal.Visible = false`**, elevate `survivalModal.ZIndex` above standard docks, and ignore `passBtn`/`cosmeticBtn` clicks until `SurvivalPrompt` resolves or closes.
     - Opening `PassModal` automatically closes `CosmeticModal`; opening `CosmeticModal` automatically closes `PassModal`.
     - Transitioning to `LOBBY` (`inMatch == false`) automatically closes `survivalModal`.
4. **PC & Console Gamepad Bindings (`GL-UX-04`):**
   - Respect `gameProcessedEvent` on all `UserInputService.InputBegan` listeners (except `Escape` / `ButtonB` modal dismiss where appropriate).
   - **PC Keyboard Bindings:**
     - `C` — Cycle 4-mode Camera (`3RD PERSON` / `1ST PERSON` / `ACTION CAM` / `TOP-DOWN`)
     - `E` or `Space` — `CHARGE` (only during local player's `CHARGE_TURN` when no modal is blocking)
     - `Q` — `LOCK IN` (only during local player's `CHARGE_TURN` when no modal is blocking)
     - `1`–`5` — Trigger corresponding Gadget slot (during local player's `CHARGE_TURN` or valid `TURRET_AIM` gadgets)
     - `Escape` — Close `PassModal` / `CosmeticModal`
   - **Console Gamepad Bindings (Xbox / PlayStation):**
     - `Enum.KeyCode.ButtonX` — `CHARGE` (or `DRAIN_CORE` when explicitly prompted on `TURRET_AIM`)
     - `Enum.KeyCode.ButtonB` — `LOCK IN` (or close `PassModal`/`CosmeticModal` when open)
     - `Enum.KeyCode.ButtonY` — Cycle Camera Mode
     - `Enum.KeyCode.ButtonL1` / `Enum.KeyCode.ButtonR1` — Cycle / focus Gadgets or Turret Targets cleanly via `GuiService.SelectedObject`
     - Enable `Selectable = true` on interactive buttons and set clean `GuiService.SelectedObject` focus when `SurvivalModal`, `PassModal`, or `CosmeticModal` opens while `UserInputService.GamepadEnabled` is true.

---

## 5. 3-Arena / 18-Seat 60-FPS Server & Client Load Audit

### 5.1 Worst-Case Concurrency Envelope
- **Target Production Load:** `3` simultaneous Voltage Arenas × `6` seated contestants (`18` active R15 characters / bot rigs) + up to `12` lobby spectators on the Spectator Sky-Bridge (`~30` concurrent players per server instance).
- **Target Frame Budget:** Sustained **60 FPS** on mid-tier mobile devices (iPhone 12 / Snapdragon 7xx class) and desktop/console under simultaneous `OP_EMP_NUKE`, `CHAIN_SPARK`, `Future` lighting, and multi-arena combat.

### 5.2 Baseline Architecture Findings (`ArenaBuilder.luau`, `TableMatchController.luau`, `ClientController.client.luau`)
- **Lighting (`ArenaBuilder.luau:75-89, 198-214`):** Currently uses default lighting technology with **1** `PointLight` per arena (`ArenaSpotLamp`, `Range = 54`) and **0** seat lights — clean baseline, but Gate 3C's upgrade to `Enum.Technology.Future` + `Atmosphere` + `ColorCorrectionEffect` + `DepthOfFieldEffect` + Lobby Spectator Sky-Bridge will multiply per-light shadow costs unless capped strictly.
- **Part Count & Geometry (`ArenaBuilder.luau:148-348`):** Currently ~`40` primitive Parts per arena (`~120` parts for 3 arenas) + `~10` parts for lobby + `5` parts per Bot Rig (`BotBrain.luau:47-99`). Lightweight and mobile-safe — MUST NOT be bloated by high-poly meshes or unanchored physics debris (**R-04**).
- **VFX & Audio Lifecycle (`ClientController.client.luau:15-27`):** Currently `0` `ParticleEmitter`s exist; `playSfx` creates transient `Sound` instances in `SoundService` and removes them via `task.delay(2.5, ...)` instead of `Debris:AddItem`.
- **Match Teardown (`TableMatchController.luau:349-374`):** `ReturnPlayersToLobby()` destroys `botRig` and un-sits humans, but leaves `laserBeam`, seat billboards, shield domes, ring colors, `PlasmaCoreOrb`, and transient table state partially dependent on the next match's `SyncAllClients()` call rather than running a deterministic `ResetTable()`.

### 5.3 Mandatory 60-FPS Budgets & Resource Guardrails (Enforced in Gates 3B, 3C, 3D, 4)

| Subsystem | Hard Budget / Mandate | Enforcement Details |
|---|---|---|
| **Shadow-Casting Lights (`GL-PERF-01`)** | **`<= 1` shadow-casting light per arena** (`<= 3` across all 3 arenas) | Keep a single overhead `PointLight` or `SpotLight` (`Shadows = true`) per `VoltageArena_i` (`Range <= 56`). **NEVER** add per-seat `PointLight`s on the 18 chairs. Use `Enum.Material.Neon` emissive `ChairGlowRing` + `BloomEffect` for seat turn/bounty/shield readability. Set `CastShadow = false` on all purely decorative neon trim rings, `EnergyShieldDome`s, `PlasmaCoreOrb`, and `TurretEmitter`s. Lobby lighting uses at most `1` global/ambient fill (`Shadows = false` on auxiliary sign lights). |
| **Particle Emitters (`GL-PERF-02`)** | **100% pre-allocated pooled `ParticleEmitter`s triggered via `:Emit(n)`** | Create all `ParticleEmitter`s once during `ArenaBuilder.BuildWorld()` with `Enabled = false` (e.g., 1 core surge emitter on `PlasmaCoreOrb`, 1 zap/shield burst emitter per seat `targetAttach` = `7` emitters/arena, `21` total). Trigger bursts via `:Emit(12..30)` (`Lifetime <= NumberRange.new(0.25, 0.75)`). **Zero** `Instance.new("ParticleEmitter")` calls at runtime and zero always-on high-rate particle streams. |
| **Transient Audio (`GL-PERF-03`)** | **`Debris:AddItem(sound, duration)` on every transient `Sound`** | Centralize asset IDs and playback helpers in `SoundCatalog.luau` (Gate 3C). Every one-shot `Sound` created on Client (`SoundService`) or Server (spatial 3D attachment) MUST be registered with `Debris:AddItem(sound, lifetime)` (never orphaned or raw-delayed without Debris). Cap rapid burst sounds (e.g., EMP Nuke plays 1 unified chord/impact instead of 6 overlapping full-volume tracks). |
| **Geometry & Mesh Budget** | **`<= 90` Parts per arena; zero unanchored loose debris** | Keep procedural arenas, Lobby Spectator Sky-Bridge, and Overhead Status HUDs constructed from anchored primitive Parts (`CanCollide = false` on decorative trims and shield domes). No high-poly `MeshPart` chairs or physics-simulated fragments. |
| **Table Teardown (`GL-PERF-04`)** | **Full idempotent `ResetTable()` on match end / abort** | `TableMatchController:ResetTable()` MUST execute at the end of every match (and on early abort when all humans leave): destroy every `c.botRig` + sweep any stray `Bot_*` models under the arena, disable `arena.laserBeam` (`Enabled = false`, `Attachment1 = nil`), reset all 6 seats (`seat.Disabled = true`, `shieldDome.Transparency = 1`, default idle ring color, `"OPEN SEAT"` billboard), reset `PlasmaCoreOrb` color/size and arena overhead HUD to `OPEN`, clear `contestants`, `pods`, `pendingAction`, `pendingSurvival`, `spectatorPredictions`, and reset all OP power round/match counters. |
| **Network & `RenderStepped` Hygiene** | **Event-driven snapshots; zero allocations in `RenderStepped`** | `SyncAllClients()` fires on state transitions (never in a tight `Heartbeat` loop); `RenderStepped` in `ClientController.client.luau` performs only scalar math, `CFrame:Lerp`, FOV spring damping, and countdown bar resizing — zero `Instance.new` calls or table churn per frame. |

---

## 6. Rejected Ideas Table (Greenlight Governance Register)

Every proposal below was evaluated by the Greenlight Review Board during Gate 1 and **explicitly rejected** from `VOLTAGE CIRCLE v3.0 Gold Master`. No downstream department may implement these features; the Executive Producer will mirror this register into `docs/STUDIO_LOG.md`.

| ID | Rejected Studio Proposal | Risk Category | Reason for Rejection | Approved Safe Alternative |
|---|---|---|---|---|
| **R-01** | **Paid Random Gadget / Skin Crates (Lootboxes)** | **Roblox ToS & Regional Legal Compliance** | Paid randomized item drops trigger `PolicyService.ArePaidRandomItemsRestricted` bans in Belgium, the Netherlands, and youth accounts globally, violating our Zero-Lootbox Hard Invariant and forcing split regional storefronts. | **100% Deterministic Storefront:** Keep all 9 Developer Products and 3 Gamepasses deterministic, and wire the F2P **Volts Cosmetic Shop** (`CosmeticCatalog.luau`) where every Chair Skin (`0–2,500V`) and Beam Skin (`0–1,100V`) is purchased directly with earned Volts. |
| **R-02** | **Uncapped `OP_EMP_NUKE` Spam & Un-revivable Instant Kills** | **Severe P2W Churn & Dislike Bombing** | Allowing whales to fire multiple `OP_EMP_NUKE`s in a single round — while skipping the `8s` Defib Revive window (`AUD-01`) — deletes F2P agency, breaks the 21 GW mind-game, and drives immediate session rage-quits and thumbs-down ratings. | **Hard OP Caps + Universal `8s` Revive:** Enforce `MAX_EMP_NUKES_PER_ROUND = 1` (table-wide), `MAX_PERFECT_21_PER_MATCH = 2` (per player), `MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1`, pre-purchase eligibility checks, and mandatory `8s` Defib Revive prompts on every fatal EMP/ChainSpark/Tiebreaker hit. |
| **R-03** | **Permanent `+2X Damage` Gamepass** | **Core Balance / P2W Lockout** | Permanently doubling LIVE blast damage turns standard `3`-Heart F2P players into 1-to-2-hit fodder (`+1` from `DOUBLE_SURGE` = instant wipe through a round), destroying comeback tension and making free players feel mathematically unwinnable against payers. | **Skill-Amplifying Utility & Prestige Passes:** Retain existing balanced passes (`VIP_HIGH_VOLTAGE` +1 Heart / 1.5x Volts / Solar Chair, `EXTRA_GADGET_SLOT`, `POD_ODDS_TRACKER`) and keep `2X` bursts strictly situational & counterable via the F2P `OVERCHARGE_2X` gadget or `DRAIN_CORE` gamble. |
| **R-04** | **Per-Seat Dynamic `PointLight`s on All 18 Chairs + High-Poly Meshes** | **Mobile 60-FPS Frame Collapse & Thermal Throttling** | Adding 18 shadow/dynamic `PointLight`s under `Enum.Technology.Future` lighting plus high-triangle chair meshes across 3 visible arenas exceeds mid-tier mobile GPU fragment & shadow budgets, causing sub-30 FPS stutter during multi-arena EMP VFX. | **Single-Shadow Arena Lighting + Neon Bloom:** Cap every arena at `<= 1` shadow-casting overhead light (`<= 3` total), use `Enum.Material.Neon` emissive `ChairGlowRing`s + `BloomEffect` (`CastShadow = false`) on anchored low-part geometry, and pre-allocated pooled `:Emit()` particles. |
| **R-05** | **Paid Volts Wagering / Ante Pot Tables** | **Roblox ToS (Simulated Gambling Violation)** | Staking currency into a winner-take-all pot (even with earnable Volts, especially when Volts can also be obtained via `STARTER_PACK` or boosted via `SERVER_2X_VOLTS` / `VIP`) constitutes simulated gambling under Roblox Community Standards and risks immediate experience moderation/takedown. | **Zero-Stake Rewards & Free Spectator Predictions:** Award Volts exclusively through zero-risk gameplay faucets (`+15V`/round survived, `+35V`/elim, `+75V` Bounty bonus, `+120V`/win, `0`-cost `+25V` Spectator Predictions, and 7-Day Login Streaks). |
| **R-06** | **Robotic Instant `0.1s` Bot Turns** | **Game Feel, Readability & Clip-Value Degradation** | Near-instant `0.1s` bot turns (and current fixed `0.95s`/`1.0s` mechanical cadence in `TableMatchController.luau:955, 1080`) leave human players unable to read Charge decisions, gadget plays, or bluff tells — turning backfill matches into illegible text spam instead of tense mind-games. | **Humanized Personality-Driven Bot Pacing:** Give `BotBrain.luau` distinct AI archetypes (e.g., *Aggressive Charger*, *Calculated Tactician*, *Chaotic Gambler*) with humanized think delays (`0.8s–1.8s` variable pacing), modifier/bounty awareness, and expressive chat barks before locking or aiming. |

---

## 7. Gate 1 Handoff Directive

- **To Gate 2 / 3A (Systems Architecture + Economy & Monetization):** Enforce **GL-TOS-02**, **GL-MON-01** (constants), **GL-MON-03**, **GL-MON-04**, and **GL-MON-05** (backend).
- **To Gate 2 / 3B (Gameplay & AI Engineering):** Enforce **GL-MON-01** (table enforcement), **GL-MON-02**, **GL-MON-05** (beam color hook), **GL-PERF-04**, and **R-06** safe alternative (humanized `BotBrain` pacing).
- **To Gate 3C (Shader, VFX, Lighting & Audio):** Enforce **GL-PERF-01**, **GL-PERF-02**, and **GL-PERF-03** (`SoundCatalog.luau` + `Debris:AddItem`).
- **To Gate 3D & 5A (UI/UX & Game Feel):** Enforce **GL-UX-01**, **GL-UX-02**, **GL-UX-03**, **GL-UX-04**, and **GL-MON-05** (Volts Cosmetic Shop UI).
- **To Gate 4 (Security, Optimization & QA):** Verify every mandate above with automated checks in `tests/verify_roblox_project.py` and confirm zero regressions before Executive Producer `GREENLIT` sign-off at Gate 5.
