#!/usr/bin/env bash
# Install the Material navbar (a Quickshell config for Hyprland).
#
#   ./install.sh            interactive install (asks before using sudo)
#   ./install.sh -y         same, answering yes to everything
#   ./install.sh --help     all options
#
# What it does:
#   1. installs the programs the bar uses (Quickshell, NetworkManager, ...)
#   2. installs the Rubik and Material Symbols Rounded fonts (per user)
#   3. puts the config at ~/.config/quickshell/material (an existing one is backed up)
#   4. optionally adds it to Hyprland autostart and starts it
set -Eeuo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$REPO_DIR/material"
CONFIG_NAME="material"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DEST="$CONFIG_HOME/quickshell/$CONFIG_NAME"
FONT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fonts"
MARKER=".navbar-quickshell"
QS_MIN_VERSION="0.2.0"

LINK=0 DEPS=1 FONTS=1 AUTOSTART=ask START=ask YES=0 BUILD_QS=ask

# ------------------------------------------------------------------- output
if [ -t 1 ]; then
    B=$'\e[1m' G=$'\e[32m' Y=$'\e[33m' R=$'\e[31m' C=$'\e[36m' N=$'\e[0m'
else
    B="" G="" Y="" R="" C="" N=""
fi
step() { printf '\n%s==>%s %s%s%s\n' "$C" "$N" "$B" "$*" "$N"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$N" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$N" "$*"; }
die()  { printf '%serror:%s %s\n' "$R" "$N" "$*" >&2; exit 1; }

ask() {  # ask "question" -> 0 for yes
    [ "$YES" = 1 ] && return 0
    [ -t 0 ] || return 1
    local a
    read -r -p "  $1 [Y/n] " a
    [[ -z "$a" || "$a" =~ ^[Yy] ]]
}

usage() {
    cat <<EOF
Usage: ./install.sh [options]

  --link              Symlink the config instead of copying it, so edits in
                      this repo apply to the running bar (for development).
  --no-deps           Don't install system packages.
  --no-fonts          Don't download fonts.
  --build-quickshell  Build Quickshell from source if your distro has no
                      package (Debian/Ubuntu). Asked interactively otherwise.
  --autostart         Start the bar with Hyprland (hyprland.conf only;
                      for hyprland.lua a snippet is printed).
  --no-autostart      Don't touch the Hyprland config.
  --start             (Re)start the bar now.
  --no-start          Don't start it.
  -y, --yes           Answer yes to every question.
  -h, --help          Show this help.
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --link) LINK=1 ;;
        --no-deps) DEPS=0 ;;
        --no-fonts) FONTS=0 ;;
        --build-quickshell) BUILD_QS=1 ;;
        --autostart) AUTOSTART=1 ;;
        --no-autostart) AUTOSTART=0 ;;
        --start) START=1 ;;
        --no-start) START=0 ;;
        -y|--yes) YES=1 ;;
        -h|--help) usage; exit 0 ;;
        *) usage; die "unknown option: $1" ;;
    esac
    shift
done

[ "$(id -u)" -ne 0 ] || die "run this as your normal user, not root (it asks for sudo when needed)"
[ -f "$SRC_DIR/shell.qml" ] || die "can't find $SRC_DIR/shell.qml - run this from a checkout of the repo"

have() { command -v "$1" >/dev/null 2>&1; }
SUDO=""
[ "$(id -u)" -eq 0 ] || SUDO="sudo"

# ------------------------------------------------------------------ distro
DISTRO="unknown"
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    case " ${ID:-} ${ID_LIKE:-} " in
        *" arch "*|*" archlinux "*) DISTRO=arch ;;
        *" fedora "*) DISTRO=fedora ;;
        *" debian "*|*" ubuntu "*) DISTRO=debian ;;
        *" opensuse"*|*" suse "*) DISTRO=suse ;;
        *" nixos "*) DISTRO=nixos ;;
        *" void "*) DISTRO=void ;;
    esac
fi

qs_bin() {
    if have qs; then echo qs; elif have quickshell; then echo quickshell; fi
}
qs_version() {
    local b; b="$(qs_bin)"
    [ -n "$b" ] || return 0
    "$b" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
}
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

pkg_install() {  # pkg_install pkg...
    [ $# -gt 0 ] || return 0
    case "$DISTRO" in
        arch)   $SUDO pacman -S --needed --noconfirm "$@" ;;
        fedora) $SUDO dnf install -y "$@" ;;
        debian) $SUDO apt-get install -y "$@" ;;
        suse)   $SUDO zypper --non-interactive install "$@" ;;
        void)   $SUDO xbps-install -Sy "$@" ;;
        *) return 1 ;;
    esac
}

# ------------------------------------------------------------ dependencies
# command -> package name, per distro ("-" = not packaged / skip)
#           cmd           arch            fedora           debian          suse             void
DEP_TABLE="
nmcli        networkmanager  NetworkManager   network-manager NetworkManager   NetworkManager
python3      python          python3          python3         python3          python3
bluetoothctl bluez-utils     bluez            bluez           bluez            bluez
brightnessctl brightnessctl  brightnessctl    brightnessctl   brightnessctl    brightnessctl
zenity       zenity          zenity           zenity          zenity           zenity
upower       upower          upower           upower          upower           upower
curl         curl            curl             curl            curl             curl
fc-cache     fontconfig      fontconfig       fontconfig      fontconfig       fontconfig
"
# optional: wallpaper colours (python Pillow) and night light (hyprsunset)
OPT_TABLE="
PIL          python-pillow   python3-pillow   python3-pil     python3-Pillow   python3-Pillow
hyprsunset   hyprsunset      hyprsunset       -               -                -
"

col_for_distro() {
    case "$DISTRO" in arch) echo 2 ;; fedora) echo 3 ;; debian) echo 4 ;; suse) echo 5 ;; void) echo 6 ;; *) echo 0 ;; esac
}

missing_from() {  # missing_from "$TABLE" -> package names not yet present
    local col; col="$(col_for_distro)"
    [ "$col" != 0 ] || return 0
    while read -r line; do
        [ -n "$line" ] || continue
        local cmd pkg
        cmd="$(awk '{print $1}' <<<"$line")"
        pkg="$(awk -v c="$col" '{print $c}' <<<"$line")"
        [ "$pkg" != "-" ] || continue
        if [ "$cmd" = PIL ]; then
            python3 -c 'import PIL' >/dev/null 2>&1 && continue
        elif have "$cmd"; then
            continue
        fi
        echo "$pkg"
    done <<<"$1"
}

install_quickshell() {
    local v; v="$(qs_version)"
    if [ -n "$v" ] && version_ge "$v" "$QS_MIN_VERSION"; then
        ok "Quickshell $v"
        return 0
    fi
    [ -n "$v" ] && warn "Quickshell $v is older than $QS_MIN_VERSION"

    case "$DISTRO" in
        arch)
            if pacman -Si quickshell >/dev/null 2>&1; then
                ask "Install quickshell with pacman?" && pkg_install quickshell
            elif have paru || have yay; then
                local h; h="$(have paru && echo paru || echo yay)"
                ask "Install quickshell-git from the AUR with $h?" && "$h" -S --needed --noconfirm quickshell-git
            else
                warn "Install quickshell-git from the AUR (no AUR helper found)."
            fi ;;
        fedora)
            if ask "Enable the errornointernet/quickshell COPR and install Quickshell?"; then
                $SUDO dnf copr enable -y errornointernet/quickshell
                $SUDO dnf install -y quickshell-git || $SUDO dnf install -y quickshell
            fi ;;
        debian)
            local build=0
            if [ "$BUILD_QS" = 1 ]; then build=1
            elif [ "$BUILD_QS" = ask ] && ask "Quickshell isn't packaged for Debian/Ubuntu. Build it from source now (10-20 min)?"; then build=1
            fi
            [ "$build" = 1 ] && "$REPO_DIR/scripts/build-quickshell.sh" ;;
        nixos)
            warn "Add quickshell to your configuration (pkgs.quickshell) or run: nix profile install nixpkgs#quickshell" ;;
        *)
            warn "Install Quickshell >= $QS_MIN_VERSION yourself: https://quickshell.org/docs/guide/install-setup/" ;;
    esac

    v="$(qs_version)"
    if [ -n "$v" ] && version_ge "$v" "$QS_MIN_VERSION"; then ok "Quickshell $v"
    else warn "Quickshell >= $QS_MIN_VERSION is still missing; the bar won't start until it is installed."
    fi
}

if [ "$DEPS" = 1 ]; then
    step "Dependencies ($DISTRO)"
    req="$(missing_from "$DEP_TABLE" | xargs)"
    opt="$(missing_from "$OPT_TABLE" | xargs)"
    if [ "$DISTRO" = unknown ] || [ "$DISTRO" = nixos ]; then
        warn "Unknown package manager. Make sure these are installed: nmcli (NetworkManager), python3, bluetoothctl, brightnessctl, zenity, upower, curl, fontconfig"
    elif [ -n "$req$opt" ]; then
        echo "  Missing: ${req:+$req }${opt:+(optional: $opt)}"
        if ask "Install them with sudo?"; then
            [ "$DISTRO" = debian ] && { $SUDO apt-get update -qq || true; }
            # shellcheck disable=SC2086
            pkg_install $req || die "package install failed"
            # optional ones one by one, so a missing package doesn't stop the rest
            for p in $opt; do pkg_install "$p" >/dev/null 2>&1 && ok "$p" || warn "couldn't install optional $p"; done
        fi
    else
        ok "all helper programs present"
    fi
    install_quickshell
fi

# ------------------------------------------------------------------- fonts
font_installed() { fc-list 2>/dev/null | grep -qi "$1"; }
fetch_font() {  # fetch_font "Family" file url
    if font_installed "$1"; then ok "$1"; return; fi
    mkdir -p "$FONT_DIR"
    if curl -fsSL --retry 2 -o "$FONT_DIR/$2" "$3"; then ok "$1 -> $FONT_DIR/$2"
    else warn "couldn't download $1 ($3)"; fi
}
if [ "$FONTS" = 1 ]; then
    step "Fonts"
    if have curl && have fc-list; then
        fetch_font "Rubik" "Rubik[wght].ttf" \
            "https://github.com/google/fonts/raw/main/ofl/rubik/Rubik%5Bwght%5D.ttf"
        fetch_font "Material Symbols Rounded" "MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" \
            "https://github.com/google/material-design-icons/raw/master/variablefont/MaterialSymbolsRounded%5BFILL%2CGRAD%2Copsz%2Cwght%5D.ttf"
        fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
    else
        warn "curl/fontconfig missing; install the Rubik and Material Symbols Rounded fonts yourself"
    fi
fi

# ------------------------------------------------------------------ config
step "Config -> $DEST"
mkdir -p "$(dirname "$DEST")"
if [ -L "$DEST" ] && [ "$(readlink -f "$DEST")" = "$(readlink -f "$SRC_DIR")" ]; then
    rm "$DEST"
elif [ -e "$DEST" ] && [ -f "$DEST/$MARKER" ] && [ ! -L "$DEST" ]; then
    rm -rf "$DEST"                       # an earlier copy made by this script
elif [ -e "$DEST" ] || [ -L "$DEST" ]; then
    BACKUP="$DEST.bak-$(date +%Y%m%d-%H%M%S)"
    mv "$DEST" "$BACKUP"
    warn "existing config moved to $BACKUP"
fi

if [ "$LINK" = 1 ]; then
    ln -s "$SRC_DIR" "$DEST"
    ok "linked to $SRC_DIR (edits in the repo apply live)"
else
    mkdir -p "$DEST"
    cp -r "$SRC_DIR"/. "$DEST"/
    find "$DEST" -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true
    printf 'installed from %s on %s\n' "$REPO_DIR" "$(date -Iseconds)" >"$DEST/$MARKER"
    ok "copied"
fi
chmod +x "$DEST/wifi.py" "$DEST/palette.py"

# Wallpaper colours (optional): needs Pillow and a wallpaper set with awww/swww.
if python3 -c 'import PIL' >/dev/null 2>&1; then
    if "$DEST/palette.py" >/dev/null 2>&1; then ok "colour palette generated from your wallpaper"
    else warn "no wallpaper found for the colour palette; using the default colours (see README)"
    fi
fi

# --------------------------------------------------------------- autostart
HYPR_DIR="$CONFIG_HOME/hypr"
QS_CMD="qs -c $CONFIG_NAME"
step "Autostart"
if [ -f "$HYPR_DIR/hyprland.lua" ]; then
    if grep -rqs -- "-c $CONFIG_NAME" "$HYPR_DIR" --include='*.lua'; then
        ok "already started from your Hyprland Lua config"
    else
        warn "Your Hyprland uses a Lua config; add this to its startup list:"
        printf '      "%s",\n' "$QS_CMD"
        echo "    (see examples/hyprland.lua)"
    fi
elif [ -f "$HYPR_DIR/hyprland.conf" ]; then
    if grep -rqs -- "-c $CONFIG_NAME" "$HYPR_DIR" --include='*.conf'; then
        ok "already in your Hyprland config"
    elif [ "$AUTOSTART" = 1 ] || { [ "$AUTOSTART" = ask ] && ask "Start the bar automatically with Hyprland (appends to hyprland.conf)?"; }; then
        {
            echo ""
            echo "# >>> navbar-quickshell >>>"
            echo "exec-once = $QS_CMD"
            echo "# <<< navbar-quickshell <<<"
        } >>"$HYPR_DIR/hyprland.conf"
        ok "added 'exec-once = $QS_CMD' to $HYPR_DIR/hyprland.conf"
    else
        echo "  Skipped. To add it later: exec-once = $QS_CMD"
    fi
else
    warn "no Hyprland config found in $HYPR_DIR; start the bar with: $QS_CMD"
fi

# ---------------------------------------------------------------- conflicts
for d in swaync dunst mako; do
    if pgrep -x "$d" >/dev/null 2>&1; then
        warn "$d is running. The bar is its own notification server, so only one of them gets notifications. Stop $d (and remove it from autostart) to use the bar's."
    fi
done
pgrep -x waybar >/dev/null 2>&1 && warn "waybar is running too; you'll have two bars until you stop it."

# -------------------------------------------------------------------- start
if [ -z "${WAYLAND_DISPLAY:-}" ] || [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    [ "$START" = 1 ] && warn "not inside a Hyprland session; can't start the bar now"
    START=0
fi
QS="$(qs_bin)"
if [ -n "$QS" ] && { [ "$START" = 1 ] || { [ "$START" = ask ] && ask "Start (or restart) the bar now?"; }; }; then
    "$QS" kill -c "$CONFIG_NAME" >/dev/null 2>&1 || pkill -f "(qs|quickshell) .*-c $CONFIG_NAME\$" 2>/dev/null || true
    sleep 0.5
    setsid -f "$QS" -c "$CONFIG_NAME" >/dev/null 2>&1 </dev/null
    ok "started: $QS -c $CONFIG_NAME"
fi

step "Done"
cat <<EOF
  Toggle the panel:   qs -c $CONFIG_NAME ipc call sidebar toggle
  Wi-Fi page:         qs -c $CONFIG_NAME ipc call wifi open
  Active apps menu:   qs -c $CONFIG_NAME ipc call apps toggle
  Keybind examples:   examples/
  Uninstall:          ./uninstall.sh
EOF
