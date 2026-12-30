# BSS Personal Hub — New PC Migration & Handoff Guide

## 1. Quick Setup on a New PC
1. **Clone Repos:**
   ```powershell
   git clone https://github.com/MatTew-png/antigravity-agent-sync.git "$env:USERPROFILE\.agent-sync"
   & "$env:USERPROFILE\.agent-sync\scripts\install.ps1"

   git clone https://github.com/MatTew-png/bss-personal-hub.git "$env:USERPROFILE\.gemini\antigravity\scratch\bss-personal-hub"
   ```
2. **Executor `autoexec` (1 line only):**
   Create a `.luau` file inside `<Executor>\autoexec\` with:
   ```lua
   loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/universal-hub/main/loader.lua"))()
   ```
   - Automatically routes Bee Swarm Simulator (`1537690962` / `4079902982`) to `MatTew-png/bss-personal-hub/dist/loader.lua` (latest commit via `commits/main.atom`, zero CDN cache) → loads **Atlas v1.3.0** (with automatic fallback to `v1.0` & `MatTew-png/atlasbss`) + **BSS Companion v2.4.4 Pro**.
3. **Start Local Live Web Dashboard (`http://127.0.0.1:8765`):**
   ```powershell
   python "$env:USERPROFILE\.gemini\antigravity\scratch\bss-personal-hub\dashboard\server.py"
   ```
   - Reads live snapshot every 3s from `%LOCALAPPDATA%\Real\workspace\bss_live_snapshot_508390422.json`.
4. **Lua Verification Gate (always run before pushing edits):**
   ```powershell
   python "$env:USERPROFILE\.gemini\antigravity\scratch\bss-personal-hub\tools\verify_lua.py" "$env:USERPROFILE\.gemini\antigravity\scratch\bss-personal-hub\dist\BSSCompanion.lua"
   ```

---

## 2. BSS Companion v2.4.4 Pro — Active Feature Set
- **Hotkeys:** `F8` Toggle Main UI · `F7` Disable 3D + AFK Black Screen Overlay · `F6` Independent Free Cam (`ContextActionService` key sink + Right-Click mouse lock + Scroll zoom)
- **Atlas v1.3 Mode:** Atlas v1.3 owns farming mask, tool switching, and quest claiming; Companion fills combat/anomalies/catcher/webhook gaps cleanly.
- **Custom Full Discord Webhook Report:** Live Economy, Hive Balloon, 5 Nectars, Active Planters, Digital Drives, Blender, Diamond Mask Progress, Key Inventory, Quests/Stickers/Beequips, Console Tail, Live QuickChart Graph, and Disconnect `@Ping` Alert.
- **2x Retina PNG Report Suite (`dashboard/report_renderer.py`):** Renders `hourly_report.png` (5 KPIs + Backpack Heatmap + Diamond Mask ETA), `hive_zerotrap.png`, and `amulet_grader.png` (5/5 Blue Meta Grader).
- **Smart Auto-Director:**
  - `Smart Auto-Mask` + `Combat Attack Mask` (`Demon/Fire Mask` vs Bosses & Ant Field, restores `Diamond/Bubble` for farming)
  - `Smart Auto-Tool` (auto-restores `Petal Wand` / best tool after quest tool tasks complete)
  - `Play Anomalies Pro` (`SunflowerBeamsAnomaly` Good stand / Bad laser dodge, `BambooMinigame` active unfinished shoots + 3D unlocked `BambooMinigameToken` claim, `BrambleAnomaly` `State == "Up"` only)
  - `Smart Catcher Pro` (own-only `Precise Crosshair`, own blue `Coconut Combo`, `Falling Stars/Lights/Coconuts`, `Mythic Meteors`, own-only `Beesmas Lobs` with spawn proximity + 0.3s touch-fail blacklist)
  - `Smart Boss & Ant Challenge Dodge` (red `WarningDisk` only + `Ant Challenge Hover Mode` +13.5 studs + `Smart Coconut Crab` 100% winrate)
  - `Auto Mutate Bees` (`1 Neonberry` → `10 Bitterberry` batches checking `cell.Mutas`)
  - `Auto-Blender` (`AUTO (Diamond Mask)`), `Auto-Claim Sticker Inbox`, `Auto Turn-In Completed Quests`, `1-Click Auto-Sort & Equip Beequips`

## 3. Atlas v1.0 Presets & Rules
- Presets live in `dist/atlas_v1_diamond_rush.json` (Pure Diamond Mask Farm) and `dist/atlas_v1_auto_max.json` (Full Quest/Event).
- **Critical Atlas v1.0 Bug Guard:** Keep `autoquest.planters = false` (prevents Beesmas 2026 table-Tag crash spam); keep `planters.enabled = true` (Planters tab) with `Harvest At Percentage = 100%` and `Planters -> Rewards -> Caustic Wax = ON`.

---

## 4. Account Progression (`newlolmin` · `UserId: 508390422`)
- **Gear:** `Petal Wand`, `Bubble Mask`, `Honeycomb Belt`, `Porcelain Port-O-Hive`, `Beekeeper's Boots`
- **Hive:** `44 / 50` bees (`Lv.10–12`, `Vicious Lv.12`, `SSA 24/40`), **3 Active Blue Hive Combos**: `Blue Team Go!`, `Big Snowman`, `Imploders`
- **Roadmap:**
  1. `Diamond Mask` (`5B`, 5 Diamond Eggs, 250 Blue Extract, 150 Oil, 100 Glitter) — *skip Gummy Mask!*
  2. `Diamond Drenchers` (`4.44B` once > 9.5B Honey) + `Pesticide Planter` (`3 Caustic Waxes`)
  3. `Coconut Canister` (`25B`) → `Petal Belt` (`15B`) → `Coconut Clogs` (`10B`)
  4. `SSA Pop Star` (`40/40` Unique Gifted Types) → Transition to Early Blue Hive (`Diamond + Bubble` placeholders + 4–5 `Baby Bees` until 5 Gifted Tadpoles; hold leveling until 45–47 slots!)
  5. Expand to `50 Slots` (`3.40T` total for slots 45–50) → `The Supreme Saturator` (`55.56B`) → `Hydroponic / Petal Planter` → `Tide Popper` (`2.5T`) *(per Atlas Blue Guide: skip Gummy Boots until after Endgame Planters!)*

## 5. Saved 50-Bee Hive Blueprint Archive (`hives/hive_versions.json`)
All 5 hive versions are archived in `hives/hive_versions.json` and can be re-evaluated anytime with `python3 tools/hive_combo_solver.py` (using all 204 official combos in `tools/all_combos.json`):
- **`v1_legacy_4combo`:** Original 4-Combo baseline (`18 Buoy / 10 Tad`)
- **`v2_bsstools_7combo`:** `bss-tools.com` 7-Combo Benchmark (`14 Buoy / 9 Tad / 4 Dia`, Solver Net Score: `83.75`)
- **`v3_atlas_guide_stages`:** Atlas Blue Guide Stage 1 (`17/11`), Stage 2 Blessing Boost (`25/9`), Stage 3 Diamond Comp (`16/7/10`)
- **`v4_solver_8combo_winner`:** Exact 5×10 Solver Winner — **8 Combos** (`+65% Cap`, `+30% Blue Pollen`, `x1.20 + 10% Convert`, preserves BMS on 8–9 Tadpoles, Solver Net Score: `114.75`)
- **`v5_solver_zero_mutation_5combo`:** Zero-Mutation-Lock 5-Combo Blue (`Net Score: 70.5`, 35 free Mythic slots)
