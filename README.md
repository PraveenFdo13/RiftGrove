# Rift Grove — Roblox Studio Setup

## Project Structure
This project uses a **Rojo-compatible** layout (`default.project.json`). You can either sync it with [Rojo](https://rojo.space/) or paste each `.luau` file into its matching Roblox Studio service:

- `src/ReplicatedStorage/Modules/` → `ReplicatedStorage.Modules` (`ModuleScript`)
  - `SeedData`
  - `MutationData`
  - `FormatNumber`
- `src/ServerScriptService/Core/` → `ServerScriptService.Core` (`Script`)
  - `DataManager`
  - `PlotManager`
  - `FarmServer`
  - `WeatherManager`
- `src/ServerScriptService/Monetization/` → `ServerScriptService.Monetization` (`Script`)
  - `StoreHandler`
- `src/StarterPlayer/StarterPlayerScripts/` → `StarterPlayer.StarterPlayerScripts` (`LocalScript`)
  - `FarmClient`
  - `WeatherEffects`

## Required Workspace Setup
Create these objects in `Workspace` before pressing Play:

```text
Workspace
└── Map (Folder)
    ├── SeedShop (Model + ProximityPrompt)
    ├── SellStand (Model + ProximityPrompt)
    └── Plots (Folder)
        ├── Plot1 (Model)
        │   ├── OwnerSign (Part)
        │   └── SoilSlots (Folder)
        │       ├── Slot1 (Part, Anchored = true)
        │       ├── Slot2 (Part, Anchored = true)
        │       └── ... (Slot1..Slot6+)
        └── Plot2 (duplicate Plot1 as needed)
```

## Notes
- **DataStore**: Enable *Game Settings → Security → Enable Studio Access to API Services* to test saving/loading player data (plants only grow while the player is online).
- **Monetization**: Replace the `0` placeholder IDs in `StoreHandler.server.luau` with your published Game Pass and Developer Product IDs.
- **Test Weather Immediately**: In Studio Command Bar (Server view), run:
  ```lua
  _G.RiftGrove.Weather.TriggerWeather("VoidEclipse", "Dev")
  ```
