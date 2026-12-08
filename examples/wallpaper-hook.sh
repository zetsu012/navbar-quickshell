#!/usr/bin/env bash
# Recolour the bar from a wallpaper. Call this from whatever script sets your
# wallpaper, right after it changes, e.g.:
#
#   awww img "$wall" && ~/.config/quickshell/material/palette.py "$wall"
#
# With no argument, palette.py asks awww/swww which wallpaper is showing.
# Needs python Pillow (python-pillow / python3-pil). The bar watches the
# palette file and recolours instantly; no restart needed.
exec "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/material/palette.py" "$@"
