# BSS Personal Hub (`v2.0`)

Personal Bee Swarm Simulator companion & unified loader combining:
1. **BSS Companion v2.0** (`dist/BSSCompanion.lua`) — Obsidian & Amber Sidebar UI + Floating Live Stats HUD + Dynamic Roadmap & Goal Tracker + Hive Utility (Auto-Level Bees w/ Keep-Fruit, Auto-Buy Treats/Basic Eggs, Safe Gifted Basic Bee Roller, SSA Missing Checklist) + Auto-Blender + Auto Collect Badges + Performance (3D Render Toggle `F7`, FPS Cap, Hide Other Players' Bees) + Movement/Field TP + Anti-AFK.
2. **Atlas BSS** (upstream [Chris12089/atlasbss](https://github.com/Chris12089/atlasbss), AGPL-3.0, with automatic fallback to personal fork backup [MatTew-png/atlasbss](https://github.com/MatTew-png/atlasbss)) for Autofarm, Quests, Combat, Planters, Toys, and RBC.

## Permanent Loadstrings (Auto-Latest SHA)

### 1. All-in-One (Atlas BSS + BSS Companion v2.0)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/loader.lua"))()
```

### 2. Companion Only (Monitor + Roadmap + Hive Utility + Blender + Perf)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/companion.lua"))()
```

## Hotkeys
- **`F8`** — Toggle BSS Companion window / Mini-HUD Pill
- **`F7`** — Toggle 3D Rendering (GPU saver for multi-instance)
