#!/usr/bin/env python3

"""Writes solid Gruvbox wallpapers to ~/Pictures/Gruv."""

from __future__ import annotations

from pathlib import Path

from PIL import Image

# Muted Gruvbox colors
COLORS: list[str] = [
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

# Image size
SIZE_W: int = 1920
SIZE_H: int = 1080

# Output
OUT_DIR: Path = Path.home() / "Pictures" / "Gruv"


# Helpers
def hex_to_rgb(hex6: str) -> tuple[int, int, int]:
    """Turn 'aabbcc' into an (R, G, B) tuple."""
    return (int(hex6[0:2], 16), int(hex6[2:4], 16), int(hex6[4:6], 16))


def generate_rect(hex6: str, size: tuple[int, int], out_dir: Path = OUT_DIR) -> Path:
    """Save one solid PNG and return its path."""
    img = Image.new("RGB", size, hex_to_rgb(hex6))
    out_path = out_dir / f"{hex6}_{size[0]}-{size[1]}.png"
    img.save(out_path, format="PNG")
    return out_path


# Main


def main() -> None:
    """Generate one PNG per color in COLORS."""
    size: tuple[int, int] = (SIZE_W, SIZE_H)

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for hex6 in COLORS:
        out = generate_rect(hex6, size)
        print(f"Wrote {out} ({size[0]}x{size[1]})")

    print(f"Done. Generated {len(COLORS)} file(s) in {OUT_DIR}/.")


if __name__ == "__main__":
    main()
