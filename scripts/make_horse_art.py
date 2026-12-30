"""Draws the horses of horse tamers: the ones that are ridden, their blankets, what they look like as an item, what
their attacks look like, and icons of the parts for them.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

import math
from pathlib import Path

from make_class_art import ELEMENTS, rgb
from PIL import Image

HORSES = Path("quant.ew/files/system/classes/horses")
W, H = 46, 32
# The rider is in the middle, their feet are where the hooves are. riding.lua puts this point there.
MIDDLE, GROUND = 21, 28

# Light, normal and dark coat, mane, and hooves.
BREEDS = {
    "mustang": ("b98a5c", "96663c", "6a4426", "3a2418", "2a2020"),
    "draft": ("8a4a30", "6c3522", "482214", "e6d3a8", "f2ead8"),
    "racehorse": ("5c4a44", "40322e", "2a201e", "141010", "0f0c0c"),
    "pegasus": ("ffffff", "e6ebf4", "b4c0d4", "a8c8f0", "8a94a8"),
    "nightmare": ("3e3452", "261e36", "151020", "a040ff", "0a0810"),
    "unicorn": ("fff4fa", "f2dce8", "caa8bc", "ff8fc8", "c8a050"),
    "coil": ("ffd98a", "e8a83a", "a86a1c", "e8433f", "5f6675"),
    "ghost": ("f4ffff", "c4ecf4", "86c0d4", "ffffff", "9adcf0"),
}
EYES = {"nightmare": "ff3a5a", "ghost": "1c5a80"}
DEFAULT_EYE = "16131a"
PATCHES = {"mustang": "efe6d8"}
SADDLE, SADDLE_DARK, SADDLE_LIGHT = rgb("6e4024"), rgb("4a2816"), rgb("9a6238")
GOLD = rgb("e0b040")

# The body without legs, facing right. The rider sits where it's lower. MIDDLE is column 12, the last row is right above
# the legs. P are patches that only some have.
BODY_MIDDLE = 12
BODY_BOTTOM = GROUND - 4
HORSE = """
.......................m.C...
......................mmCC...
.....................mmCCCC..
.....................mLCECC..
....................mmLCCCCC.
....................mLCCCDCCN
...................mmLCCD.DD.
...................mLCCCD....
..................mmLCCCD....
.tt.LLLL........mmLLCCCCD....
tttLCCCPLL...LLLLLCCCCCD.....
tt.DCCPPPCLLLCCCCPPCCCCD.....
tt.DCCCPPCCCCCCCPPPCCCD......
t...DCCCCCCCCCCCCCPCCDD......
.....DDDDCCCCCCCCDDDDD......."""
# Same place as the body. s, S and d are the saddle, l, m and e the blanket in the colors of the element.
SADDLED = """
.............................
.............................
.............................
.............................
.............................
.............................
.............................
.............................
.............................
.........S......S............
.........SSs..ssS............
.........lSsssSl.............
.........mlllllmg............
.........mmmmmmmg............
.........geeeeegg............"""
# Hips of the legs: two at the back and two at the front. The ones further away are darker.
HIPS = [(-7, True), (-5, False), (5, True), (7, False)]


def put(image, x, y, color):
    if 0 <= x < image.width and 0 <= y < image.height:
        image.putpixel((x, y), color)


def draw_line(image, x1, y1, x2, y2, color, width=1):
    steps = max(1, round(max(abs(x2 - x1), abs(y2 - y1)) * 2))
    for i in range(steps + 1):
        x, y = x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps
        for dx in range(width):
            put(image, round(x) + dx, round(y), color)


def draw_leg(image, breed, hip, leg, body_y):
    _, normal, dark, _, hoof = BREEDS[breed]
    offset, is_far = hip
    foot_x, lift, bend = leg
    color = rgb(dark if is_far else normal)
    width = 3 if breed == "draft" else 2
    x, y = MIDDLE + offset, BODY_BOTTOM + body_y
    foot = (x + foot_x, GROUND - 1 - lift)
    knee = ((x + foot[0]) / 2 + bend, (y + foot[1]) / 2)
    draw_line(image, x, y, *knee, color, width)
    draw_line(image, *knee, *foot, color, width)
    draw_line(image, *foot, *foot, rgb(hoof), width)
    if breed == "draft":
        # Long hair above the hooves.
        draw_line(image, foot[0], foot[1] - 1, foot[0], foot[1] - 1, rgb("d8c8a8" if is_far else "f2ead8"), width)


# For the coil horse, from pressed together to stretched in the air: how much lower the body is, and how much lower
# than the ground the coils end.
COILS = [(1, 0), (0, 0), (-2, 0), (-3, 0), (-4, 0), (-3, 3)]


def draw_coil(image, x, y, end, is_far):
    """A spring instead of legs, it has the same number of turns no matter how long it is."""
    light, dark = (rgb("8a92a0"), rgb("4a505c")) if is_far else (rgb("dfe5ee"), rgb("7a8292"))
    for row in range(round(y), round(end) + 1):
        part = (row - y) / max(1, end - y)
        offset = round(1.7 * math.sin(part * 2 * 2 * math.pi + 0.7))
        draw_line(image, x + offset - 1, row, x + offset, row, light if offset >= 0 else dark)
    draw_line(image, x - 2, end, x + 1, end, rgb("3a3f4a"))


def fade(image):
    """Ghosts are translucent, and don't have hooves."""
    for y in range(image.height):
        for x in range(image.width):
            red, green, blue, alpha = image.getpixel((x, y))
            strength = 0.82 * min(1, max(0.12, (GROUND + 1 - y) / 7))
            image.putpixel((x, y), (red, green, blue, round(alpha * strength)))


def draw_wing(image, angle, body_y, is_far):
    """`angle` is 1 if the wing is up and -1 if it's down, None if it's folded."""
    light, normal, dark = rgb("ffffff"), rgb("dfe6f2"), rgb("aab6cc")
    root_x, root_y = MIDDLE + 5, BODY_BOTTOM - 3 + body_y
    if angle is None:
        if not is_far:
            for i in range(4):
                draw_line(image, root_x - i, root_y + i - 2, root_x - 11 - i, root_y - 3 + i, light if i % 2 else normal)
        return
    for i in range(10):
        # Feathers, the first ones are the longest.
        length = 15 - i * 1.1
        x = root_x + (2 if is_far else 0) - i * 0.9
        color = dark if is_far else light if i % 3 == 0 else normal
        draw_line(image, x, root_y, x - 5 - i * 0.4, root_y - length * angle, color)


def draw_extras(image, breed, body_y, phase):
    top = BODY_BOTTOM - 14 + body_y
    left = MIDDLE - BODY_MIDDLE
    if breed == "unicorn":
        draw_line(image, left + 26, top + 1, left + 29, top - 4, GOLD)
        put(image, left + 29, top - 4, rgb("fff0b0"))
        for x, y in ((20, 5), (19, 7), (18, 8), (1, 10), (0, 12)):
            put(image, left + x, top + y, rgb("9adcff"))
    elif breed == "coil":
        # The key of a wind-up toy.
        turned = round(1.5 * math.cos(phase * 2 * math.pi))
        draw_line(image, left + 5, top + 8, left + 5, top + 9, rgb("7a8292"))
        draw_line(image, left + 5 - turned, top + 6, left + 5 + turned, top + 7, rgb("dfe5ee"))
    elif breed == "nightmare":
        # Flames instead of hair.
        for i, (x, y) in enumerate(((22, 0), (20, 2), (19, 4), (18, 6), (17, 8), (1, 9), (0, 11))):
            height = 2 + round(1.5 * math.sin(phase * 2 * math.pi + i * 2))
            for n in range(height):
                color = rgb(("a040ff", "d070ff", "ffb0ff")[min(2, n)])
                put(image, left + x - n // 2, top + y - n, color)


def draw_frame(breed, legs, body_y=0, tail=0, wing=None, blink=False, phase=0.0, coil=3):
    """`legs` has the position of the foot from its hip, how high it's lifted, and how far the knee is bent. `coil` is
    the number of the entry in COILS."""
    image = Image.new("RGBA", (W, H))
    light, normal, dark, mane, _ = BREEDS[breed]
    colors = {"L": light, "C": normal, "D": dark, "N": dark, "m": mane, "t": mane, "P": PATCHES.get(breed, normal)}
    colors["E"] = normal if blink else EYES.get(breed, DEFAULT_EYE)
    has_wings = breed == "pegasus"
    if has_wings:
        draw_wing(image, wing, body_y, True)

    def draw_legs(is_far):
        for hip, leg in zip(HIPS, legs):
            if hip[1] == is_far and breed == "coil":
                x = MIDDLE + hip[0] + round(leg[0] / 3)
                draw_coil(image, x, BODY_BOTTOM + 1 + body_y, GROUND - 1 + COILS[coil][1], is_far)
            elif hip[1] == is_far:
                draw_leg(image, breed, hip, leg, body_y)

    draw_legs(True)
    rows = HORSE.split()
    for y, row in enumerate(rows):
        for x, pixel in enumerate(row):
            if pixel == ".":
                continue
            px = MIDDLE - BODY_MIDDLE + x
            if pixel == "t":
                # The end of the tail moves the most.
                px += round(tail * max(0, y - 8) / 6)
            put(image, px, BODY_BOTTOM - len(rows) + 1 + y + body_y, rgb(colors[pixel]))
    draw_legs(False)
    draw_extras(image, breed, body_y, phase)
    if has_wings:
        draw_wing(image, wing, body_y, False)
    if breed == "ghost":
        fade(image)
    return image


def draw_saddle(element, body_y=0):
    image = Image.new("RGBA", (W, H))
    light, middle, dark = ("c8b89a", "a08a68", "6e5a40") if element == "" else ELEMENTS[element]
    colors = {"l": rgb(light), "m": rgb(middle), "e": rgb(dark), "g": GOLD}
    colors |= {"s": SADDLE, "S": SADDLE_LIGHT, "d": SADDLE_DARK}
    rows = SADDLED.split()
    for y, row in enumerate(rows):
        for x, pixel in enumerate(row):
            if pixel != ".":
                put(image, MIDDLE - BODY_MIDDLE + x, BODY_BOTTOM - len(rows) + 1 + y + body_y, colors[pixel])
    # Stirrups.
    draw_line(image, MIDDLE, BODY_BOTTOM + 1 + body_y, MIDDLE, BODY_BOTTOM + 1 + body_y, rgb("b8bfca"), 2)
    return image


def step(phase, length, height):
    """Position of a foot, it's on the ground for the first half and goes back to the front in the second one."""
    phase %= 1
    if phase < 0.5:
        return length * (1 - 4 * phase), 0, 0
    part = (phase - 0.5) * 2
    return length * (2 * part - 1), height * math.sin(part * math.pi), 1.2 * math.sin(part * math.pi)


def make_animations(draw, has_coils):
    """`draw` gets the legs, and the other arguments of draw_frame."""
    still = [(0, 0, 0)] * 4
    stand = [draw(still, tail=tail, blink=i == 3, phase=i / 6) for i, tail in enumerate((0, -1, -2, -1, 0, 1))]
    walk, run, jump, charge = [], [], [], []
    for i in range(6):
        phase = i / 6
        legs = [step(phase + offset, 2.4, 1.6) for offset in (0, 0.5, 0.75, 0.25)]
        walk.append(draw(legs, tail=round(math.sin(phase * 2 * math.pi)), phase=phase))
        legs = [step(phase + offset, 5, 3) for offset in (0, 0.12, 0.5, 0.62)]
        run.append(draw(legs, body_y=-1 if i in (2, 3) else 0, tail=-3, phase=phase))
        wing = math.cos(phase * 2 * math.pi)
        jump.append(draw([(-4, 1, -1), (-3, 1, -1), (4, 2, 1), (5, 2, 1)], body_y=0, tail=-2, wing=wing, phase=phase))
        # Stretched out completely.
        legs = [step(phase + offset, 7.5, 3) for offset in (0, 0.1, 0.5, 0.6)]
        charge.append(draw(legs, body_y=-1 if i % 3 == 1 else 0, tail=-5, wing=0.45, phase=phase))
    # Front legs in the air, front legs that hit, and hind legs that hit.
    rear = [draw([(0, 0, 0), (0, 0, 0), (3, 6, 3), (5, 4, 3)], tail=-1)]
    strike = [draw([(-2, 0, 0), (-1, 0, 0), (8, 5, 0), (9, 3, 0)], tail=-4)]
    kick = [draw([(-9, 5, 0), (-10, 3, 0), (1, 0, 0), (0, 0, 0)], tail=4)]
    animations = {
        "stand": (stand, 0.32),
        "walk": (walk, 0.09),
        "run": (run, 0.06),
        "jump": (jump, 0.08),
        "charge": (charge, 0.035),
        "rear": (rear, 1),
        "strike": (strike, 1),
        "kick": (kick, 1),
    }
    if has_coils:
        for number, (body_y, _) in enumerate(COILS):
            frames = [draw(still, body_y=body_y, tail=-1, phase=i / 4, coil=number) for i in range(4)]
            animations[f"coil{number}"] = (frames, 0.1)
    return animations


def save_animations(name, animations, default="stand"):
    frames = max(len(images) for images, _ in animations.values())
    # There is one empty pixel between the frames.
    sheet = Image.new("RGBA", (frames * (W + 1), len(animations) * (H + 1)))
    lines = [
        f'<Sprite filename="mods/quant.ew/files/system/classes/horses/{name}.png" offset_x="{MIDDLE}" '
        f'offset_y="{GROUND}" default_animation="{default}">'
    ]
    for row, (animation, (images, wait)) in enumerate(animations.items()):
        for column, image in enumerate(images):
            sheet.paste(image, (column * (W + 1), row * (H + 1)))
        lines.append(
            f'    <RectAnimation name="{animation}" pos_x="0" pos_y="{row * (H + 1)}" frame_count="{len(images)}" '
            f'frame_width="{W + 1}" frame_height="{H + 1}" frame_wait="{wait}" frames_per_row="{frames}" '
            'loop="1" shrink_by_one_pixel="1"></RectAnimation>'
        )
    lines.append("</Sprite>\n")
    sheet.save(HORSES / f"{name}.png", optimize=True)
    (HORSES / f"{name}.xml").write_text("\n".join(lines), newline="\n")


# What attacks leave in the air and in the ground, horse_attacks.lua moves these pictures. The light and the rainbow are
# one pixel wide and stretched, with the start of the picture in the middle of the left side.
EFFECT_COLORS = {
    "p": "ffb0ff", "q": "d070ff", "r": "a040ff", "s": "4a1a80", "e": "ff3a5a",
    "k": "3c3230", "l": "5c4c46", "m": "7e6a5e", "n": "a08a78",
}
EFFECTS = {
    "mark": """
....r....
...rqr...
..r.s.r..
.r.sps.r.
rqspepsqr
.r.sps.r.
..r.s.r..
...rqr...
....r....""",
    "rock": """
.....n....
.....n....
....nm....
....nmk...
..n.nmk...
..n.nmlk..
.nm.nmlk..
.nmknmlkn.
.nmlnmlknk
nmmlmmlkmk
nmllmllkmk
mmllmllkll""",
}
BEAM = ("ff8fc840", "ffb0d8a0", "ffe68ad0", "fff0b0ff", "ffffffff", "ffffffff", "ffffffff", "fff0b0ff", "ffe68ad0",
        "9adcffa0", "9adcff40")
RAINBOW = ("ff6a8ac0", "ff6a8ac0", "ffa860d0", "ffa860d0", "ffe68ae0", "ffe68ae0", "9af0a0e0", "9af0a0e0", "7ac8ffd0",
           "7ac8ffd0", "b890ffc0", "b890ffc0")


# One of the small ones that follow a pegasus.
FOAL = """
.........m.C.
........mCCCC
........mCECN
.t.LLLLLmCC..
ttLCCCCCCCC..
t.DCCCCCCD...
..D.D..D.D...
.D.D..D.D....
.H.H..H.H...."""


def make_foal():
    light, normal, dark, mane, hoof = BREEDS["pegasus"]
    colors = {"L": light, "C": normal, "D": dark, "N": dark, "m": mane, "t": mane, "H": hoof, "E": DEFAULT_EYE}
    rows = FOAL.split()
    images = []
    for i in range(6):
        image = Image.new("RGBA", (W, H))
        left, top = MIDDLE - 6, GROUND - 6
        # The wings stay above the body, or it would look like wool.
        wing = 0.45 + 0.55 * math.cos(i / 6 * 2 * math.pi)

        def draw_small_wing(offset, *shades):
            for n in range(5):
                x = left + 7 + offset - n
                draw_line(image, x, top + 3, x - 3 - n * 0.5, top + 3 - (8 - n) * wing, rgb(shades[n % len(shades)]))

        draw_small_wing(2, "5f86c4")
        for y, row in enumerate(rows):
            for x, pixel in enumerate(row):
                if pixel != ".":
                    put(image, left + x, top + y, rgb(colors[pixel]))
        draw_small_wing(0, "a8d0ff", "7fb0f0")
        images.append(image)
    return {"fly": (images, 0.04)}


def make_kick():
    """A crescent, its edge is as far away from the middle of the left side as the kick hits."""
    size = 40
    image = Image.new("RGBA", (size, size))
    for y in range(size):
        for x in range(size):
            distance = math.hypot(x + 0.5, y + 0.5 - size / 2)
            angle = abs(math.degrees(math.atan2(y + 0.5 - size / 2, x + 0.5)))
            # Thick in the middle, and pointed at both ends.
            thickness = 11 * (1 - (angle / 30) ** 2)
            if angle < 30 and size - thickness < distance <= size:
                part = (distance - size + thickness) / thickness
                image.putpixel((x, y), (255, 236 + round(19 * part), 190 + round(65 * part), round(60 + 180 * part)))
    image.save(HORSES / "kick.png")


def make_effects():
    make_kick()
    for name, drawing in EFFECTS.items():
        rows = drawing.split()
        image = Image.new("RGBA", (len(rows[0]), len(rows)))
        for y, row in enumerate(rows):
            assert len(row) == len(rows[0]), (name, y)
            for x, pixel in enumerate(row):
                if pixel != ".":
                    put(image, x, y, rgb(EFFECT_COLORS[pixel]))
        image.save(HORSES / f"{name}.png")
    for name, colors in (("beam", BEAM), ("rainbow", RAINBOW)):
        image = Image.new("RGBA", (1, len(colors)))
        for y, color in enumerate(colors):
            put(image, 0, y, tuple(bytes.fromhex(color)))
        image.save(HORSES / f"{name}.png")


# Small ones for the inventory, they also lie in the world like this.
ITEM = """
...........m.C..
..........mmCCC.
.........mmCECCN
.........mLCC...
.tL.sss.mLCCD...
ttLlllllCCCCD...
t.CmmmmmCCCCD...
t.DeeeeeDDDD....
...C.C...C.C....
...C.C...C.C....
...D.D...D.D....
...H.H...H.H...."""


def make_item(breed, element):
    light, normal, dark, mane, hoof = BREEDS[breed]
    blanket = ("c8b89a", "a08a68", "6e5a40") if element == "" else ELEMENTS[element]
    colors = {"L": light, "C": normal, "D": dark, "N": dark, "m": mane, "t": mane, "H": hoof}
    colors |= {"E": EYES.get(breed, DEFAULT_EYE), "s": "6e4024"}
    # The blanket uses small letters, m is taken by the mane.
    image = Image.new("RGBA", (16, 14))
    rows = ITEM.split()
    for y, row in enumerate(rows):
        for x, pixel in enumerate(row):
            if pixel == ".":
                continue
            color = colors.get(pixel)
            if pixel in "lme" and 3 <= x <= 7 and y >= 5:
                color = blanket["lme".index(pixel)]
            put(image, x, y + 2, rgb(color))
    if breed == "unicorn":
        draw_line(image, 13, 2, 15, 0, GOLD)
    elif breed == "pegasus":
        for i in range(4):
            draw_line(image, 7 - i, 7, 4 - i, 2 + i, rgb("ffffff" if i % 2 else "c4d0e4"))
    elif breed == "nightmare":
        for x, y in ((10, 2), (9, 3), (8, 5), (0, 6), (11, 1)):
            put(image, x, y, rgb("e080ff"))
    elif breed == "coil":
        for x in (3, 5, 9, 11):
            for y in range(10, 14):
                put(image, x + y % 2, y, rgb("dfe5ee" if y % 2 else "7a8292"))
                put(image, x + 1 - y % 2, y, (0, 0, 0, 0))
    elif breed == "ghost":
        for y in range(image.height):
            for x in range(image.width):
                red, green, blue, alpha = image.getpixel((x, y))
                image.putpixel((x, y), (red, green, blue, round(alpha * min(0.85, max(0.15, (15 - y) / 6)))))
    elif breed == "draft":
        for x in (3, 5, 9, 11):
            put(image, x + 1, 12, rgb("d8c8a8"))
            put(image, x + 1, 13, rgb("f2ead8"))
    return image


# Parts of the same kind have the same shape. The letters are colors: a, b and c from light to dark, x, y and z for what
# is special about it, k the outline.
SHAPES = {
    "horseshoes": """
..aaa..aaa..
.aabb..bbcc.
.abz....zbc.
aab......bcc
abz......zbc
ab........bc
ab........bc
abz......zbc
aab......bcc
.aabb..bbcc.
..xabbbbcx..
...ybbbcy...""",
    "saddle": """
aa..........
aba......aa.
.abb....abb.
.abbbaaabbc.
..bbbbbbbbc.
..bbxxxxbcc.
.abbyxxybcc.
.abbbyybbc..
..cbbbbbc...
...cczcc....
.....z......
....zzz.....""",
    "bridle": """
.aaaaaaaa...
.b......bb..
.b.......bb.
xbxaaaaaaxbx
.b.......bb.
.b......bb..
xbxaaaaxb...
.b....bb....
.y....y.....
yzy..yzy....
.y....y.....""",
    "barding": """
....aaaaaa..
..aabbbbbba.
.abbxbbxbbb.
abbbbbbbbbbc
abxbbxbbxbbc
abbbbbbbbbbc
abbxbbxbbxbc
.bbbbbbbbbc.
.cbyccccybc.
..c.y..y.c..""",
    "mane": """
.........aa.
........abb.
...x...abb..
...xx.abb...
...yxxbb....
..a.yxxb....
.abb.yxxx...
abb...byxx..
bb...bb.yy..
b...bb......
...bb.......
...b........""",
    "charm": """
..kkkkkkkk..
.k........k.
k..........k
.k........k.
..kk.aa.kk..
...kabbak...
...abxxba...
..abxyyxba..
..bbyxxybc..
..bcbyybcc..
...ccbbcc...
....cccc....""",
}
IRON = {"a": "dfe5ee", "b": "949dad", "c": "5f6675"}
LEATHER = {"a": "9a6238", "b": "784a28", "c": "54321c"}
PARTS = {
    "iron_shoes": ("horseshoes", IRON | {"x": "949dad", "y": "5f6675", "z": "3a3f4a"}),
    "spiked_shoes": ("horseshoes", {"a": "949dad", "b": "5f6675", "c": "3a3f4a", "x": "ffffff", "y": "dfe5ee", "z": "e8433f"}),
    "light_shoes": ("horseshoes", {"a": "e8ffff", "b": "9adcf0", "c": "5aa0c8", "x": "ffffff", "y": "c4f0ff", "z": "2a6f94"}),
    "diamond_shoes": ("horseshoes", {"a": "ffffff", "b": "5cc8ee", "c": "2a6f94", "x": "ffffff", "y": "5cc8ee", "z": "dfe5ee"}),
    "racing_saddle": ("saddle", {"a": "ff8a78", "b": "e8433f", "c": "8f1f22", "x": "ffffff", "y": "dfe5ee", "z": "949dad"}),
    "war_saddle": ("saddle", LEATHER | {"x": "dfe5ee", "y": "949dad", "z": "ffd24a"}),
    "comfortable_saddle": ("saddle", {"a": "c8a0ff", "b": "8a60c0", "c": "5b3a94", "x": "ffe68a", "y": "ffd24a", "z": "949dad"}),
    "leather_bridle": ("bridle", LEATHER | {"x": "c9822f", "y": "949dad", "z": "5f6675"}),
    "spurs": ("bridle", LEATHER | {"x": "e8433f", "y": "ffd24a", "z": "e8433f"}),
    "silver_bridle": ("bridle", {"a": "ffffff", "b": "c8d0dc", "c": "949dad", "x": "5cc8ee", "y": "ffffff", "z": "5cc8ee"}),
    "leather_barding": ("barding", LEATHER | {"x": "c9822f", "y": "9a6238"}),
    "steel_barding": ("barding", IRON | {"x": "ffffff", "y": "949dad"}),
    "spiked_barding": ("barding", {"a": "5f6675", "b": "3a3f4a", "c": "22252c", "x": "e8433f", "y": "dfe5ee"}),
    "braided_mane": ("mane", {"a": "c9822f", "b": "784a28", "x": "ffd24a", "y": "c9822f"}),
    "wind_ribbons": ("mane", {"a": "ffffff", "b": "c6efe6", "x": "7fe0d0", "y": "3a9a90"}),
    "battle_banner": ("mane", {"a": "c9822f", "b": "784a28", "x": "ff6a5a", "y": "8f1f22"}),
    "charm_endurance": ("charm", {"a": "b8f0a0", "b": "6fd455", "c": "2f7a2a", "x": "ffffff", "y": "d6ff8a", "k": "c9822f"}),
    "charm_wings": ("charm", {"a": "e8ffff", "b": "9adcf0", "c": "3a86c0", "x": "ffffff", "y": "ffffff", "k": "c9822f"}),
    "charm_luck": ("charm", {"a": "ffe68a", "b": "e0b040", "c": "9a6a24", "x": "6fd455", "y": "2f7a2a", "k": "c9822f"}),
    "charm_force": ("charm", {"a": "ff8a78", "b": "e8433f", "c": "8f1f22", "x": "ffe680", "y": "ff8a30", "k": "c9822f"}),
}


def make_icon(name, shape, colors):
    rows = SHAPES[shape].split()
    assert all(len(row) == len(rows[0]) for row in rows), (shape, [len(row) for row in rows])
    left, top = (16 - len(rows[0])) // 2, (16 - len(rows)) // 2
    pixels = {(left + x, top + y): pixel for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel != "."}
    image = Image.new("RGBA", (16, 16))
    for x, y in pixels:
        for near in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if near not in pixels:
                put(image, *near, rgb("1b1d23"))
    for (x, y), pixel in pixels.items():
        put(image, x, y, rgb(colors[pixel]))
    image.save(HORSES / "part_icons" / f"{name}.png")


if __name__ == "__main__":
    (HORSES / "part_icons").mkdir(parents=True, exist_ok=True)
    (HORSES / "items").mkdir(exist_ok=True)
    for drawing in (HORSE, SADDLED):
        assert len({len(row) for row in drawing.split()}) == 1, [len(row) for row in drawing.split()]
    for breed_name in BREEDS:
        has_coils = breed_name == "coil"
        save_animations(breed_name, make_animations(lambda legs, **kw: draw_frame(breed_name, legs, **kw), has_coils))
        for element_name in ELEMENTS:
            suffix = f"_{element_name}" if element_name else ""
            make_item(breed_name, element_name).save(HORSES / "items" / f"{breed_name}{suffix}.png")
    for element_name in ELEMENTS:
        suffix = f"_{element_name}" if element_name else ""
        # Has to move together with the horse.
        blanket_frames = make_animations(lambda legs, body_y=0, **kw: draw_saddle(element_name, body_y), True)
        save_animations(f"blanket{suffix}", blanket_frames)
    save_animations("foal", make_foal(), "fly")
    make_effects()
    for part_name, (part_shape, part_colors) in PARTS.items():
        make_icon(part_name, part_shape, part_colors)
