# Installing Starless Dawn

Download from [Releases](https://github.com/Asd1if/starless-dawn/releases/latest). Everyone in a room needs the same version.

## Windows

1. Download `StarlessDawn.exe` and put it in any folder you can write to, for example on the desktop.
2. Run it. Nothing to install.
3. If SmartScreen warns about an unknown publisher, choose **More info → Run anyway**. The game is not signed with a paid certificate.
4. If Windows asks about network access, allow it. Otherwise friends cannot join your room.

## Linux

```sh
chmod +x StarlessDawn.AppImage
./StarlessDawn.AppImage
```

If it complains about FUSE:

```sh
./StarlessDawn.AppImage --appimage-extract-and-run
```

### Arch Linux

```sh
sudo pacman -U starless-dawn-*-x86_64.pkg.tar.zst
```

The game appears in the application menu and starts with `starless-dawn`. To remove it: `sudo pacman -R starless-dawn`.

## Android

1. Download `StarlessDawn.apk` on the phone (Android 7.0 or newer).
2. Open it and allow installing from this source.
3. Play Protect may warn about an unknown developer, because the game is not from the store.

## Updates

The game checks for a new version at start. On Windows and with the AppImage it downloads in the background, and a button in the main menu installs it. On Android and with the pacman package the button opens the download page. Every update is checked against the developer's signature.

## Playing online

One player creates a room and sends the code. The others choose to join by code. Players can be on different networks and systems.

- On a strict network, usually mobile data, joining can take up to 30 seconds.
- If it does not connect, let the player on home internet create the room.
- If the connection drops, the game puts you back in the room by itself.

## Controls

All keys can be changed in the settings.

| Key | Action |
|---|---|
| W A S D | move |
| Mouse | aim and fire |
| Space | dash |
| E | interact, hold for longer actions. In first person: with the thing you look at |
| V | switch between top-down and first person |
| Mouse wheel | next weapon. In first person: pick an action when there are several |
| Q | shield * |
| F | eat |
| X | stimulant |
| C | drone * |
| L | flashlight |
| R / T / G | wall / turret (one at first, up to 5 with a skill) / campfire (ice planet only). R on a damaged building repairs it |
| Right mouse button, hold | take down your own wall, turret or campfire, up to half the scrap comes back |
| Y | drop weapon |
| U, Shift+U | drop ammo, drop half |
| K / M | skills / map |
| Mouse wheel click | ping for friends |

\* Not available at the start: open it with a skill point.

Buildings go to the marked cell under the cursor, close to you. Hold R and move the mouse to place a row of walls.

On a phone: the left stick moves, the fire button shoots the nearest enemy when tapped and aims when dragged, and E appears next to things you can use.
