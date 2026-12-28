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
   - Automatically routes Bee Swarm Simulator (`1537690962` / `4079902982`) to `MatTew-png/bss-personal-hub/dist/loader.lua` (latest commit via `commits/main.atom`, zero CDN cache) → loads **Atlas v1.0** (with automatic fallback to `MatTew-png/atlasbss`) + **BSS Companion v2.4.1 Pro**.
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

## 2. BSS Companion v2.4.1 Pro — Active Feature Set
- **Hotkeys:** `F8` Toggle Main UI · `F7` Disable 3D + AFK Black Screen Overlay · `F6` Independent Free Cam (`ContextActionService` key sink + Right-Click mouse lock + Scroll zoom)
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
  4. `SSA Pop Star` (`40/40` Unique Gifted Types) → Transition to Solo Blue Hive
  5. Expand to `50 Slots` (`3.40T` total for slots 45–50) → `The Supreme Saturator` (`55.56B`) → `Gummy Boots` (`100B`) → `Tide Popper` (`2.5T`)

## 5. Target 50-Bee Solo Endgame Blue Hive Blueprint (4 Verified Combos)
- **Composition (50/50):** `18 Buoyant ★` (+ `1 Digital ★` or 19th `Buoyant ★`), `10 Tadpole ★`, `1 Fuzzy ★` (solo essential), `4 Music ★`, Row 1 Converters (`Tabby ★`, `Diamond ★`, `Bear ★`, `Gummy ★`, `Festive ★`), plus `Basic ★`, `Bumble ★`, `Cool ★`, `Bucko ★`, `Bubble ★`, `Ninja ★`, `Bomber ★`, `Commander ★`, `Looker ★`, `Shocked ★`, `Stubborn ★`.
- **4 Non-Overlapping Verified Combos:**
  1. **Floating Wish** (`Ability Rate`): `(2,9) Buoyant★`, `(3,9) Shocked★`, `(3,8) Bumble★`, `(2,7) Tadpole★` *(use `Emboldening Song` before Tide Popper)*
  2. **Hyper Pop** (`Energy`): `(4,8) Stubborn★`, `(4,7) Tadpole★`, `(5,7) Music★`
  3. **Frog's Farewell** (`Gather Amount`): `(3,5) Tadpole★`, `(3,4) Tadpole★`, `(4,5) Bomber★`, `(4,4) Tadpole★`
  4. **Blunter Gatherers** (`Gather Amount`): `(1,2) Cool★`, `(2,2) Fuzzy★`, `(3,3) Bubble★`
