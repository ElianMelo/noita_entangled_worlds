"""Draws the rooms where bosses are fought, and the place in front of their gates.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

import random
from pathlib import Path

from PIL import Image

ROOMS = Path("quant.ew/files/system/boss_arenas/rooms")
# Same as in places.lua.
WIDTH, HEIGHT, WALL = 640, 320, 40

# The game turns these colors into materials.
AIR = (0x00, 0x00, 0x42)
BRICK = (0x78, 0x6C, 0x42)

# Left edge, top edge and length of the platforms of every room. The other half is the same, but mirrored.
FLOOR = HEIGHT - WALL
PLATFORMS = [
    [(110, FLOOR - 62, 100)],
    [(90, FLOOR - 58, 80), (225, FLOOR - 112, 95)],
    [(40, FLOOR - 70, 70), (170, FLOOR - 62, 80)],
    [(120, FLOOR - 56, 60), (120, FLOOR - 118, 60), (270, FLOOR - 86, 50)],
    [(40, FLOOR - 104, 90), (150, FLOOR - 54, 90)],
    [(100, FLOOR - 64, 150)],
    [(70, FLOOR - 54, 60), (160, FLOOR - 100, 60), (265, FLOOR - 60, 55)],
]
THICKNESS = 8

# Dark colors behind the fight: bricks and the gaps between them.
TINTS = ["2a3324", "3a2a1a", "233042", "33261f", "1e3326", "2c2c33", "2a2140"]


def rgb(code):
    return tuple(int(code[i : i + 2], 16) for i in (0, 2, 4))


def rectangle(image, left, top, w, h, color):
    image.paste(color, (left, top, left + w, top + h))


def make_room(number, platforms):
    image = Image.new("RGB", (WIDTH, HEIGHT), BRICK)
    rectangle(image, WALL, WALL, WIDTH - 2 * WALL, HEIGHT - 2 * WALL, AIR)
    for left, top, length in platforms:
        rectangle(image, left, top, length, THICKNESS, BRICK)
        rectangle(image, WIDTH - left - length, top, length, THICKNESS, BRICK)
    image.save(ROOMS / f"room_{number}.png", optimize=True)


def make_background(number, tint):
    colors = random.Random(number)
    r, g, b = rgb(tint)
    image = Image.new("RGB", (WIDTH, HEIGHT), (r // 2, g // 2, b // 2))
    for row in range(HEIGHT // 10):
        for column in range(-1, WIDTH // 20 + 1):
            shade = 0.8 + colors.random() * 0.25
            left = column * 20 + (10 if row % 2 else 0)
            brick = tuple(int(c * shade) for c in (r, g, b))
            rectangle(image, max(0, left), row * 10, 19 - max(0, -left), 9, brick)
    # Pillars.
    for x in range(100, WIDTH - 60, 148):
        for dx in range(16):
            light = 1.5 - abs(dx - 5) / 10
            rectangle(image, x + dx, WALL, 1, HEIGHT - 2 * WALL, tuple(int(c * light) for c in (r, g, b)))
    image.save(ROOMS / f"room_{number}_background.png", optimize=True)


def make_gate():
    # Fits on the ledge at the right side of portals to holy mountains.
    image = Image.new("RGB", (48, 44), AIR)
    rectangle(image, 0, 40, 48, 4, BRICK)
    image.save(ROOMS / "gate.png", optimize=True)


if __name__ == "__main__":
    ROOMS.mkdir(parents=True, exist_ok=True)
    for i, (room, room_tint) in enumerate(zip(PLATFORMS, TINTS), 1):
        make_room(i, room)
        make_background(i, room_tint)
    make_gate()
