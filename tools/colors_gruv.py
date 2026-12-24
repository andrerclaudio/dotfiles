#!/usr/bin/env python3

"""Writes muted Gruvbox wallpapers to ~/.local/share/backgrounds."""

from pathlib import Path

from PIL import Image

# Muted Gruvbox colors
COLORS = [
    "bbae8e",
    "968b75",
    "719963",
    "9b4d3f",
    "ab7a1a",
    "514943",
    "9ea183",
    "6d4b2b",
    "688379",
    "ae692b",
]

SIZE = (1920, 1080)
OUT_DIR = Path.home() / ".local" / "share" / "backgrounds"

OUT_DIR.mkdir(parents=True, exist_ok=True)
for color in COLORS:
    out = OUT_DIR / f"{color}_{SIZE[0]}-{SIZE[1]}.png"
    Image.new("RGB", SIZE, f"#{color}").save(out)

print(f"Done. Wrote {len(COLORS)} wallpapers to {OUT_DIR}/.")
