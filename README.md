<p align="center"><img src="icon.png" width="160" alt="Starless Dawn"></p>

# Starless Dawn

A co-op ASCII roguelike about astronauts stranded far from home. Scavenge by day, survive the raids by night, fix the rocket and fly on to the next planet.

![Surface](docs/surface.png)

- **Solo or co-op for up to 4**, plus PvP
- **Two views:** top-down ASCII, or first person in 3D. Press V to switch at any time (Windows and Linux)
- **Seven planets**, each with its own climate, enemies and bosses
- **Bunkers** with loot, quests and, in one of every three, a forge that upgrades your weapon while you keep it running
- **Online by room code**: no server to rent, no ports to open
- **Windows, Linux and Android** play together
- **Auto-update**: the game finds new versions itself

| Forge | Nightfall |
|---|---|
| ![Forge](docs/forge.png) | ![Nightfall](docs/night.png) |

First-person view:

![First person](docs/first-person.png)

The in-game text is currently in Russian.

## Download

Get the latest version from **[Releases](https://github.com/Asd1if/starless-dawn/releases/latest)**:

| System | File |
|---|---|
| Windows 10/11 | `StarlessDawn.exe` |
| Linux | `StarlessDawn.AppImage` |
| Arch Linux | `starless-dawn-*.pkg.tar.zst` |
| Android 7.0+ | `StarlessDawn.apk` |

Setup help, controls and troubleshooting: **[INSTALL.md](INSTALL.md)**

## Building

You need [Godot 4.8](https://godotengine.org/download) with its export templates.

```
build.bat              Windows, needs Git for Windows
./build.sh             Linux or Git Bash
./build.sh linux       a single platform: windows, linux or android
```

The result is in `dist/`. If Godot is not in `PATH`, set `GODOT=/path/to/godot`.

- **Android** also needs the Android SDK set up in Godot and a signing key in the standard `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD` variables. Without a key it is skipped.
- **AppImage** needs `mksquashfs` and [`runtime-x86_64`](https://github.com/AppImage/type2-runtime/releases) in `tools/appimage/`. On Windows, Linux packages are made through WSL.

To run from source, open `project.godot` in Godot and press F5.

| Path | What is inside |
|---|---|
| `scripts/core/` | start-up, the running game, tables, saves, settings |
| `scripts/sim/` | rules: fights, campaign, quests, bosses, ship, loot |
| `scripts/world/` | planet and bunker generators |
| `scripts/view/` | drawing the world and the models |
| `scripts/ui/` | HUD, lobby, menus, touch controls |
| `scripts/audio/` | synthesised sounds and music |
| `scripts/net/` | online play, checks of incoming data, updates |
| `scripts/dev/` | a bot that plays the campaign by itself, for tests |
| `shaders/`, `scenes/` | shaders and the start scene |
| `art/`, `fonts/` | images and the font |
| `models/`, `textures/` | 3D models and materials for the first-person view |
| `art/3d/` | Blender scripts that make those models and materials |
| `tools/huts.js` | draws the buildings above the bunkers |
| `tools/release.sh` | signs and publishes a release |

## Credits

Made with [Godot Engine](https://godotengine.org/license) (MIT). Font: Cascadia Mono © Microsoft, [SIL Open Font License 1.1](tools/linux/OFL.txt).
