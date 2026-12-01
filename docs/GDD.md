# VOLTAGE CIRCLE — Game Design Document (`v3.0 Gold Master`)

**Project:** VOLTAGE CIRCLE (Roblox Multi-Table Reactor Survival Arena)  
**Document Owner:** Creative & Systems Design Team (Gate 1 Deliverable)  
**Target Platform:** Roblox Cross-Platform (Mobile Thumb-First, PC Keyboard/Mouse, Console/Gamepad)  
**Target Live Ops Scale:** `300+ CCU` High-Retention Social Arena  
**Compliance Standard:** 100% Roblox ToS Safe — Zero Gambling, Zero Firearms/Self-Harm, Zero Paid Random Lootboxes

---

## 1. Vision, Target Audience & Roblox ToS-Safe Identity

### 1.1 High-Concept Vision
**VOLTAGE CIRCLE** is a fast, clippable, sci-fi tabletop survival arena where **2 to 6 contestants** lock into electrified containment chairs around an automated **Tesla Plasma Turret**. Each round combines a **5-second-to-learn push-your-luck reactor charge (`0–21 GW`)** with high-tension **Plasma Pod mind-games**, tactical F2P gadget counterplay, escalating Round 2+ reactor anomalies, and dramatic comeback moments.

### 1.2 Target Audience & 300+ CCU Arena Architecture
- **Core Demographic:** Roblox social-competitive players (ages 10–22) who love bite-sized, high-stakes tabletop mind-games, viral betrayal clips, cosmetic flexing, and instant queue-to-action pacing.
- **Zero-Wait Liquidity (`300+ CCU` Foundation):**
  - **Multi-Table Server Capacity:** `3` live 6-seat arenas per server (`18` simultaneous seated contestants + Neon Social Lobby spectators), supporting `2P DUEL`, `4P CLASSIC`, and `6P CHAOS` modes.
  - **Dual-Layer Matchmaking:** Physical Neon Lobby Queue Pads + one-tap `⚡ PLAY NOW` auto-matchmaking (`8s` local countdown with instant R15 AI Bot backfill so nobody ever waits in a dead lobby), backed by cross-server `MemoryStoreService` + `TeleportService:ReserveServer` overflow merging.
  - **Match Length Target:** `3–5 minutes` per table (`4–7` snappy rounds), maximizing "just one more table" rematch velocity and session length.

### 1.3 Non-Negotiable Roblox ToS-Safe Identity
Every mechanic, string, visual asset, sound cue, and monetization offer adheres strictly to a futuristic sci-fi reactor theme:

| Forbidden Pattern (Hard Reject) | VOLTAGE CIRCLE Safe Sci-Fi Replacement |
|---|---|
| Playing cards, blackjack, suits, chips, casino tables | **Energy Cells (`1–10 GW`)**, **Super Cells (`21 GW`)**, **Reactor Charge Gauge (`0–21 GW`)**, **Octagonal Reactor Table** |
| Firearms, revolvers, bullets, Russian roulette, self-harm | **Automated Tesla Plasma Turret**, **LIVE / DUD Plasma Pods**, **Drain Core Coil Discharge**, **Heart Batteries (`❤️`)** |
| Real-money gambling, betting chips, paid random lootboxes | **Free Volts Currency (`V`)**, **0-Cost Spectator Predictions (`+25V`)**, **100% Deterministic Robux Powers & Cosmetics** |
| Alcohol, toxins, graphic gore | **Overload Sparks**, **Plasma Shields**, **Defib Revive Dome**, **Offline Chair Containment** |

---

## 2. Turn-1 5-Second Core Loop

A brand-new player must understand the entire game within **5 seconds of sitting down on Turn 1** with zero tutorial walls: *"Tap **CHARGE** to get closest to **21 GW** without going over — highest safe charge commands the **Tesla Turret**!"*

```mermaid
flowchart LR
    A["1. POD LOAD & DEAL<br/>4-6 Hidden LIVE/DUD Pods<br/>+2 Starter Cells (1 Hidden)<br/>+2 Random F2P Gadgets"] --> B["2. CHARGE TURN (14s)<br/>CHARGE (+1..10 GW / 4% Super 21)<br/>or LOCK IN + Max 2 Gadgets"]
    B -->|"> 21 GW"| C["OVERLOAD SURGE CHECK<br/>Turret locks on Overloader<br/>(5s Panic Window if human)"]
    C --> B
    B -->|"All Locked/Out"| D["3. SHOWDOWN REVEAL<br/>Reveal Base Cells<br/>Highest <= 21 GW wins Turret<br/>(Tiebreaker Spark on LIVE)"]
    D --> E["4. TURRET CONTROL (12s)<br/>ZAP RIVAL or DRAIN CORE<br/>(0.55s Anticipation Pause)"]
    E -->|"Drain = DUD"| E
    E -->|"Zap Resolved"| F["5. COWARD CHECK & PAYOUT<br/><16 GW w/ 3+ Alive = Surge Check<br/>+15V Survived · Next Round"]
    F -->|"Solo Human >= 2 Hearts"| G["OVERTIME BOSS<br/>WARDEN OVERSEER (2 Hearts)<br/>+150 Bonus Volts"]
```

### 2.1 Round Setup & Hidden Base Cell
- Each surviving contestant starts the round with **2 Energy Cells** drawn from the deterministic pool `{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10}` (`GameConfig.CELL_VALUES`):
  - **`cells[1]` (Hidden Base Cell):** Secret to the owner (rivals see `? + visible GW`). Revealed automatically at **Showdown**, upon hitting **Exact `21 GW`**, upon **Overloading (`>21 GW`)**, or to anyone running **`OP_XRAY_VISION`**.
  - **`cells[2]` (Public Cell):** Immediately visible on seat billboards and HUD, powering Turn-1 bluffing and reads.
- Each surviving contestant is granted **2 free random F2P Gadgets** at round start (capped at `4` inventory slots, or `5` with `Tactical Loadout Pass`).

### 2.2 Charge Turn Actions & Color-Coded Overload Risk Meter
On their turn (`TURN_TIME_SEC = 14s`; timeout auto-executes `LOCK`), the active contestant has two giant thumb-first actions (plus up to `2` gadgets):
- **`⚡ CHARGE (+1..10 GW)`:** Draws one Energy Cell. Has a **`4%` chance (`SUPER_CELL_CHANCE = 0.04`)** to pull a glowing **Super Cell** that instantly snaps the player's charge to an **exact `21 GW`** and auto-locks! (Tripled to **`12%`** during `SUPER_STORM`.)
- **`🔒 LOCK IN`:** Holds the current GW total and waits for Showdown.

To guarantee Turn-1 mathematical intuition on mobile and desktop without mental arithmetic, the HUD displays a live **Color-Coded Overload Risk Meter** computed via `riskPct = clamp(floor(((charge - 11) / 10) * 100), 0, 100)`:

| Charge Band | Meter Color | HUD Status Readout | Gameplay Implication |
|---|---|---|---|
| **`0 – 11 GW`** | **Green** (`RGB 20,60,34` / `134,239,172`) | `SAFE (0% OVERLOAD RISK)` | Impossible to exceed `21 GW` on the next charge (max cell is `+10 GW`). Always safe to press `CHARGE`. |
| **`12 – 16 GW`** | **Yellow** (`RGB 70,52,14` / `253,224,71`) | `RISKY (10%–50% OVERLOAD RISK)` | Entering push-your-luck territory. Locking below `16 GW` risks the **Coward Low-Power Surge Check** when `3+` survive! |
| **`17 – 20 GW`** | **Red** (`RGB 88,20,24` / `254,202,202`) | `DANGER! (60%–90% OVERLOAD RISK)` | Competitive Showdown zone; pushing further risks immediate Overload unless protected by a Shield or known `DUD` pod. |
| **`21 GW`** | **Cyan / Gold** (`RGB 22,78,99` / `186,230,253`) | `👑 PERFECT 21 GW — LOCKED!` | Auto-locks immediately; guarantees a share of the top Showdown score. |

### 2.3 Overload Surge Check (`> 21 GW`)
- Exceeding `21 GW` immediately flags `overloaded = true` and enters `OVERLOAD_ZAP`.
- The Tesla Turret locks onto the overloaded player and discharges the top Plasma Pod (`isDrainCore = true`, so Reflector cannot redirect self-overload).
- Unshielded human players receive the **5s Panic Survival Window** (`PANIC_TITAN_SHIELD` only; reflect disabled on self-overload) before the pod fires.
- If the pod is **`LIVE`**, the overloader suffers surge damage (respecting Shields and 8s Defib Revive on fatal hit). If **`DUD`**, they dodge damage with a dramatic click — but remain excluded from winning Turret Control this round.

### 2.4 Showdown, Tiebreakers & Coward Low-Power Surge Check
- **Showdown:** All hidden Base Cells reveal simultaneously. Among surviving contestants who are `locked`, not `overloaded`, and not `clamped`, the highest total `<= 21 GW` claims **Turret Control** (`TURRET_AIM_TIME_SEC = 12s`).
- **Tiebreaker Voltage Spark:** When multiple contenders tie for the highest GW, one random tied contender wins Turret Control. If the next pod in the rack is **`LIVE`**, every unshielded losing tied contender takes a **`-1 Heart` Tiebreaker Voltage Spark** (in `v3.0`, strictly honoring the **8s human Defib Revive** prompt and elimination/Bounty payouts if fatal).
- **Coward Low-Power Surge Check (`COWARD_CHARGE_THRESHOLD = 16`):**
  - **Anti-Stall Rule:** If **`3+` survivors** remain after the Turret Controller fires at a rival (once per round via `cowardCheckUsed`), the server checks for any non-controller, non-targeted locked survivor hiding strictly below **`16 GW`**.
  - The lowest-GW offender immediately undergoes an involuntary **Low-Power Surge Check** from the Tesla Turret (`isDrainCore = true`), preventing passive "lock at 12 GW and hide" turtling in 4P/6P tables!

---

## 3. Plasma Pod Mind-Games, Drain Core, Modifiers & Overtime Boss

### 3.1 Hidden LIVE / DUD Plasma Pod Rack
- Each rack contains **`4 to 6` Plasma Pods** (`liveCount` randomized between `max(1, floor(count / 3))` and `count - 1`), Fisher-Yates shuffled server-side.
- The top HUD broadcasts the remaining counts (`🔴 X LIVE · 🔵 Y DUD`) unless masked by `BLACKOUT_CORE`.
- Whenever the rack hits `0` pods, it auto-reloads mid-round, clears all prior `SCANNER` `knownPod` reads, and broadcasts a Core Reload pulse.

### 3.2 `ZAP RIVAL` vs `DRAIN CORE` (High-Risk Mind-Game)
The Turret Controller (`turretControllerId`) receives a fresh `2`-gadget turn allowance and chooses between two tactical plays:

| Action | Mechanics & Outcome | Strategic Role |
|---|---|---|
| **`🎯 ZAP RIVAL`** | Aims turret at a living rival. Resolves top pod after **0.55s anticipation pause** (or 5s Panic Window if unshielded 1-Heart human).<br>• **LIVE:** Deals `1 + (2X Coil: +1) + (Drain Bonus: +1) + (DOUBLE_SURGE: +1)` Hearts damage.<br>• **DUD:** Harmless click; Turret Control ends. | Primary elimination play, Bounty collection, and breaking rival Energy Shields. |
| **`🔋 DRAIN CORE`** *(1x per round)* | Controller aims the turret at **themselves** to discharge the top pod.<br>• **DUD (Jackpot):** Zero damage! Controller **keeps Turret Control for an extra shot** AND charges **`+1 Bonus Damage`** (`turretBonusDmg += 1`) onto their next LIVE blast!<br>• **LIVE (Coil Feedback):** Controller takes **`-1 Heart`** coil feedback (scales with active `DOUBLE_SURGE` / `2X` stacks unless Shielded; honors human Panic/Revive windows) and immediately loses Turret Control. | Signature mind-game! Turning a `SCANNER`-verified `DUD` (or a high-DUD rack) into an empowered **2–4 Heart lethal follow-up**, or bluffing opponents with high-stakes risk. |

*Note on `v3.0` Drain Core Clarity:* When a controller chains `OVERCHARGE_2X` with a failed `LIVE` Drain Core, feedback damage and shield consumption are clearly telegraphed via dedicated coil-feedback VFX/toast so there are zero silent edge cases.

### 3.3 Round 2+ Escalating Reactor Modifiers
**Round 1** is always **`STANDARD CORE`** to guarantee a pure Turn-1 onboarding experience. Starting **Round 2+**, each round rolls a dramatic Reactor Modifier (`GameConfig.MODIFIER_ORDER`) announced with colored banners and core lighting shifts:

| Modifier ID | Display Name | Exact Rule Change | Meta Shift & Counterplay |
|---|---|---|---|
| `STANDARD` | **STANDARD CORE** | Classic rules: closest to `21 GW` commands the Tesla Turret. | Baseline mind-game breathing room. |
| `DOUBLE_SURGE` | **DOUBLE SURGE** | Every `LIVE` plasma blast deals **`+1` extra Heart damage** (base `2` Hearts, up to `4` with `2X` + Drain!). | Makes `ENERGY_SHIELD` and `UNO_REFLECTOR` S-tier; punishes reckless overloads heavily. |
| `CHAIN_SPARK` | **CHAIN SPARK** | Every `LIVE` blast has a **`35%` chance** to arc **`-1 Heart` splash** to a random unshielded surviving neighbor. *(v3.0: fatal splash always honors 8s human Defib Revive & Bounty payout.)* | Keeps the whole table on edge even when you aren't the primary target; boosts passive Shield value. |
| `SUPER_STORM` | **SUPER CELL STORM** | **`3X` chance (`12%`)** to draw an instant `21 GW` Super Cell on every Charge. | Encourages bold `12–17 GW` pushes and creates wild `21 GW` Tiebreaker clashes. |
| `BLACKOUT_CORE` | **BLACKOUT CORE** | `LIVE` / `DUD` counts are hidden (`??`) on HUD and Pod Odds Tracker unless `OP_XRAY_VISION` is active. | Skyrockets tactical value of `SCANNER`, `EJECT_POD`, and `POLARITY_FLIP` deduction. |

### 3.4 Overtime Boss Showdown (`WARDEN OVERSEER`) — `v3.0` Climax
To turn dominant victories into unforgettable, stream-worthy boss climaxes (closing `AUD-05`):
- **Trigger Condition:** At the end of a regular match loop, if **exactly 1 survivor** remains, that survivor is a **human player**, they have **`>= 2 Hearts`**, and `overtimeTriggered == false`, the arena alarms sound and **`overtimeTriggered = true`** activates!
- **Boss Entry:** **`WARDEN OVERSEER [BOSS]`** materializes in the opposite containment chair (`seatIndex` across the table) with a distinct crimson-gold visor/ring rig, **`2 Hearts`** (`maxHearts = 2`), custom boss barks, and high-IQ `CALCULATOR`/`DAREDEVIL` hybrid AI.
- **Showdown Rules:** Standard Charge + Turret rounds immediately resume in a 1v1 duel against the Warden (retaining the player's current Hearts, Shields, and Gadgets, with Round Modifiers active). The human player's **8s Defib Revive** (if not yet used this match) remains valid.
- **Rewards & Stakes:**
  - **Defeat WARDEN OVERSEER:** Awards **`+150 Bonus Volts`** (`OVERTIME_BOSS_BONUS_VOLTS`) **on top of** the standard `+120V` Victory payout (`+270V` base, scaling up to `+810V` with VIP + Server 2X Boost!), full Win + Win Streak credit, and a gold server-visible victory celebration toast!
  - **Fall to WARDEN OVERSEER:** Player keeps all per-round survival (`+15V`) and elimination (`+35V` / `+75V` Bounty) Volts already banked during the match, while the Overseer reclaims the Voltage Circle (streak resets).

---

## 4. F2P Gadget Counterplay Matrix

Every alive contestant earns **2 random gadgets per round** for free (inventory cap: `4`, or `5` with `EXTRA_GADGET_SLOT`), and may activate up to **`MAX_GADGETS_PER_TURN = 2`** gadgets during their Charge Turn and again during Turret Control. Duplicate non-stackable self-buffs (`ENERGY_SHIELD`, `OVERCHARGE_2X`, `UNO_REFLECTOR`) and self-targeting (`targetId == actor.id` on `SHOCK_CLAMPS` / `STEAL_CLAW`) are rejected server-side.

| Gadget ID & Label | Usable Phase | Target | Exact Tactical Effect | Hard Counters | Premier Synergies |
|---|---|---|---|---|---|
| **`SCANNER`**<br>*X-Ray Scanner* (`🔍 SCAN`) | Charge & Turret | Self (Private) | Privately reveals whether `pods[1]` (top pod) is `LIVE` or `DUD` to the caster only. | `POLARITY_FLIP` or `EJECT_POD` used by a later rival clears/invalidates reads. | **`SCANNER -> DRAIN_CORE`** (guaranteed extra shot + `+1 DMG` on `DUD`), or **`SCANNER -> POLARITY_FLIP`** to force exact polarity. |
| **`POLARITY_FLIP`**<br>*Polarity Inverter* (`🔄 FLIP`) | Charge & Turret | Top Pod | Inverts `pods[1]` (`LIVE <-> DUD`). Clears all rivals' `knownPod`; updates caster's `knownPod` if they already scanned it. | `EJECT_POD` discards the flipped pod; `ENERGY_SHIELD` ignores polarity. | **`SCANNER (sees DUD) -> FLIP -> OVERCHARGE_2X -> ZAP`** guarantees a 2–3 Heart sniper kill! |
| **`OVERCHARGE_2X`**<br>*2X Voltage Coil* (`⚡ 2X ZAP`) | Charge & Turret | Self Buff | Arms `+1` bonus Heart damage on the caster's next `LIVE` turret blast (consumed on next shot, `LIVE` or `DUD`). | `ENERGY_SHIELD` blocks 100% of 2X damage; `UNO_REFLECTOR` bounces the boosted blast right back at the caster! | Stack with `DRAIN_CORE` (`+1`) and `DOUBLE_SURGE` (`+1`) for an instant **4-Heart VIP one-shot**! |
| **`EJECT_POD`**<br>*Pod Ejector* (`💨 EJECT`) | Charge & Turret | Top Pod | Vents `pods[1]` harmlessly out of the turret, publicly announcing whether it was `LIVE` or `DUD`, and wipes everyone's `knownPod`. | None directly (instant resolution); triggers reload if rack empties. | Eject a scanned `LIVE` pod before risking a `17+ GW` Charge, or vent a `DUD` during Turret Control to raise `LIVE` odds before firing. |
| **`SHOCK_CLAMPS`**<br>*Shock Clamps* (`⛓ CLAMP`) | **Charge Only** | Living Rival *(non-self, non-overloaded)* | Clamps a rival's chair: skips their Charge Turn and **locks them out of winning Turret Control** this round. | `STEAL_CLAW` (taking clamps before use); target hitting `21 GW` before their turn isn't helped once clamped. | Clamp the highest-visible-GW threat (`? + 9 GW`) to secure uncontested Turret Control with a safe `17 GW` lock. |
| **`ENERGY_SHIELD`**<br>*Energy Shield* (`🛡 SHIELD`) | Charge & Turret | Self Buff | Deploys a 3D translucent ForceField dome blocking **100%** of the next `LIVE` surge (including `2X`, `DOUBLE_SURGE`, `EMP_NUKE`, and `CHAIN_SPARK` splash). | Multi-hit pressure (`DRAIN_CORE` extra shot or `EMP_NUKE` strips shield before main turret shot); `STEAL_CLAW` before deployment. | Pop during `DOUBLE_SURGE` or before making a reckless `18 GW` Charge push for zero-risk Overload protection. |
| **`UNO_REFLECTOR`**<br>*Uno Reflector* (`🧲 REFLECT`) | Charge & Turret | Self Buff | Next time a rival targets you with `ZAP RIVAL`, the beam visibly snaps **180° back onto the shooter** (applies shooter's `2X` & `Drain` bonuses against them!). | Ignored by self-inflicted Overloads, Drain Core, Coward Checks, `EMP_NUKE`, and `CHAIN_SPARK` splash; shooter can fire at another rival instead. | Ultimate deterrent against an enemy wielding `OVERCHARGE_2X` or `OP_PERFECT_21`. |
| **`STEAL_CLAW`**<br>*Magnet Claw* (`🦾 STEAL`) | Charge & Turret | Living Rival *(non-self, >=1 gadget)* | Snatches 1 random gadget straight off a rival's tray into yours (respects `4`/`5` slot cap). | Spending defensive gadgets early so your tray stays lean. | Steal on Turn 1 to strip a rival's combo pieces and chain into a 2-gadget tempo swing! |

---

## 5. AI Personalities & Natural Pacing (`BotBrain.luau`)

R15-proportioned AI bots (`VoltViper`, `CyberSora`, `NeonMarek`, `TeslaVega`, `ArcKain`, `PulseNyx`, `SparkZero`, `OmegaBot`) ensure **zero-wait matchmaking** and genuinely fun, human-feeling tables rather than robotic dummy targets.

### 5.1 Three Bot Archetypes
Each spawned bot seat is deterministically or randomly assigned one of **3 distinct behavioral personalities** (plus the `WARDEN OVERSEER` boss profile in Overtime):

| Archetype | Playstyle Identity | Charge Threshold & Risk Tolerance | Gadget Priorities | Turret & Target Selection |
|---|---|---|---|---|
| **`CALCULATOR`** | Disciplined tactician who plays the math. | Safe base risk cutoff (`~0.42`, pushes to `16 GW` to dodge Coward Check when `3+` alive). Rarely pushes `>= 18 GW` without Shield or known `DUD`. | `SCANNER` -> `ENERGY_SHIELD` (when `<=2` Hearts or `liveProb >= 0.40`) -> `OVERCHARGE_2X` (only if `knownPod == "LIVE"` or `liveProb >= 0.65`) -> `POLARITY_FLIP` (to fix known `DUD`). | Drains Core strictly on `knownPod == "DUD"` or `dudProb >= 0.65`. Never knowingly fires into `UNO_REFLECTOR`; prioritizes lowest-Heart unshielded rivals and `+75V` Bounties. |
| **`DAREDEVIL`** | High-voltage adrenaline junkie who forces big clips. | Aggressive base risk cutoff (`~0.58`), happily pushes `17–19 GW` to seize Turret Control and loves chasing `21 GW`. | `OVERCHARGE_2X` (arms eagerly even at `50%` odds) -> `UNO_REFLECTOR` -> `STEAL_CLAW` -> `ENERGY_SHIELD` (only at `1` Heart). | Attempts bold `DRAIN_CORE` plays whenever `dudProb >= 0.50`! Heavily weights **`bountyActive`** targets and low-Heart executions; uses aggressive taunt barks. |
| **`TRICKSTER`** | Chaos specialist focused on disruption and table mind-games. | Moderate risk cutoff (`~0.48`), unpredictable lock points to mask its hidden Base Cell. | `SHOCK_CLAMPS` (targets highest visible GW) -> `STEAL_CLAW` -> `UNO_REFLECTOR` -> `POLARITY_FLIP` / `EJECT_POD` (loves scrambling scanned pods!). | Uses `EJECT_POD` / `POLARITY_FLIP` during `TURRET_AIM` to weaponize pod uncertainty; targets gadget-rich or leading rivals to keep tables close. |

### 5.2 Natural Human-Like Pacing & Modifier Awareness
- **Variable Think Delays (`0.75s – 1.55s`):** Replaces `v2.0`'s robotic fixed `0.95s`/`1.0s` waits with organic randomized delays:
  - Routine low-charge decisions (`<= 11 GW`): **`0.75s – 1.05s`** (snappy tempo).
  - High-tension decisions (`15–20 GW` Charge dilemma, Turret targeting, or Drain Core gamble): **`1.05s – 1.55s`** (creates readable dramatic hesitation!).
- **Modifier & Bounty Awareness:**
  - **`DOUBLE_SURGE`:** All archetypes raise `ENERGY_SHIELD` priority (`+25%`) and lower suicidal overload risk when unshielded; `CALCULATOR` actively hunts 2-Heart rivals for clean eliminations.
  - **`SUPER_STORM`:** Bots increase Charge push bias between `12–16 GW` to exploit the `12%` Super Cell rate.
  - **`BLACKOUT_CORE`:** Bots treat hidden `liveProb` as neutral `0.50`, elevate `SCANNER` to #1 priority, and `TRICKSTER` values `EJECT_POD` to force public pod reveals.
  - **`CHAIN_SPARK`:** Unshielded bots at `1` Heart prioritize `ENERGY_SHIELD` even when they expect another rival to be targeted.
  - **Bounty Hunter Logic:** Active `bountyActive` targets receive explicit target-scoring priority (`+4` to `+6` weight), ensuring Bounty tokens create authentic table dogpiles even in mixed human/bot lobbies!

---

## 6. Economy, Volts Sinks & 7-Day Retention Hooks

### 6.1 Free-to-Play Volts Faucets & Multipliers
New accounts launch with **`150 Volts`** and **`1 Free Revive Ticket`** (persisted in `VoltageCircle_PlayerProfiles_v1` alongside `Wins`, `WinStreak`, `BestStreak`, `DailyStreak`, `UnlockedChairs`, and `UnlockedBeams`).

| Faucet Source | Base Volts | Notes & Retention Purpose |
|---|---:|---|
| **Survive a Round** | `+15 V` | Guaranteed drip every round so every match advances cosmetic goals. |
| **Eliminate a Rival** | `+35 V` | Rewards offensive turret control and smart gadget lethal combos. |
| **Claim a Bounty Target** | `+75 V` | Stacks on top of `+35V` elimination (`+110V` total) for high-drama dogpiles. |
| **Win the Table** | `+120 V` | Core victory payout + increments `Wins` & `WinStreak` `leaderstats`. |
| **Defeat Overtime Boss (`WARDEN OVERSEER`)** | `+150 V` | Stacks on top of Victory (`+270V` base!) for clearing the 2-Heart Boss showdown. |
| **Free Spectator Prediction (0 Cost)** | `+25 V` | Eliminated players predict the round's Turret Controller for free — converts dead downtime into active engagement! |
| **Multipliers** | `1.5x` / `2.0x` | `VIP_HIGH_VOLTAGE` (`1.5x`) stacks multiplicatively with `SERVER_2X_VOLTS` (`2.0x`) for up to **`3.0x` Volts**! |

### 6.2 7-Day Login Streak Ladder
Server tracks UTC day (`math.floor(os.time() / 86400)`). Consecutive daily logins climb a 7-day curve (`GameConfig.DAILY_LOGIN_VOLTS`) totaling **`2,725 Volts`** plus a high-value **Day-7 Free Revive Ticket**:

| Day 1 | Day 2 | Day 3 | Day 4 | Day 5 | Day 6 | Day 7 (Jackpot) |
|---:|---:|---:|---:|---:|---:|---:|
| `100 V` | `150 V` | `225 V` | `300 V` | `400 V` | `550 V` | **`1,000 V` + `1🎟 Free Revive Ticket`** |

### 6.3 Deterministic Volts Cosmetics Shop Sinks (`CosmeticCatalog.luau`)
In `v3.0`, every cosmetic is **100% deterministic**, purchasable directly with free earned Volts via the in-game Cosmetics Shop UI, persisted in DataStore, and rendered live in 3D on the player's Containment Chair and Tesla Laser Beam!

#### Chair Skins (`5` Skins — Total Sink: `4,800 V`, or `2,300 V` for VIP)
| Skin ID | Display Name | Volts Cost | Visual Signature (Ring / Frame) | Unlock Pacing Target |
|---|---|---:|---|---|
| `CYBER_BLUE` | **Cyber Blue** | `0 V` | Cyan Ring / Dark Slate Frame | Default Starter |
| `MOLTEN_CORE` | **Molten Core** | `450 V` | Magma Orange Ring / Ember Frame | Session 1–2 (or instant via Starter Pack) |
| `EMERALD_MATRIX` | **Emerald Matrix** | `650 V` | Neon Green Ring / Matrix Frame | Day 2–3 Active Play |
| `VOID_MONARCH` | **Void Monarch** | `1,200 V` | Royal Violet Ring / Obsidian Frame | Day 4–5 Prestige Goal |
| `SOLAR_VIP` | **Solar VIP Throne** | `2,500 V` *(Free w/ VIP)* | Blazing Gold Ring / Gilded Frame | Week-2 Aspirational Crown (or VIP Instant) |

#### Laser Beam Skins (`4` Skins — Total Sink: `2,050 V`)
| Skin ID | Display Name | Volts Cost | Turret `laserBeam.Color` | Unlock Pacing Target |
|---|---|---:|---|---|
| `PLASMA_RED` | **Plasma Crimson** | `0 V` | Crimson (`RGB 239,68,68`) | Default Starter |
| `ARC_CYAN` | **Tesla Arc Cyan** | `350 V` | Electric Cyan (`RGB 56,189,248`) | **First Cosmetic Unlock (Session 1!)** |
| `VENOM_GREEN` | **Bio-Surge Green** | `600 V` | Toxic Emerald (`RGB 34,197,94`) | Day 2–3 Flex |
| `GOLD_OVERDRIVE` | **Solar Overdrive** | `1,100 V` | Solar Gold (`RGB 250,204,21`) | Day 4–6 Prestige Beam |

### 6.4 Win-Milestone Rank Tiers (Prestige Progression)
Automatically derived from lifetime `Wins` (`CosmeticCatalog.GetRankForWins`) and displayed as status badges:

| Lifetime Wins | Rank Title | Badge Color |
|---:|---|---|
| `0+` | **SPARK** | Slate (`RGB 148,163,184`) |
| `3+` | **VOLT RUNNER** | Cyan (`RGB 56,189,248`) |
| `10+` | **SURGE MASTER** | Emerald (`RGB 34,197,94`) |
| `25+` | **TESLA TITAN** | Violet (`RGB 168,85,247`) |
| `50+` | **OVERLORD** | Solar Gold (`RGB 250,204,21`) |

---

## 7. Fair Deterministic Robux Monetization & Anti-Churn Caps

### 7.1 Revenue Philosophy: High Impulse Conversion, Zero P2W Churn
Every paid item is **100% deterministic** (zero randomized lootboxes; `PolicyService` verified on join). To maximize ARPPU **without** alienating free-to-play players (the lifeblood of 300+ CCU lobbies), `v3.0` enforces **server-authoritative pre-purchase eligibility checks (`CanUseMonetizationPower`)** and **hard anti-churn caps**. If a match finishes mid-purchase receipt, `ProcessReceipt` automatically credits **`robuxPrice * 10` Volts + `1 Free Revive Ticket`** so no buyer ever loses value.

### 7.2 Impulse Survival Windows (High-Tension Clutch Prompts)
| Product Key | Robux | Window | Trigger & Exact Effect | Fairness Guard |
|---|---:|---:|---|---|
| **`EMERGENCY_REVIVE`** | `39 R$` *(or `1🎟` Ticket)* | **`8s`** | Triggers when a human drops to `0 Hearts`. Revives with **`2 Hearts` + active `Energy Shield`** for immediate revenge! | **Max 1 revive per player per match** (`revivedOnce`). Always honored on fatal Turret, EMP, Chain Spark, and Tiebreaker hits. |
| **`PANIC_TITAN_SHIELD`** | `25 R$` | **`5s`** | Triggers when an unshielded human is targeted at `1 Heart` or `Overloaded`. Deploys instant shield blocking 100% of the surge. | Consumed on this single blast; does not prevent future rounds' counterplay. |
| **`PANIC_UNO_REFLECT`** | `49 R$` | **`5s`** | Triggers alongside Titan Shield when targeted by a rival (`canReflect == true`, disabled on self-overload/drain). Bounces the lethal blast **180° back** at the attacker! | High price (`49 R$`) reserves this for rare, viral comeback clips; attacker's own shield still blocks bounced beam. |

### 7.3 Strictly Capped OP Powers (`v3.0` Anti-Churn Policy)
| Product Key | Robux | Exact Effect | Hard `v3.0` Anti-Churn Cap |
|---|---:|---|---|
| **`OP_PERFECT_21`** | `35 R$` | Instantly sets Reactor Charge to exact **`21 GW`**, locks in, and arms a **`2X Voltage Coil`**. | **`MAX_PERFECT_21_PER_MATCH = 2`** per player (and counts toward 1 OP/round cap). |
| **`OP_XRAY_VISION`** | `29 R$` | Reveals the next **`3` Plasma Pods** (`LIVE`/`DUD`) AND reveals every rival's hidden Base Cell for this round. | Counts toward **`MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1`**. |
| **`OP_EMP_NUKE`** | `99 R$` | Unleashes an orbital lightning storm dealing **`-1 Heart`** to every unshielded rival at the table (strips active shields cleanly). | **`MAX_EMP_NUKES_PER_ROUND = 1`** **across the entire table** (prevents whale nuke-chaining!). |

**Universal Anti-Churn Guarantees (Fixes `AUD-01` & `AUD-03`):**
1. **`MAX_EMP_NUKES_PER_ROUND = 1` (Table-Wide):** Once any player fires an Orbital EMP Nuke in a round, the server locks EMP purchases for that table until the next round starts.
2. **`MAX_PERFECT_21_PER_MATCH = 2` (Per Player):** Ensures paying players still engage with the core `0–21 GW` skill loop throughout a match.
3. **`MAX_OP_POWERS_PER_ROUND_PER_PLAYER = 1` (Per Player / Round):** Prevents stacking `OP_PERFECT_21` + `OP_XRAY_VISION` + `OP_EMP_NUKE` in a single turn.
4. **Zero-Bypass Defib Guarantee:** Fatal hits from **`OP_EMP_NUKE`**, **`CHAIN_SPARK` splash**, and **Tiebreaker Voltage Sparks** MUST NEVER skip a living human's **8-second Defib Revive** window (when `not revivedOnce`) and MUST properly credit elimination Volts & `+75V` Bounty claims.

### 7.4 Social Boosts, Starter Bundle & Permanent Gamepasses
| Key | Type | Robux | Deterministic Value Proposition |
|---|---|---:|---|
| **`REVENGE_BOUNTY`** | Dev Product | `19 R$` | Paints a crimson **`+75 Bonus Volts`** Bounty marker on the healthiest rival (usable by active players AND eliminated spectators for social revenge!). |
| **`SERVER_2X_VOLTS`** | Dev Product | `45 R$` | Activates a **15-minute (`900s`) Server-Wide `2X` Volts Party Boost** for every player in the server with a celebratory buyer shoutout banner (drives massive server goodwill & retention). |
| **`STARTER_PACK`** | Dev Product | `79 R$` | Instant **`+2 Free Revive Tickets`**, **`+1,000 Volts`**, and **`Molten Core` Chair Skin** (unlock + auto-equip). Best-value onboarding anchor. |
| **`VIP_HIGH_VOLTAGE`** | Gamepass | `299 R$` | **`+1 Max Heart` (`4 Hearts`)**, free **`Solar VIP Throne`** Chair Skin, `[VIP]` prestige badge, and **`1.5x` Volts** on all earnings. |
| **`EXTRA_GADGET_SLOT`** | Gamepass | `199 R$` | **`5` Gadget Slots** (up from `4`) + start every match with a free active **`Energy Shield`**. |
| **`POD_ODDS_TRACKER`** | Gamepass | `149 R$` | Displays live **`(% LIVE)`** pod probability right inside the top HUD chip (respects `BLACKOUT_CORE` secrecy unless X-Ray is active). |

---

## 8. Sensory Direction, Camera Feel & Cross-Platform UX

### 8.1 Lighting, Atmosphere & Environmental Storytelling (`ArenaBuilder.luau`)
- **Future Lighting Pipeline:** `Lighting.Technology = Enum.Technology.Future`, nocturnal deep-blue cyber ambient (`ClockTime = 0`), calibrated `BloomEffect` (crisp neon halos without UI washout), volumetric `Atmosphere` (clean arena depth separation across the 3 tables), `ColorCorrectionEffect` (punchy contrast with brief crimson tint spikes on `EMP_NUKE` / `OVERLOAD`), and subtle `DepthOfFieldEffect`.
- **GW-Reactive `PlasmaCoreOrb`:** The central turret core orb continuously reflects the active contestant's Charge level and Round Modifier:
  - `<= 11 GW`: Steady Electric Cyan pulse.
  - `12 – 16 GW`: Warming Amber surge pulse.
  - `17 – 20 GW`: Rapid Crimson danger throb.
  - `21 GW` / `OVERLOAD`: High-intensity Blazing Gold / White-Red strobe burst.
- **Pooled `ParticleEmitter` Rigs (Zero Runtime Allocation):** Pre-mounted emitters on each `SeatRig` (electric arc burst on `LIVE_ZAP`, hex-shard burst on `SHIELD_BLOCK`, rising emerald pillar on `REVIVE`, smoke/sparks on `OVERLOAD`) and `TurretPivot` (`CORE_RELOAD`, `EMP_NUKE` ring), triggered purely via `:Emit(count)` to guarantee locked `60 FPS` across 3 simultaneous 6-seat arenas on mobile devices.
- **Social Hub & Spectator Sightlines:**
  - **Live Arena Overhead Status HUD:** Large readable signage above Arenas 1–3 showing live state (`ARENA 1 · R3 [DOUBLE SURGE] · 4 ALIVE` or `OPEN TABLE`) so lobby players feel the energy of an active arena floor.
  - **Lobby Spectator Sky-Bridge:** Elevated glass-and-neon catwalk overlooking the 3 Voltage Arenas, encouraging lobby socialization and spectatorship between matches.
  - **Cosmetic Beam Flex:** Every turret shot dynamically paints `arena.laserBeam.Color` with the Turret Controller's equipped Beam Skin (`PLASMA_RED`, `ARC_CYAN`, `VENOM_GREEN`, `GOLD_OVERDRIVE`).

### 8.2 Spatial Audio Architecture (`SoundCatalog.luau`)
All audio routes through a centralized `ReplicatedStorage/Shared/SoundCatalog.luau` using verified Roblox-native sound assets (zero broken third-party IDs) with **3D spatial attenuation** (`RollOffMinDistance = 12`, `RollOffMaxDistance = 58`) mounted on turret/seat anchors so Arena 1 never bleeds into Arena 3, paired with crisp 2D UI feedback for local actions:

| Cue Key | Trigger Event | Sonic Profile & Pitch Mapping |
|---|---|---|
| `CHARGE_CELL` | Player taps `CHARGE` | Rising synth ping (`PlaybackSpeed` scales linearly `0.85 -> 1.60` as charge approaches `21 GW`). |
| `SUPER_CELL` | `21 GW` Super Cell / Perfect 21 | Bright harmonic chime chord + triumphant power-up sweep. |
| `LOCK_IN` | Player taps `LOCK IN` | Heavy mechanical breaker clunk. |
| `TURRET_ANTICIPATION` | `0.55s` pre-shot pause | Rising capacitor whine building unbearable breath-holding tension. |
| `LIVE_ZAP` | `LIVE` Pod Discharge | Punchy high-voltage crack + sub-bass thump. |
| `DUD_CLICK` | `DUD` Pod Discharge | Crisp hollow relay click (instant comic/tension relief). |
| `SHIELD_BLOCK` / `REFLECT_BOUNCE` | Dome Absorb / 180° Reflect | Resonant crystalline deflection / metallic Doppler zing. |
| `EMP_NUKE` / `BOSS_SIREN` | Orbital EMP / Warden Overseer | Deep thunderous EMP shockwave / dual-tone reactor klaxon. |
| `DEFIB_REVIVE` | Emergency Revive / Free Ticket | Defibrillator charge whine into crisp emerald reboot chime. |

### 8.3 Camera Choreography, `0.55s` Anticipation Pause & Hit-Stop
- **4 Player-Toggleable Modes** (`C` / HUD button / Gamepad `ButtonY`): `3RD PERSON` (default tactical shoulder), `1ST PERSON` (seated immersive POV), `ACTION CAM` (cinematic slow orbit), `TOP-DOWN` (full 6-seat strategic read).
- **Automated Camera Focus Cuts:**
  - During `TURRET_AIM`, camera smoothly biases toward the Turret Controller and tracks the rotating barrel onto the aimed seat.
  - When `UNO_REFLECTOR` triggers, camera performs a rapid **180° whip-pan** onto the shocked original shooter!
- **`0.55s` Anticipation Pause & FOV Tighten:** Right after targeting (and after any Panic Survival prompt resolves), the server holds for **`0.55s`** (`ANTICIPATION_PAUSE_SEC = 0.55`) while the turret emitter glows white-hot, `TURRET_ANTICIPATION` whines upward, and client FOV smoothly tightens (`70 -> 58`).
- **Hit-Stop & Impact Feedback:**
  - On **`LIVE_ZAP` / `EMP_NUKE`**: Instant FOV punch (`58 -> 78 -> 70`), directional camera trauma shake along the impact vector, brief crimson edge vignette flash, and seat particle discharge.
  - On **`DUD_CLICK`**: Clean FOV release (`58 -> 70`), crisp cyan confirmation flash, and celebratory bot/player reaction beat.

### 8.4 Mobile Thumb-First UI + PC & Gamepad Bindings
- **Responsive Mobile Scaling:** Global viewport-aware `UIScale` on `VoltageCircleHUD` ensures compact mobile landscape screens (`<= 420px` height) keep 100% legible text and comfortable `>= 44px` effective touch targets without overlapping seat billboards or the center Plasma Turret.
- **Thumb-First Hierarchy:**
  - **Top Bar:** Compact Round/Modifier/Pod-Count chip, Personal Hearts/GW/X-Ray chip, Camera toggle, `🎨 SHOP` (Volts Cosmetics), and `👑 PASSES`.
  - **Bottom-Center Match Dock:** Color-coded Overload Danger Meter on top -> Gadget Chip Row -> Giant Primary Action Row (`⚡ CHARGE` / `🔒 LOCK IN`, or `🔋 DRAIN CORE` / `🎯 ZAP RIVAL`, or `🔮 FREE PREDICT` when spectating) -> Compact OP Power Strip.
  - **Bottom-Left Quick-Taunt Strip:** 4 one-tap bluff emotes (`IT'S LIVE!`, `PURE DUD!`, `GOT 21 GW!`, `ZAP ME!`) with server-side anti-spam cooldown (`2.0s`).
- **Strict Modal Mutual Exclusion (`AUD-10` Fix):** Displaying `SurvivalModal` (5s Panic / 8s Revive) immediately closes `PassModal` and `CosmeticShopModal`, and blocks reopening shop modals until the survival countdown finishes.
- **PC Keyboard & Gamepad Shortcuts:**

| Action | PC Keyboard | Gamepad (Xbox / PS) | Context |
|---|---|---|---|
| **Charge (`+1..10 GW`)** | `E` or `Space` | `ButtonA` (`Cross`) | Active Charge Turn |
| **Lock In / Skip Survival** | `Q` or `Enter` | `ButtonB` (`Circle`) | Active Charge Turn / Survival Modal |
| **Drain Core (Extra Shot)** | `F` | `ButtonX` (`Square`) | Active Turret Control (`canDrainCore`) |
| **Use Gadget / Target Rival `1–5`** | `1` – `5` | `DPad` / `ButtonR1` | Charge Turn (Gadgets) / Turret Aim (Targets) |
| **Cycle 4 Camera Modes** | `C` | `ButtonY` (`Triangle`) | Anytime In-Match |
| **Toggle Volts Cosmetics Shop** | `B` | `ButtonL1` | Lobby or Non-Survival Match State |
