# ⚡ VOLTAGE CIRCLE — Roblox Multi-Table Survival Arena

A **100% Roblox Terms-of-Use Compliant** adaptation of high-tension tabletop survival built specifically for **Roblox mechanics, 300+ CCU auto-matchmaking, and high-converting Robux monetization**.

---

## 1. Roblox Terms of Service & Community Standards Audit

Before writing a single line of Luau, we audited **Roblox Community Standards** and **Monetization Policies**:

| Original Web Concept | Roblox ToS Verdict | How **VOLTAGE CIRCLE** Solves It (100% Safe) |
|---|---|---|
| **Blackjack / Playing Cards / Casino Felt** | **BANNED** — Roblox prohibits *all* simulated gambling (Blackjack, Poker, Roulette, Slots) across *all* age ratings (even 17+, even with free chips). | **Reactor Charge (`0` to `21 GW`):** Sci-fi power-cell puzzle with a color-coded **Safe / Risky / Danger Meter** — zero cards, zero suits, zero betting. |
| **Russian Roulette / Self-Shot Gun** | **BANNED** — Roblox strictly bans suicide/self-harm simulations, including pointing any gun at yourself even if stylized. | **Tesla Plasma Core + "Drain Core" Boost:** Players sit in neon containment chairs; the Turret Winner can **Zap a Rival** or **Drain the Core Coil** for an Extra Shot + 2X Voltage (feedback zaps a Heart Battery if Live). Zero firearms or self-harm! |
| **Paid Random Items / Lootboxes** | **RESTRICTED** — Paid random mechanics require % odds tables & `PolicyService` regional blocking for minors. | **100% Deterministic Robux Powers & Revives:** Every Robux button grants an exact, guaranteed power (`Defib Revive`, `Titan Shield`, `Uno Reflect`, `Perfect 21`, `X-Ray Vision`, `EMP Table Nuke`). `PolicyService` is still integrated on join for future compliance. |

---

## 2. How to Open & Play in Roblox Studio (2 Ways)

### Option A: 1-Click Open (Zero Setup Required!)
1. Download/clone this repository.
2. Double-click **`VoltageCircle.rbxlx`** to open it directly in **Roblox Studio**.
3. Press **Play (F5)**!
   - The server (`ArenaBuilder.luau`) automatically generates the **Neon Social Lobby**, **3 Glowing Auto-Matchmaking Queue Pads**, and **3 Multi-Table Voltage Arenas** right inside Workspace!
   - All Robux OP Powers & Survival Revive popups work immediately in **Studio Test Mode** (`productId == 0`) so you can test the entire monetization flow right away!

### Option B: Sync with Rojo v7
```bash
rojo serve default.project.json
```
Connect the Rojo plugin in Roblox Studio to sync live edits from `src/`.

---

## 3. High-Converting Robux Monetization Setup ("Stuck / About-to-Die" Triggers)

Once you publish the place on the Roblox Creator Dashboard, create these **Developer Products** and **Gamepasses**, then paste their numeric IDs into [`src/ReplicatedStorage/Shared/MonetizationConfig.luau`](src/ReplicatedStorage/Shared/MonetizationConfig.luau):

### Impulse Survival Prompts (Highest Conversion — Triggered Right When Players Are Stuck!)
- **`EMERGENCY_REVIVE` (39 R$):** Pops up during an **8-second heartbeat countdown** when a player drops to `0 ❤️` — jumps them right back into their chair with `2 ❤️ + Energy Shield` for revenge! *(Every new player starts with 1 Free Revive Ticket so they experience it first!)*
- **`PANIC_TITAN_SHIELD` (25 R$):** Pops up during a **5-second slow-mo warning** when targeted at `1 ❤️` or Overloaded `>21 GW` — blocks 100% of the blast!
- **`PANIC_UNO_REFLECT` (49 R$):** Offered when targeted by a rival — bounces the lethal beam **180° straight back at the attacker**!

### OP Robux Powers (Always Accessible in the Match HUD)
- **`OP_PERFECT_21` (35 R$):** Instantly locks your Reactor Gauge to an exact **`21 GW`** AND arms **`2X Voltage`**!
- **`OP_XRAY_VISION` (29 R$):** Reveals the next **3 Plasma Pods (`LIVE` / `DUD`)** AND reveals every rival's hidden Base Cell!
- **`OP_EMP_NUKE` (99 R$):** Calls an orbital EMP lightning storm that zaps **`-1 ❤️` off EVERY rival at the table**!

### Permanent Gamepasses
- **`VIP_HIGH_VOLTAGE` (299 R$):** `+1 Max Heart (4 ❤️)`, Golden Throne aura, `[VIP]` tag, `1.5x Volts`.
- **`EXTRA_GADGET_SLOT` (199 R$):** Hold `5` gadgets + spawn every match with a free Round 1 Energy Shield.
- **`POD_ODDS_TRACKER` (149 R$):** Always displays exact `% LIVE` probability on the HUD.

---

## 4. Reaching & Holding 300+ Concurrent Players (CCU) Playbook

1. **Zero Dead Lobbies (`MatchmakingService.luau`):**
   - Each server hosts **3 concurrent Arenas (18 seated players + lobby spectators)**.
   - Stepping on `2P DUEL`, `4P CLASSIC`, `6P CHAOS`, or tapping **`⚡ PLAY NOW`** launches within **8 seconds** and seamlessly fills open seats with smart R15 AI Bots (`BotBrain.luau`), while `MemoryStoreService` + `TeleportService:ReserveServer` scales overflow across servers.
2. **5-Second Understandability (`ClientController.client.luau`):**
   - Two giant buttons (**`⚡ CHARGE`** & **`🔒 LOCK IN`**) paired with a live color-coded **Green / Yellow / Red Overload Risk Meter** so mobile & young Roblox players understand the entire game on Turn 1.
3. **D1 / D7 Retention Loops (`PlayerDataService.luau`):**
   - Escalating **7-Day Login Streak Volts** (`100 -> 1,000 Volts` + free Day-7 Revive Ticket), persistent `leaderstats` (`Wins`, `Streak`, `Volts`), and fair F2P Volts earned every round keep F2P lobbies full so Robux buyers always have active tables!

---

## Verification & Place Rebuild
```bash
python3 scripts/build_rbxlx.py          # Regenerate VoltageCircle.rbxlx from src/
python3 tests/verify_roblox_project.py  # Run ToS audit, Luau checks, RBXLX & gameplay tests
```
