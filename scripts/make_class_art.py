"""Draws weapons and staffs of classes, trails of the weapons, and icons of their spells.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

import math
from pathlib import Path

from PIL import Image

CLASSES = Path("quant.ew/files/system/classes")
# The hand is in the middle of all of them.
HEIGHT = 7
MIDDLE = HEIGHT // 2


def rgb(code, alpha=255):
    return tuple(int(code[i : i + 2], 16) for i in (0, 2, 4)) + (alpha,)


GOLD, GOLD_DARK = rgb("e0b040"), rgb("9a6a24")
LEATHER, LEATHER_DARK = rgb("784a28"), rgb("54321c")

# Light edge, middle and dark edge of what hits enemies, for every element. "" is without one.
ELEMENTS = {
    "": ("eef3f8", "a9b4c2", "66707f"),
    "poison": ("d6ff8a", "7ccf3c", "3a7a2a"),
    "fire": ("ffe680", "ff8a30", "c0321c"),
    "ice": ("f0ffff", "86dcf5", "3a86c0"),
    "shockwave": ("fff0d0", "e8a860", "8a4a3a"),
    "electric": ("ffffff", "8fb8ff", "3a4fe0"),
    "water": ("c4f0ff", "3f9be8", "1c4fa8"),
    "nature": ("d8f59a", "4fa64a", "5a3f22"),
    "earth": ("d8c09a", "96795a", "54402e"),
    "wind": ("ffffff", "c6efe6", "7fb8b0"),
    "acid": ("f6ff6a", "b4e01c", "5c7a10"),
    "light": ("ffffff", "ffe88a", "e0a83a"),
    "void": ("d49bff", "5a2a9a", "1c0f38"),
    "black_hole": ("ff9be0", "3a1a48", "0c0612"),
}

# Letters are colors: l, m and d for the element, g and G gold, h and H the handle, c and C the chain.
WEAPONS = {
    "sword": """
.....g...............
.....gllllllllllllll.
gHhHhgmmmmmmmmmmmmmml
.....Gdddddddddddddd.
.....G...............""",
    "dagger": """
...g........
...gllllll..
gHhgmmmmmmml
...Gdddddd..
...G........""",
    "spear": """
........................ll......
.......................glllll...
hHhhhHhhhHhhhHhhhHhhhHhgmmmmmmml
.......................Gddddd...
........................dd......""",
    "axe": """
..........lllll....
.........lmmmmml...
.........mmmmmm....
..........mmmm.....
...........mm......
...........gg......
gHhHhHhHhHhggggl...
...........GG......
...........mm......
..........mmmm.....
.........mmmmmm....
.........dmmmmmd...
..........ddddd....""",
    "hammer": """
...........gllllg.
...........gmmmmg.
...........gmmmmg.
...........gmmmmg.
...........gmmmmg.
gHhHhHhHhHhgmmmmgl
...........GmmmmG.
...........GmmmmG.
...........GmmmmG.
...........GmmmmG.
...........GddddG.""",
    "flail": """
..............l..
............lllm.
gHhHhgcCcCcCllmmd
............lmmd.
..............d..""",
}
COLORS = {
    "g": GOLD,
    "G": GOLD_DARK,
    "h": LEATHER,
    "H": LEATHER_DARK,
    "c": rgb("b8bfca"),
    "C": rgb("6c7482"),
}
# Trails of swings. Their size, and how many degrees they are long: they shouldn't be longer than what was swung over.
# Blades leave one from the guard to the tip, axes and hammers only behind their head. Same as in info.lua.
TRAIL_SIZE = 48
TRAIL_SPANS = (25, 50, 75)
TRAIL_STARTS = {"blade": 0.32, "head": 0.6}

STAFFS = {
    "wolf": ("e8e8ee", "9aa0ac", "5c6270"),
    "guard": ("ffd9a0", "d08a3c", "80481c"),
    "rifleman": ("d8f0a0", "8aa84a", "4c6428"),
    "healer": ("d0ffd8", "58e07c", "1f8a48"),
    "skull": ("f0c8ff", "a050e0", "501c86"),
}

# Enemies leave it behind, the rope is golden.
BAG = """
.....oooooo.....
....oLLMMDDo....
.....oLMMDo.....
....oGGGGggGG...
.....oLMMDo.G...
....oLLMMMDoG...
...oLLMMMMMDo...
..oLLMMMMMMMDo..
.oLLMMMGGMMMMDo.
.oLMMMGMMGMMMDo.
oLLMMMMMGMMMMDDo
oLMMMMMGMMMMMDDo
oLMMMMMMMMMMMDDo
oMMMMMMGMMMMDDDo
.oDMMMMMMMMDDDo.
..oooooooooooo..
"""
BAG_COLORS = {"o": "2a1a12", "L": "c98a52", "M": "a0683a", "D": "6e4426", "G": "ffd45e", "g": "c8902c"}

SPRITE = """<Sprite
    filename="mods/quant.ew/files/system/classes/{name}.png"
    offset_x="{offset_x}"
    offset_y="{offset_y}"
    default_animation="default">
    <RectAnimation
        name="default"
        pos_x="0"
        pos_y="0"
        frame_count="1"
        frame_width="{w}"
        frame_height="{h}"
        frame_wait="0.2"
        frames_per_row="1"
        loop="0">
    </RectAnimation>
</Sprite>
"""


def save(image, name, offset_x, offset_y):
    image.save(CLASSES / f"{name}.png")
    xml = SPRITE.format(name=name, offset_x=offset_x, offset_y=offset_y, w=image.width, h=image.height)
    (CLASSES / f"{name}_sprite.xml").write_text(xml, newline="\n")


def get_name(weapon, element):
    return f"{weapon}_{element}" if element else weapon


def get_shades(element):
    return tuple(rgb(color) for color in ELEMENTS[element])


def make_weapon(name, element):
    colors = COLORS | dict(zip("lmd", get_shades(element)))
    rows = WEAPONS[name].split()
    assert all(len(row) == len(rows[0]) for row in rows), (name, [len(row) for row in rows])
    image = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        for x, pixel in enumerate(row):
            if pixel != ".":
                image.putpixel((x, y), colors[pixel])
    return image


def make_round(size, get_color):
    # `get_color` gets the position from the middle.
    image = Image.new("RGBA", (size, size))
    middle = (size - 1) / 2
    for x in range(size):
        for y in range(size):
            color = get_color(x - middle, y - middle)
            if color is not None:
                image.putpixel((x, y), color)
    return image


def shade(dx, dy, colors):
    light, middle, dark = colors
    return light if dx + dy < -1.5 else dark if dx + dy > 1.5 else middle


def make_ball(element):
    # Head of the flail, with spikes.
    colors = get_shades(element)

    def get_color(dx, dy):
        distance = math.hypot(dx, dy)
        if distance < 3.4:
            return shade(dx, dy, colors)
        is_spike = dx == 0 or dy == 0 or abs(dx) == abs(dy)
        return colors[0] if is_spike and distance < 4.6 else None

    return make_round(9, get_color)


def make_yoyo(element):
    light, middle, dark = get_shades(element)

    def get_color(dx, dy):
        distance = math.hypot(dx, dy)
        if distance > 3.7:
            return None
        if distance < 1:
            return GOLD
        return middle if distance < 2 else dark if dx + dy > 1.5 else light

    return make_round(7, get_color)


def make_boomerang(element):
    # A ring with three blades.
    light, middle, dark = get_shades(element)

    def get_color(dx, dy):
        distance = math.hypot(dx, dy)
        angle = math.degrees(math.atan2(dy, dx)) % 120
        if 2 <= distance < 3.6:
            return GOLD if dx + dy < 0 else GOLD_DARK
        if 3.6 <= distance < 6.6 - angle / 22:
            return light if angle < 25 else middle if angle < 50 else dark
        return None

    return make_round(13, get_color)


def make_large(name, element, image):
    # Weapons are twice as big while they attack. This is the Scale2x algorithm, it keeps edges sharp and round.
    large = Image.new("RGBA", (image.width * 2, image.height * 2))

    def get(x, y):
        is_inside = 0 <= x < image.width and 0 <= y < image.height
        return image.getpixel((x, y)) if is_inside else (0, 0, 0, 0)

    for x in range(image.width):
        for y in range(image.height):
            up, left, right, down = get(x, y - 1), get(x - 1, y), get(x + 1, y), get(x, y + 1)
            corners = [get(x, y)] * 4
            if up != down and left != right:
                corners = [
                    up if up == left else corners[0],
                    up if up == right else corners[1],
                    down if down == left else corners[2],
                    down if down == right else corners[3],
                ]
            for i, color in enumerate(corners):
                large.putpixel((x * 2 + i % 2, y * 2 + i // 2), color)
    large.save(CLASSES / "weapons" / "large" / f"{get_name(name, element)}.png")


def make_trail(name, span, element):
    light, middle, _ = ELEMENTS[element]
    start = TRAIL_STARTS[name]
    image = Image.new("RGBA", (TRAIL_SIZE, TRAIL_SIZE))
    for x in range(TRAIL_SIZE):
        for y in range(TRAIL_SIZE):
            # The hand is in the bottom left corner, and the weapon points to the right.
            distance = math.hypot(x + 0.5, TRAIL_SIZE - y - 0.5) / TRAIL_SIZE
            behind = math.degrees(math.atan2(TRAIL_SIZE - y - 0.5, x + 0.5)) / span
            if not start < distance < 1 or behind > 1:
                continue
            # Strongest close to the weapon, and at its tip.
            along = (distance - start) / (1 - start)
            alpha = round(200 * (1 - behind) ** 1.3 * (0.35 + 0.65 * along))
            if alpha > 6:
                is_edge = distance > 0.93 and behind < 0.8
                image.putpixel((x, y), rgb(light if is_edge else middle, alpha))
    image.save(CLASSES / "weapons" / "trails" / f"{get_name(f'{name}_{span}', element)}.png")


def make_icon(weapon, name):
    # Diagonal, with a dark outline like the game's icons.
    icon = Image.new("RGBA", (16, 16))
    if weapon.width == weapon.height:
        icon.paste(weapon, ((16 - weapon.width) // 2, (16 - weapon.height) // 2))
    else:
        for px in range(1, 15):
            for py in range(1, 15):
                along = (px - 1 + 14 - py) / 2
                side = (px - 1 - (14 - py)) / 2
                # Heads of axes and hammers need more space.
                is_wide = weapon.height > 8
                x = round(along * (weapon.width - 1) / (10.5 if is_wide else 13))
                y = weapon.height // 2 + round(side * (1.7 if is_wide else 1.2))
                if 0 <= x < weapon.width and 0 <= y < weapon.height and weapon.getpixel((x, y))[3]:
                    icon.putpixel((px, py), weapon.getpixel((x, y)))
    outlined = icon.copy()
    for x in range(16):
        for y in range(16):
            if icon.getpixel((x, y))[3]:
                continue
            near = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
            if any(0 <= a < 16 and 0 <= b < 16 and icon.getpixel((a, b))[3] for a, b in near):
                outlined.putpixel((x, y), rgb("1b1d23"))
    outlined.save(CLASSES / "icons" / f"{name}.png")


def make_staff(name):
    light, middle, dark = (rgb(color) for color in STAFFS[name])
    image = Image.new("RGBA", (19, HEIGHT))
    for x in range(13):
        image.putpixel((x, MIDDLE), LEATHER if x % 4 else LEATHER_DARK)
    for x, y in [(12, -1), (13, -2), (14, -3), (12, 1), (13, 2), (14, 3), (15, -3), (15, 3)]:
        image.putpixel((x, MIDDLE + y), GOLD if y < 0 else GOLD_DARK)
    for x in range(-2, 3):
        for y in range(-2, 3):
            if math.hypot(x, y) < 2.3:
                color = light if x + y < -1 else dark if x + y > 1 else middle
                image.putpixel((16 + x, MIDDLE + y), color)
    save(image, f"staff_{name}", 7, MIDDLE)


def make_bag():
    rows = BAG.strip().splitlines()
    image = Image.new("RGBA", (len(rows[0]), len(rows)))
    for y, row in enumerate(rows):
        for x, letter in enumerate(row):
            if letter != ".":
                image.putpixel((x, y), rgb(BAG_COLORS[letter]))
    image.save(CLASSES / "bag.png")


if __name__ == "__main__":
    make_bag()
    for folder in ("icons", "weapons/large", "weapons/trails"):
        (CLASSES / folder).mkdir(parents=True, exist_ok=True)
    for element_name in ELEMENTS:
        images = {weapon: make_weapon(weapon, element_name) for weapon in WEAPONS}
        images["yoyo"] = make_yoyo(element_name)
        images["boomerang"] = make_boomerang(element_name)
        for weapon_name, weapon_image in images.items():
            weapon_image.save(CLASSES / "weapons" / f"{get_name(weapon_name, element_name)}.png")
            if weapon_name != "flail":
                make_large(weapon_name, element_name, weapon_image)
        # Only this part of the flail is seen during attacks.
        make_large("flail_head", element_name, make_ball(element_name))
        for trail_name in TRAIL_STARTS:
            for trail_span in TRAIL_SPANS:
                make_trail(trail_name, trail_span, element_name)
        if element_name == "":
            for weapon_name, weapon_image in images.items():
                make_icon(weapon_image, weapon_name)
    chain = Image.new("RGBA", (1, 2), COLORS["C"])
    chain.putpixel((0, 0), COLORS["c"])
    chain.save(CLASSES / "weapons" / "chain.png")
    Image.new("RGBA", (1, 1), rgb("e8e4d8")).save(CLASSES / "weapons" / "string.png")
    for staff_name in STAFFS:
        make_staff(staff_name)
