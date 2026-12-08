#!/usr/bin/env bash
# Remove the Material navbar config installed by install.sh.
#
#   ./uninstall.sh             stop the bar, remove the config and the autostart line
#   ./uninstall.sh --restore   also put back the newest backup install.sh made
#
# Packages and fonts are left installed (other programs may use them).
set -Eeuo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_NAME="material"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DEST="$CONFIG_HOME/quickshell/$CONFIG_NAME"
RESTORE=0
[ "${1:-}" = "--restore" ] && RESTORE=1

say() { printf '  %s\n' "$*"; }

# stop it
if command -v qs >/dev/null 2>&1; then qs kill -c "$CONFIG_NAME" >/dev/null 2>&1 || true; fi
pkill -f "(qs|quickshell) .*-c $CONFIG_NAME\$" 2>/dev/null || true

# remove the config, but only one this repo put there
if [ -L "$DEST" ] && [ "$(readlink -f "$DEST")" = "$(readlink -f "$REPO_DIR/material")" ]; then
    rm "$DEST"; say "removed link $DEST"
elif [ -d "$DEST" ] && [ -f "$DEST/.navbar-quickshell" ]; then
    rm -rf "$DEST"; say "removed $DEST"
elif [ -e "$DEST" ]; then
    say "$DEST was not installed by this repo; leaving it alone"
fi

# autostart block added by install.sh
CONF="$CONFIG_HOME/hypr/hyprland.conf"
if [ -f "$CONF" ] && grep -q '# >>> navbar-quickshell >>>' "$CONF"; then
    sed -i '/# >>> navbar-quickshell >>>/,/# <<< navbar-quickshell <<</d' "$CONF"
    say "removed autostart from $CONF"
fi

if [ "$RESTORE" = 1 ]; then
    latest="$(ls -1d "$DEST".bak-* 2>/dev/null | sort | tail -1 || true)"
    if [ -n "$latest" ] && [ ! -e "$DEST" ]; then
        mv "$latest" "$DEST"; say "restored $latest -> $DEST"
    else
        say "no backup to restore"
    fi
fi
say "done"
