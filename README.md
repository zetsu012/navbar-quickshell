# navbar-quickshell

A Material-style top bar and quick-settings panel for **Hyprland**, built with
[Quickshell](https://quickshell.org). It recolours itself from your wallpaper.

## Features

**Bar**
- Workspaces for each monitor. Click one to switch, use **+** for a new one, or scroll to move through them.
- **Active**: lists running apps, with every window shown by title and workspace. Click a window to focus it, or close one window or all of an app's windows.
- Clock in the centre.
- System tray.
- Status pill for network, Bluetooth, volume and battery. Scroll on it to change the volume.
- Notification bell.

**Panel** (click the clock or the status pill)
- Quick tiles for Wi-Fi, Bluetooth, Do not disturb and Night light.
- **Wi-Fi page** (the **›** on the Wi-Fi tile, or right-click the status pill): scan, connect, disconnect, forget, and hidden networks. Credentials are supported for every NetworkManager security type:
  - **No password:** Open and Enhanced Open (OWE).
  - **WEP:** key or passphrase, key index, open or shared authentication.
  - **Personal:** WPA/WPA2 and WPA3.
  - **LEAP.**
  - **Enterprise (WPA/WPA2/WPA3, WPA3 192-bit, Dynamic WEP):**
    - Sign-in methods: PEAP, TTLS, TLS, PWD, FAST and LEAP.
    - Inner authentication: MSCHAPv2, GTC, MD5, PAP, CHAP and MSCHAP.
    - Certificates: CA certificate or system CAs, domain matching, and a user certificate with its private key.
    - Also: anonymous identity, PEAP version and FAST PAC provisioning.
- Volume and brightness sliders.
- Media controls (MPRIS).
- Notification centre.
- Lock, suspend, log out, reboot and power off buttons.
- Notification popups. By default ("Apps only" in the sidebar) only
  notifications from installed applications are shown. System events sent by
  scripts (volume and brightness OSDs, layout switches, screenshots, theme
  changers) are dropped. A sender counts as an app when it has a desktop
  entry; add names to `allowApps` / `blockApps` in `material/Notifs.qml` to
  override.

Passwords are passed to NetworkManager over stdin, never on a command line,
so other processes can't read them from `/proc`.

## Install

```sh
git clone <this repo> navbar-quickshell
cd navbar-quickshell
./install.sh          # or: make install
```

The installer:
1. Installs what the bar needs. It asks before using sudo.
2. Downloads the **Rubik** and **Material Symbols Rounded** fonts to `~/.local/share/fonts`, if you don't have them.
3. Puts the config at `~/.config/quickshell/material`. An existing config there is moved to `material.bak-<date>`.
4. Offers to add the bar to Hyprland autostart and start it now.

Useful flags (`./install.sh --help` lists them all):

| flag | |
|---|---|
| `-y` | answer yes to everything |
| `--link` | symlink the config to this repo instead of copying it (for development) |
| `--no-deps`, `--no-fonts` | skip those steps |
| `--autostart` / `--no-autostart` | add / don't add `exec-once = qs -c material` to `hyprland.conf` |
| `--start` / `--no-start` | (re)start the bar now, or don't |
| `--build-quickshell` | build Quickshell from source when there's no package (Debian/Ubuntu) |

### Getting Quickshell

You need Quickshell **0.2.0 or newer** (0.3 is tested). The installer handles this where it can:

| distro | how |
|---|---|
| Arch | `pacman -S quickshell`, or `quickshell-git` from the AUR |
| Fedora | COPR `errornointernet/quickshell` |
| Debian / Ubuntu | not packaged: `scripts/build-quickshell.sh` builds it (needs Qt ≥ 6.6, so Ubuntu 24.04+ or Debian 13+) |
| NixOS | `pkgs.quickshell` |
| others | https://quickshell.org/docs/guide/install-setup/ |

### Other requirements

- **Required:**
  - Hyprland
  - NetworkManager (`nmcli`)
  - Python 3
  - PipeWire
  - UPower
  - BlueZ (`bluetoothctl`)
  - `brightnessctl`
  - `zenity` (file picker for certificates)
- **Optional:**
  - Python Pillow, for wallpaper colours
  - `hyprsunset`, for night light
  - `nwg-look`, which adds a theme button to the panel
  - `wlogout`

## Autostart and keybinds

- `hyprland.conf`: `./install.sh --autostart` adds the start line for you. Keybind examples are in [`examples/hyprland.conf`](examples/hyprland.conf).
- Lua config (`hyprland.lua`): the installer doesn't edit Lua. Copy what you need from [`examples/hyprland.lua`](examples/hyprland.lua).

Everything can be driven over IPC:

```sh
qs -c material ipc call sidebar toggle   # also: open, close
qs -c material ipc call wifi open
qs -c material ipc call apps toggle
qs -c material ipc call notifs clear     # also: toggleDnd
```

## Wallpaper colours

`material/palette.py` reads your wallpaper and writes
`~/.cache/material-theme/palette.json`. The bar watches that file and
recolours straight away. Text colours are contrast-checked, so they stay
readable on any wallpaper. Run it after every wallpaper change:

```sh
~/.config/quickshell/material/palette.py /path/to/wallpaper.jpg
# no argument: asks awww/swww which wallpaper is showing
```

See [`examples/wallpaper-hook.sh`](examples/wallpaper-hook.sh). Without the
palette file the bar uses built-in dark colours. If `~/.config/rofi` exists,
it also writes `material-colors.rasi`, so a rofi theme can match the bar.

## Configuration

| what | where |
|---|---|
| Which monitor gets the bar | `MATERIAL_SCREEN=HDMI-A-1` in the environment (default `eDP-1`, else the first monitor) |
| 12h / 24h clock, fonts, animation speed | `material/Theme.qml` |
| Night-light temperature | `MATERIAL_NIGHT_TEMP=4000` (default 4500 K) |

The night light and logout buttons use `~/.config/hypr/scripts/Hyprsunset.sh`
and `Logout.sh` when they exist (KoolDots/JaKooLit setups). Otherwise night
light runs `hyprsunset` itself, and logout uses `wlogout`, falling back to
`loginctl terminate-session`.

## Notes

- **Conflicts:**
  - The bar is its own notification server. Stop `swaync`, `dunst` or `mako`, or only one of them will receive notifications.
  - If Waybar is running too, you'll get two bars.
- **Develop:** run `make run` to start the bar straight from the repo (it stops an installed copy first), or `./install.sh --link` so the installed bar follows the repo. Quickshell reloads automatically when files change.
- **Uninstall:** `./uninstall.sh` removes the config and the autostart line. `--restore` brings back your previous config. Packages and fonts are left installed.

## Layout

```
install.sh / uninstall.sh   installer
Makefile                    make install | link | run | check | uninstall
scripts/build-quickshell.sh Quickshell from source (Debian/Ubuntu)
examples/                   Hyprland snippets, wallpaper hook
material/                   the Quickshell config (installed to ~/.config/quickshell/material)
  shell.qml                 entry point, IPC handlers
  Bar.qml                   top bar
  Sidebar.qml               quick-settings panel
  WifiPage.qml, Wifi.qml    Wi-Fi list and credentials form
  wifi.py                   NetworkManager helper (nmcli)
  ActiveApps.qml            Active apps menu
  SysState.qml              audio, battery, network, bluetooth, brightness, night light
  Notifs.qml, Notification*.qml   notification server, popups, cards
  Theme.qml, palette.py     colours from the wallpaper
  M*.qml, IconBtn, Island, QuickTile, PowerBtn   small UI pieces
```
