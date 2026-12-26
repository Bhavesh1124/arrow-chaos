# ARROW CHAOS (Godot 4.x Prototype)

**ARROW CHAOS** is a portrait mobile puzzle game prototype built with **Godot 4.x** and typed **GDScript**, ready to open in the Godot editor and export to **Android APK/AAB**.

## Prototype Features
- **Ricochet & Banking Bumpers**: Static `/` and `\` 45° mirrors plus switch-activated **flipper** bumpers (max 12 bounces per launch to prevent infinite loops).
- **Multi-cell Traffic Jam Sliders**: **Tap** to launch an arrow along its ricochet path; **Drag** multi-cell sliders along their axis with **no heart penalty**.
- **Color-Matched Exit Gates**: Colored border gates requiring matching arrow colors (strict mode supported).
- **Keys & Locks**: Escape key arrows to unlock locked arrows of the matching color.
- **Rotation Tiles**: 90° clockwise / counterclockwise gear tiles that bend escaping arrows.
- **Paired Portals**: Warp arrows across the grid with optional direction shifting.
- **Timed Arrows**: Countdown pressure on selected arrows.
- **Strict 3-Hearts System**: Blocked taps cost 1 Heart. Instant free retry at 0 Hearts, plus optional **`+1 Heart` Continue (40 coins)** with no energy wait timers.
- **12 Handcrafted, Solver-Verified Levels**: Including a 6×6 combined **Mini-Boss Finale (Level 12)**.
- **BFS Puzzle Solver & Hint System**: Shared deterministic rules engine (`BoardModel` + `PuzzleSolver`).
- **Live Themes**: Switch anytime between **Sunlit Cream** and **Candy Pop** (glossy rounded tiles).
- **Color-Blind Mode**: Toggleable in Settings to display geometric icons (`● ■ ▲ ◆ ★ ⬟`) on gates, portals, and arrows.
- **Procedural Synthesized Audio**: Zero-dependency WAV SFX (`AudioManager`) with rising-pitch pentatonic ricochet dings + Android haptics.
- **Viral 9:16 Story Card PNG Export**: Generates a vertical `1080×1920` PNG Victory Card (`VictoryCardGenerator`) styled with the active theme, mini-board art, score, moves/par, hearts left, and max bounce record.
- **Offline Versioned Save System**: JSON persistence with automatic `.bak` backup and corruption recovery.

## Project Structure
```text
arrow-chaos/
├── project.godot
├── export_presets.cfg         # Android APK/AAB export preset (offline, vibrate only)
├── icon.svg
├── scenes/main/Main.tscn
├── data/levels.json           # 12 BFS-verified levels
├── scripts/
│   ├── core/
│   │   ├── theme_manager.gd   # Sunlit Cream & Candy Pop themes + color-blind glyphs
│   │   ├── save_manager.gd    # Versioned JSON save + backup recovery
│   │   └── audio_manager.gd   # Procedural AudioStreamWAV SFX + haptics
│   ├── puzzle/
│   │   ├── board_model.gd     # Pure deterministic simulation rules
│   │   ├── puzzle_solver.gd   # BFS solver & hint engine
│   │   └── level_loader.gd    # JSON level loader
│   ├── social/
│   │   └── victory_card_generator.gd  # 9:16 PNG Story Card renderer
│   └── ui/
│       ├── board_view.gd      # 2D board renderer, particles, drag/tap controls
│       └── main.gd            # Menu, Level Select, HUD, Overlays, Settings
└── tools/
    └── verify_levels.py       # Headless Python BFS mirror validator
```

## Verify All Levels (Headless)
```bash
python3 tools/verify_levels.py
```

## Open & Run in Godot 4.x
1. Download or clone this repository.
2. Open **Godot 4.3+** and import `project.godot`.
3. Press **Play (F5)** to run the responsive portrait prototype (touch is emulated from mouse).

## Export for Android (APK / AAB)
1. Install **Android Export Templates** inside Godot (`Editor → Manage Export Templates`).
2. Configure the Android SDK & JDK paths under `Editor → Editor Settings → Export → Android`.
3. Open `Project → Export…`, select the pre-configured **Android** preset, and click **Export Project**.
   - Package name: `com.arrowchaos.puzzle`
   - Permissions: **Vibrate only** (`INTERNET` disabled for full offline play).
