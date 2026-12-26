#!/usr/bin/env python3
"""Bake the recolored copies of sprites.png into images/.

Usage:  python3 tools/bake_sheets.py

Run it after every change to sprites.png or tools/ship_cannons.png. Nekomata can
only multiply a sprite by a color, so each other recolor needs a copy with the
same layout. Needs Pillow.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
WHITE, RED, DARK_GRAY = (255, 241, 232), (255, 0, 77), (95, 87, 79)


def ship_cannons():
    """The pixels of the ship's cannons, in every cell: tools/ship_cannons.png.

    They share their grays with the hull, so they can't be told apart by color.
    """
    mask = Image.open(ROOT / "tools/ship_cannons.png").convert("RGBA")
    return {(x, y) for y in range(mask.height) for x in range(mask.width) if mask.getpixel((x, y))[3]}


def dimmed(color, is_cannon):
    return DARK_GRAY if is_cannon else color


def burnout(color, is_cannon):
    return RED if color == WHITE else dimmed(color, is_cannon)


# file stem -> function from an opaque color, and whether it is on one of the
# ship's cannons, to another color
SHEETS = {
    "silhouette": lambda color, is_cannon: (255, 255, 255),  # takes any tint
    "dimmed": dimmed,  # the ship can't fire
    "burnout": burnout,  # nor here
}


def main():
    source = Image.open(ROOT / "sprites.png").convert("RGBA")
    cannons = ship_cannons()
    for name, recolor in SHEETS.items():
        copy = Image.new("RGBA", source.size)
        for y in range(source.height):
            for x in range(source.width):
                *color, alpha = source.getpixel((x, y))
                if alpha:
                    copy.putpixel((x, y), (*recolor(tuple(color), (x, y) in cannons), alpha))
        copy.save(ROOT / f"images/{name}.png")


if __name__ == "__main__":
    main()
