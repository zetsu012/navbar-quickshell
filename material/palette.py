#!/usr/bin/env python3
"""Wallpaper -> shared colour palette for the quickshell "material" panel and rofi.

Reads the wallpaper image itself (not wallust, which may be pinned to a fixed
theme) and writes:
  ~/.cache/material-theme/palette.json   read live by quickshell Theme.qml
  ~/.config/rofi/material-colors.rasi    for a rofi theme (only if ~/.config/rofi exists)

Background = the wallpaper's dominant colour, kept dark (or light, for bright
wallpapers) enough to layer cards on. Accent = its most vivid colour. Every
text colour is then pushed until it meets WCAG contrast against each surface
it is drawn on, so text stays readable whatever the wallpaper.

Usage: palette.py [wallpaper]   (default: what awww/swww is displaying)
"""
import colorsys, json, os, re, subprocess, sys

HOME = os.path.expanduser("~")
OUT_JSON = os.path.join(HOME, ".cache/material-theme/palette.json")
OUT_RASI = os.path.join(HOME, ".config/rofi/material-colors.rasi")


# ------------------------------------------------------------------ colour maths
def lum(rgb):
    def ch(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def hls(h, l, s):
    return colorsys.hls_to_rgb(h % 1.0, max(0.0, min(1.0, l)), max(0.0, min(1.0, s)))


def to_hex(rgb, a=1.0):
    return "#" + "".join(f"{round(max(0, min(1, c)) * 255):02x}" for c in (*rgb, a))


def readable(h, s, l, against, ratio, direction):
    """Move lightness in `direction` (+1 lighter / -1 darker) until the colour
    reaches `ratio` contrast against every colour in `against`."""
    for _ in range(120):
        rgb = hls(h, l, s)
        if all(contrast(rgb, bg) >= ratio for bg in against):
            return rgb
        l += 0.01 * direction
        if l < 0 or l > 1:
            break
    return hls(h, 1.0 if direction > 0 else 0.0, 0)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


# ------------------------------------------------------------------ wallpaper
def current_wallpaper():
    for cmd in ("awww", "swww"):
        try:
            out = subprocess.run([cmd, "query"], capture_output=True, text=True, timeout=3).stdout
            m = re.search(r"image:\s*(.+)", out)
            if m and os.path.isfile(m.group(1).strip()):
                return m.group(1).strip()
        except Exception:
            pass
    for p in (".config/hypr/wallpaper_effects/.wallpaper_current", ".config/hypr/rofi/.current_wallpaper"):
        p = os.path.join(HOME, p)
        if os.path.isfile(p):
            return p
    return None


def wallpaper_colours(path):
    """Return [(count, (r,g,b) 0..1)] for the wallpaper's main colours."""
    from PIL import Image
    img = Image.open(path)
    try:
        img.seek(0)  # gifs: first frame
    except Exception:
        pass
    img = img.convert("RGB")
    img.thumbnail((160, 160))
    q = img.quantize(colors=10, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()
    out = []
    for count, idx in sorted(q.getcolors(), reverse=True):
        r, g, b = pal[idx * 3: idx * 3 + 3]
        out.append((count, (r / 255, g / 255, b / 255)))
    return out


# ------------------------------------------------------------------ palette
def build(colours):
    total = sum(c for c, _ in colours) or 1

    # Dominant colour, weighted toward bigger areas -> background.
    _, dom = colours[0]
    dh, dl, ds = colorsys.rgb_to_hls(*dom)
    # Overall brightness of the wallpaper decides dark vs light theme.
    avg_l = sum(c * colorsys.rgb_to_hls(*rgb)[1] for c, rgb in colours) / total
    dark = avg_l < 0.62

    # Most vivid colour (saturation x presence, mid lightness preferred) -> accent.
    def vivid(item):
        c, rgb = item
        h, l, s = colorsys.rgb_to_hls(*rgb)
        return s * (1 - abs(l - 0.55)) * (0.35 + (c / total) ** 0.5)
    _, acc = max(colours, key=vivid)
    ah, al, as_ = colorsys.rgb_to_hls(*acc)
    greyscale = as_ < 0.12  # black & white wallpaper -> neutral accent, no invented hue

    bs = min(ds, 0.45)      # background saturation: tinted, never neon
    step = 0.055
    if dark:
        base_l = max(0.09, min(dl * 0.55, 0.20))
        surf = [hls(dh, base_l + i * step, bs) for i in range(4)]
        d = +1
    else:
        base_l = min(0.95, max(0.86, dl))
        surf = [hls(dh, base_l - i * step, bs) for i in range(4)]
        d = -1
    surface, cont, high, highest = surf

    # Accent: keep the wallpaper's hue, pop it off the background (>= 3:1).
    if greyscale:
        a_s = as_
        primary = readable(ah, a_s, 0.82 if dark else 0.22, [surface, cont, high], 4.5, d)
    else:
        a_s = max(0.45, min(as_, 0.90))
        primary = readable(ah, a_s, 0.70 if dark else 0.42, [surface, cont, high], 3.2, d)
    # Text on the accent: whichever of near-black / near-white reads better.
    on_dark, on_light = hls(ah, 0.12, 0.40), hls(ah, 0.97, 0.20)
    on_primary = on_dark if contrast(on_dark, primary) >= contrast(on_light, primary) else on_light
    if contrast(on_primary, primary) < 4.5:
        on_primary = (0, 0, 0) if lum(primary) > 0.18 else (1, 1, 1)

    primary_container = mix(surface, primary, 0.38 if dark else 0.30)

    text_bgs = [surface, cont, high, highest, primary_container]
    text = readable(dh, min(bs, 0.20), 0.90 if dark else 0.14, text_bgs, 7.0, d)
    subtext = readable(dh, min(bs, 0.18), 0.72 if dark else 0.34, text_bgs[:4], 4.5, d)
    outline = readable(dh, min(bs, 0.15), 0.42 if dark else 0.60, [surface], 2.2, d)

    error = (1.0, 0.706, 0.671) if dark else (0.729, 0.102, 0.102)
    on_error = (0.412, 0.0, 0.020) if dark else (1, 1, 1)

    return {
        "dark": dark,
        "primary": to_hex(primary),
        "textOnPrimary": to_hex(on_primary),
        "primaryContainer": to_hex(primary_container),
        "surface": to_hex(surface),
        "surfaceContainer": to_hex(cont),
        "surfaceContainerHigh": to_hex(high),
        "surfaceContainerHighest": to_hex(highest),
        "textColor": to_hex(text),
        "subtextColor": to_hex(subtext),
        "outline": to_hex(outline),
        "errorColor": to_hex(error),
        "textOnError": to_hex(on_error),
        "_contrast": {
            "text/surface": round(contrast(text, surface), 1),
            "subtext/surfaceHighest": round(contrast(subtext, highest), 1),
            "primary/surface": round(contrast(primary, surface), 1),
            "onPrimary/primary": round(contrast(on_primary, primary), 1),
            "text/primaryContainer": round(contrast(text, primary_container), 1),
        },
    }


def write(p, wall):
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    p = dict(p, wallpaper=wall)
    # Written in place (one write call) so quickshell's file watcher keeps
    # tracking the same file; a rename would break the inotify watch.
    with open(OUT_JSON, "w") as f:
        f.write(json.dumps(p, indent=2))

    def a(hexrgba, alpha):
        return hexrgba[:7] + f"{round(alpha * 255):02x}"
    rasi = {
        "m-primary": p["primary"],
        "m-on-primary": p["textOnPrimary"],
        "m-primary-container": p["primaryContainer"],
        "m-surface": a(p["surface"], 0.97),
        "m-surface-container": p["surfaceContainer"],
        "m-surface-container-high": p["surfaceContainerHigh"],
        "m-surface-container-highest": p["surfaceContainerHighest"],
        "m-text": p["textColor"],
        "m-subtext": p["subtextColor"],
        "m-outline": p["outline"],
        "m-border": a(p["primary"], 0.30),
        "m-error": p["errorColor"],
    }
    if not os.path.isdir(os.path.dirname(OUT_RASI)):
        return
    with open(OUT_RASI, "w") as f:
        f.write("/* generated by ~/.config/quickshell/material/palette.py - do not edit */\n* {\n")
        for k, v in rasi.items():
            f.write(f"    {k}: {v};\n")
        f.write("}\n")


def main():
    wall = sys.argv[1] if len(sys.argv) > 1 and os.path.isfile(sys.argv[1]) else current_wallpaper()
    if not wall:
        print("palette.py: no wallpaper found", file=sys.stderr)
        return 1
    try:
        pal = build(wallpaper_colours(wall))
    except Exception as e:  # unreadable image (e.g. video): keep the old palette
        print(f"palette.py: could not read {wall}: {e}", file=sys.stderr)
        return 1
    write(pal, wall)
    print(json.dumps({k: pal[k] for k in ("dark", "surface", "primary", "textColor", "_contrast")}, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
