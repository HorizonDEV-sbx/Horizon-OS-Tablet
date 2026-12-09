#!/usr/bin/env python3
"""Nome e immagini di Horizon OS Tablet nel sistema: os-release (NAME e PRETTY_NAME, ID resta ubuntu perché
apt, click e le app di Ubuntu Touch lo controllano) e le immagini del Setup (testata viola, sfondo di benvenuto
dalla foto di Horizon). Uso: branding.py <radice> <versione>"""
import os
import sys

from PIL import Image, ImageDraw

R, VERSION = sys.argv[1], sys.argv[2]

# --- os-release ---
p = os.path.join(R, "usr/lib/os-release")
lines = [l for l in open(p).read().splitlines() if l and not l.startswith(("NAME=", "PRETTY_NAME=", "HORIZON_"))]
ut = next((l.split("=", 1)[1].strip('"') for l in lines if l.startswith("VERSION_ID=")), "24.04")
lines = [f'NAME="Horizon OS Tablet"', f'PRETTY_NAME="Horizon OS Tablet {VERSION} (Ubuntu Touch {ut})"'] + lines
lines += [f"HORIZON_VERSION={VERSION}", "HORIZON_EDITION=tablet"]
open(p, "w").write("\n".join(lines) + "\n")
lsb = os.path.join(R, "etc/lsb-release")
if os.path.exists(lsb):
    s = [l for l in open(lsb).read().splitlines() if not l.startswith("DISTRIB_DESCRIPTION=")]
    s.append(f'DISTRIB_DESCRIPTION="Horizon OS Tablet {VERSION}"')
    open(lsb, "w").write("\n".join(s) + "\n")
open(os.path.join(R, "etc/hostname"), "w").write("horizon-tablet\n")
print(f"[tablet] nome: Horizon OS Tablet {VERSION} (Ubuntu Touch {ut})")

# --- immagini del Setup ---
out = os.path.join(R, "usr/share/horizon/wizard")
os.makedirs(out, exist_ok=True)


def header(w, h, name):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    a, b = (0x2a, 0x0d, 0x38), (0xcc, 0x4d, 0xf0)          # da viola scuro all'accento Horizon
    for x in range(w):
        t = x / max(1, w - 1)
        d.line([(x, 0), (x, h)], fill=tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)))
    img.save(os.path.join(out, name), optimize=True)


def splash(w, h, name):
    src = Image.open("/src/assets/wallpaper.jpg").convert("RGB")
    s = max(w / src.width, h / src.height)
    src = src.resize((int(src.width * s + 1), int(src.height * s + 1)), Image.LANCZOS)
    x, y = (src.width - w) // 2, (src.height - h) // 2
    src.crop((x, y, x + w, y + h)).save(os.path.join(out, name), optimize=True)


header(3888, 546, "Desktop_header_bkg.png")
header(1080, 438, "Phone_header_bkg.png")
splash(2400, 1350, "Desktop_splash_screen_bkg.png")
splash(1080, 1920, "Phone_splash_screen_bkg.png")
print("[tablet] immagini del Setup")
