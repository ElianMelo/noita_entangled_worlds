"""Draws the animals of druids, their staffs, what their attacks look like, and the bars for their health.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

import math
import random
from pathlib import Path

from make_class_art import ELEMENTS, rgb
from make_horse_art import draw_line, put, step
from PIL import Image, ImageDraw

CLASSES = Path("quant.ew/files/system/classes")
FORMS = CLASSES / "forms"
W, H = 52, 40
# The player is in the middle, their feet are on the ground. druid.lua puts this point there.
MIDDLE, GROUND = 26, 34

WOOD = {"a": "9a6238", "b": "784a28", "c": "4a2c18"}


def stamp(image, drawing, left, top, colors):
    for y, row in enumerate(drawing.split()):
        for x, pixel in enumerate(row):
            if pixel != ".":
                put(image, left + x, top + y, rgb(colors[pixel]))


def draw_leg(image, x, y, leg, colors, width, is_far):
    """`leg` has the position of the foot from the hip, how high it's lifted, and how far the knee is bent."""
    foot_x, lift, bend = leg
    color = rgb(colors["D" if is_far else "C"])
    foot = (x + foot_x, GROUND - 1 - lift)
    knee = ((x + foot[0]) / 2 + bend, (y + foot[1]) / 2)
    # Lines are only as wide as this from left to right, so legs that go to the side need several of them.
    is_flat = abs(foot_x) > abs(foot[1] - y)
    for i in range(max(1, width - 1) if is_flat else 1):
        draw_line(image, x, y - i, knee[0], knee[1] - i, color, width)
        draw_line(image, knee[0], knee[1] - i, foot[0], foot[1] - i, color, width)
    # The paw is a bit longer than the leg.
    draw_line(image, *foot, foot[0] + 1, foot[1], rgb(colors["D" if is_far else "P"]), width)


# Animals with four legs that run. The body doesn't have legs, tail and head, those move on their own.
#   left: first column of the body, from MIDDLE
#   legs: how long they are, and their `width`
#   hips: two at the back and two at the front, the ones further away are darker
#   neck: where the picture of the head starts, from the top left corner of the body
#   tail: where it starts, and its length
FOUR_LEGS = {
    "wolf": {
        "colors": {"L": "aeb8c8", "C": "7f8a9e", "D": "4f586c", "K": "343a4a", "W": "e4e8f0", "P": "b8c0ce",
                   "E": "ffd24a", "N": "20232c", "M": "c8404a", "T": "ffffff"},
        "body": """
.............LLL..
..LLLLLLLLLLLCCLL.
.LCCCCCCCCCCCCCCCL
LCCCCCCCCCCCCCCCCC
CCCCCCDDDDCCCCCCCW
.DCCCD....DDCCCWW.
..DDD.......DDDW..""",
        "left": -10,
        "legs": 6,
        "width": 2,
        "hips": [(-8, True), (-6, False), (4, True), (6, False)],
        "neck": (12, -5),
        "tail": ((-9, 2), 8, 2),
        "heads": {
            "normal": """
..K..K.....
..CK.CK....
..LCCCC....
.LCCCCCC...
LLCCCECCCC.
LCCCCCCCCCN
WCCCCWWWWW.
.WWWWWW....""",
            "open": """
..K..K.....
..CK.CK....
..LCCCCCC..
.LCCCECCCCN
LLCCCCCCTT.
LCCCCMMM...
WCCCCMMMMT.
.WWWWCCCC..""",
            "up": """
........NC.
.......TCC.
......TCCC.
.....MCCC..
KK..WCECC..
.CCCCCCCC..
..LCCCCC...
.LLCCCC....
.LCCCC.....""",
        },
    },
    "panther": {
        "colors": {"L": "5a5276", "C": "322c46", "D": "1d1929", "K": "120f1a", "W": "6e6690", "P": "473f60",
                   "E": "9aff5a", "N": "0c0a12", "M": "c8404a", "T": "ffffff"},
        "body": """
..LLLLL.......LLL..
.LCCCCCLLLLLLLCCCL.
LCCCCCCCCCCCCCCCCCL
CCCCCCCCCCCCCCCCCCC
DCCCCDDDDDDDCCCCCCD
.DDDD.......DDDDDD.""",
        "left": -11,
        "legs": 6,
        "width": 2,
        "hips": [(-9, True), (-7, False), (5, True), (7, False)],
        "neck": (14, -3),
        "tail": ((-10, 1), 13, 1),
        "heads": {
            "normal": """
.KK.KK..
.CCCCCC.
LCCCCECC
LCCCCCCN
CCCCCWWW
.DDDDDD.""",
            "open": """
.KK.KK...
.CCCCCCC.
LCCCCECCN
LCCCCCTT.
CCCCMMM..
.DDCMMT..
...DDD...""",
        },
    },
    "bear": {
        "colors": {"L": "a87848", "C": "7c5230", "D": "4e3220", "K": "38241a", "W": "d0a070", "P": "4e3220",
                   "E": "18120e", "N": "18120e", "M": "c8404a", "T": "ffffff"},
        "body": """
..............LLLLL...
....LLLLLLLLLLCCCCCL..
..LLCCCCCCCCCCCCCCCCL.
.LCCCCCCCCCCCCCCCCCCCL
LCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCC
CCCCCCCCCCCCCCCCCCCCCC
DCCCCCCCCCCCCCCCCCCCCD
DCCCCCCDDDDDDCCCCCCCD.
.DDCCDDDDDDDDDDCCCDD..""",
        "left": -13,
        "legs": 6,
        "width": 4,
        "hips": [(-10, True), (-7, False), (3, True), (6, False)],
        "neck": (16, -2),
        "tail": ((-13, 3), 1, 2),
        "heads": {
            "normal": """
.CC..CC....
.CDCCDC....
.LCCCCCC...
LCCCCECCC..
CCCCCCCWWN.
CCCCCCWWWW.
DCCCCCDDD..
.DDCCC.....""",
            "open": """
.CC..CC....
.CDCCDCC...
.LCCCECCWN.
LCCCCCCWWW.
CCCCCCTMT..
CCCCCMMM...
DCCCCWWTW..
.DDCCCWW...""",
        },
    },
}

# The bear on its hind legs, it looks the same during the roar and before the slam.
BEAR_UP = """
...........CC..CC....
...........CDCCDCC...
...........LCCCECCWN.
..........LCCCCCCWWW.
..........CCCCCCTMT..
.........LCCCCCMMMM..
.PP.....LCCCCCCWWTW..
.CCC...LLCCCCCCCWW...
.CCCC.LLCCCCCCCD.....
..CCCCLCCCWWCCCCC.PP.
...CCCCCCWWWWCCCCCCCP
....DCCCCWWWWWCCCCCC.
.....CCCCWWWWWCCCDD..
.....CCCCWWWWWCCC....
....LCCCCWWWWWCCC....
....LCCCCCWWWWCCC....
....LCCCCCWWWCCCC....
....CCCCCCCWCCCCC....
....CCCCCCCCCCCCD....
....CCCCCCCCCCCCD....
....DCCCCCDCCCCCD....
.....CCCCD.DCCCC.....
.....CCCCD.DCCCC.....
.....CCCC...CCCC.....
.....CCCC...CCCC.....
.....PPPPP..PPPPP...."""


def draw_tail(image, x, y, length, width, swing, colors):
    """`swing` is from -1, down, to 1, up."""
    points = [(x, y)]
    if length < 3:
        swing = 0
    for i in range(1, length + 1):
        part = i / length
        points.append((x - i * (0.9 - 0.25 * part), y + math.sin(part * 2.2) * 3 * (0.5 - swing) - swing * part * 5))
    for i, (px, py) in enumerate(points):
        color = "D" if i > length * 0.75 else "C"
        draw_line(image, px, py, px, py + (width - 1 if i < length - 1 else 0), rgb(colors[color]))


def draw_runner(name, legs, body_y=0, head="normal", head_x=0, head_y=0, tail=0.0, blink=False):
    animal = FOUR_LEGS[name]
    colors = dict(animal["colors"])
    if blink:
        colors["E"] = colors["C"]
    image = Image.new("RGBA", (W, H))
    rows = animal["body"].split()
    bottom = GROUND - animal["legs"]
    top, left = bottom - len(rows) + body_y, MIDDLE + animal["left"]
    (tail_x, tail_y), length, width = animal["tail"]

    def draw_legs(is_far):
        for (x, hip_is_far), leg in zip(animal["hips"], legs):
            if hip_is_far == is_far:
                draw_leg(image, MIDDLE + x, bottom - 1 + body_y, leg, colors, animal["width"], is_far)

    draw_legs(True)
    draw_tail(image, MIDDLE + tail_x, top + tail_y, length, width, tail, colors)
    stamp(image, animal["body"], left, top, colors)
    draw_legs(False)
    neck_x, neck_y = animal["neck"]
    stamp(image, animal["heads"][head], left + neck_x + head_x, top + neck_y + head_y, colors)
    return image


def draw_bear_up(shift):
    image = Image.new("RGBA", (W, H))
    rows = BEAR_UP.split()
    stamp(image, BEAR_UP, MIDDLE - 10 + shift, GROUND - len(rows), FOUR_LEGS["bear"]["colors"])
    return image


def make_runner(name):
    still = [(0, 0, 0)] * 4
    is_bear = name == "bear"

    def draw(legs, **values):
        return draw_runner(name, legs, **values)

    stand = [
        draw(still, tail=(0, 0.1, 0.3, 0.4, 0.3, 0.1)[i], blink=i == 3, head_y=1 if i in (2, 3) else 0)
        for i in range(6)
    ]
    walk, run = [], []
    for i in range(6):
        phase = i / 6
        legs = [step(phase + offset, 3, 2) for offset in (0, 0.5, 0.75, 0.25)]
        walk.append(draw(legs, tail=0.2 * math.sin(phase * 2 * math.pi), head_y=i % 3 == 1))
        # Hind legs and front legs go together, the back bends.
        legs = [step(phase + offset, 5 if is_bear else 7, 3) for offset in (0, 0.12, 0.5, 0.62)]
        body_y = -1 if i in (2, 3) else 1 if i == 5 else 0
        run.append(draw(legs, body_y=body_y, tail=0.7, head_x=1, head_y=2 if name == "panther" else 1))
    jump = [draw([(-4, 2, -1), (-3, 1, -1), (4, 4, 2), (5, 3, 2)], tail=0.5 + 0.1 * i, head_y=-1) for i in range(2)]
    crouch = [draw([(-2, 0, -2), (-1, 0, -2), (2, 0, 2), (3, 0, 2)], body_y=2, tail=0.5, head_y=2)]
    leap = [draw([(-9, 3, 0), (-10, 1, 0), (8, 5, 0), (9, 3, 0)], head="open", head_x=1, tail=0.6)]
    if is_bear:
        attack = [draw([(-2, 0, 0), (-1, 0, 0), (0, 0, 0), (9, 7, 1)], head="open", head_x=1)]
        special = [draw_bear_up(shift) for shift in (0, 0, 1, 1)]
    elif name == "wolf":
        attack = [draw([(-3, 0, 0), (-2, 0, 0), (3, 0, 0), (4, 0, 0)], head="open", head_x=2, tail=0.5)]
        special = [draw(still, head="up", head_x=1, head_y=-3 + i % 2, tail=-0.2) for i in range(2)]
    else:
        attack = [
            draw([(-3, 0, 0), (-2, 0, 0), (2, 0, 0), (9, 5, 1)], head="open", head_x=1, tail=0.6),
            draw([(-3, 0, 0), (-2, 0, 0), (9, 6, 1), (3, 0, 0)], head="open", head_x=1, tail=0.6),
        ]
        special = crouch
    return {
        "stand": (stand, 0.28),
        "walk": (walk, 0.09),
        "run": (run, 0.055),
        "jump": (jump, 0.12),
        "crouch": (crouch, 1),
        "attack": (attack, 0.06),
        "leap": (leap, 1),
        "special": (special, 0.12),
    }


BAT = {"N": "2a1a3a", "L": "9a7ab0", "C": "6a4a84", "D": "432c58", "K": "2a1a3a", "E": "ffe040", "T": "ffffff", "M": "e04a6a",
       "W": "c8a8d8", "S": "7c4a6a", "s": "5a3450"}
BAT_FACE = """
K.......K
KC.....CK
CMC...CMC
.CCCCCCC.
.CECCCEC.
.CCCDCCC.
.WTWWWTW.
LCWWWWWCD
LCWWWWWCD
.CCWWWCD.
..CCCCD..
...K.K..."""
BAT_SCREAM = """
K.......K
KC.....CK
CMC...CMC
.CCCCCCC.
.CECCCEC.
.CTMMMTC.
.CMMMMMC.
LCTMMMTCD
LCWWWWWCD
.CCWWWCD.
..CCCCD..
...K.K..."""
# Folded wings, it only does that on the ground.
BAT_SITS = """
...K.....K...
...KC...CK...
...CMC.CMC...
...CCCCCCC...
..KCECCCECK..
.KSCCCDCCCSK.
KSSCWTWTWCSSK
KSsCWWWWWCsSK
KSsCCWWWCCsSK
KssKCCCCCKssK
KsK.KCCDK.KsK
KK...K.K...KK"""
BAT_DIVES = """
sSS..................
KsSSSS...............
.KKsSSSSS.....KK.....
...KKsSSSSS..KCMK....
.....KKsSSSSCCCCMCK..
CC.....KKSSCCCCCCCCC.
.CCDDCCCCCCCCCCCCECCN
...DCCWWWWWWWCCCCCCTT
.....KKSSSWWWWWWCCMM.
...KKsSSSSSDDWWWWTT..
.KKsSSSSS..KK........
KsSSSS...............
sSS.................."""


def draw_wing(image, x, y, turn, lift):
    """`lift` is 1 if the wing is up and -1 if it's down."""
    draw = ImageDraw.Draw(image)
    wrist = (x + turn * 8, y - 7 * lift - 1)
    tip = (x + turn * 17, y - 5 * lift + 2 - 2 * abs(lift))
    edge = [
        (x + turn * 14, y + 4 - 4 * lift),
        (x + turn * 11, y + 4 - 3 * lift),
        (x + turn * 8, y + 7 - 3 * lift),
        (x + turn * 5, y + 5 - lift),
        (x + turn * 2, y + 7),
    ]
    draw.polygon([(x, y), wrist, tip, *edge], fill=rgb(BAT["S"]))
    for point in (edge[0], edge[2]):
        draw_line(image, *wrist, *point, rgb(BAT["s"]))
    draw_line(image, x, y, *wrist, rgb(BAT["K"]))
    draw_line(image, *wrist, *tip, rgb(BAT["K"]))
    put(image, round(wrist[0]), round(wrist[1]) - 1, rgb(BAT["W"]))


def make_bat():
    def fly(lift, drawing=BAT_FACE):
        image = Image.new("RGBA", (W, H))
        body_y = GROUND - 14 - round(1.4 * -lift)
        for turn in (-1, 1):
            draw_wing(image, MIDDLE + turn * 3, body_y + 7, turn, lift)
        stamp(image, drawing, MIDDLE - 4, body_y, BAT)
        return image

    def sit(y, blink=False):
        image = Image.new("RGBA", (W, H))
        colors = BAT | ({"E": BAT["C"]} if blink else {})
        stamp(image, BAT_SITS, MIDDLE - 6, GROUND - 12 + y, colors)
        return image

    dive = Image.new("RGBA", (W, H))
    stamp(dive, BAT_DIVES, MIDDLE - 11, GROUND - 13, BAT)
    lifts = [math.cos(i / 6 * 2 * math.pi) for i in range(6)]
    return {
        "stand": ([sit(0), sit(0), sit(0), sit(0, True)], 0.3),
        "walk": ([sit(0), sit(-1)], 0.1),
        "run": ([fly(lift) for lift in lifts], 0.05),
        "jump": ([fly(lift) for lift in lifts], 0.05),
        "crouch": ([sit(0)], 1),
        "attack": ([dive], 1),
        "leap": ([dive], 1),
        "special": ([fly(0.8, BAT_SCREAM), fly(0.5, BAT_SCREAM)], 0.06),
    }


SPIDER = {"L": "9cc474", "C": "527040", "D": "31462a", "K": "1c2818", "E": "ff5a4a", "T": "f4f8e0", "R": "f0c848",
          "H": "7a9a5a", "h": "5a7848"}
SPIDER_BODY = """
...LLLLL.............
..LCCRCCL............
.LCCRRRCCD...........
LCCCCRCCCCD..LLLL....
CCCCRRRCCCDDLHHHHL...
CCCCCRCCCCDDHHHEHEH..
DCCCCCCCCDDDHHHHEHE..
.DCCCCCCD..DhHHHHHh..
..DDDDDD....hhhThTh.."""
SPIDER_OPEN = """
...LLLLL.............
..LCCRCCL....LLLL....
.LCCRRRCCD..LHHHHL...
LCCCCRCCCCDDHHHEHEH..
CCCCRRRCCCDDHHHHEHE..
CCCCCRCCCCDDhHHHHHHH.
DCCCCCCCCDD.hhhhKKTT.
.DCCCCCCD.....hhKK...
..DDDDDD.......TT...."""


def make_spider():
    # Hip and foot of the legs of one side, from MIDDLE.
    legs = [(-1, -14), (0, -7), (1, 6), (2, 13)]

    def draw(phase=None, body_y=0, drawing=SPIDER_BODY, reach=1.0, lift=0, blink=False):
        image = Image.new("RGBA", (W, H))
        colors = SPIDER | ({"E": SPIDER["D"]} if blink else {})
        hip_y = GROUND - 7 + body_y

        def draw_legs(is_far):
            for i, (hip, foot) in enumerate(legs):
                foot_x, foot_lift = foot * reach + (1.5 if is_far else 0), lift
                if phase is not None:
                    moved, up, _ = step(phase + (i % 2) * 0.5 + (0.25 if is_far else 0), 3, 3)
                    foot_x, foot_lift = foot_x + moved, foot_lift + up
                x, y = MIDDLE + hip, hip_y
                foot_x += MIDDLE
                foot_y = GROUND - 1 - foot_lift
                # Knees are higher than the body, the ones in front stay behind the head.
                knee_x, knee_y = (x + foot_x * 1.6) / 2.6, hip_y - 6 + lift * 0.3
                color = rgb(SPIDER["K" if is_far else "D"])
                draw_line(image, x, y, knee_x, knee_y, color)
                draw_line(image, knee_x, knee_y, foot_x, foot_y, color)
                put(image, round(knee_x), round(knee_y), rgb(SPIDER["C" if is_far else "R"]))

        draw_legs(True)
        draw_legs(False)
        stamp(image, drawing, MIDDLE - 11, GROUND - 12 + body_y, colors)
        return image

    walk = [draw(i / 6, body_y=i % 3 == 1) for i in range(6)]
    return {
        "stand": ([draw(body_y=i in (2, 3), blink=i == 5) for i in range(6)], 0.25),
        "walk": (walk, 0.06),
        "run": (walk, 0.035),
        "jump": ([draw(reach=0.8, lift=-2, body_y=-1), draw(reach=0.75, lift=-1, body_y=-1)], 0.12),
        "crouch": ([draw(body_y=1)], 1),
        "attack": ([draw(drawing=SPIDER_OPEN, body_y=-1)], 1),
        "leap": ([draw(reach=0.6, lift=3, drawing=SPIDER_OPEN)], 1),
        "special": ([draw(drawing=SPIDER_OPEN)], 1),
    }


FROG = {"L": "a0e060", "C": "5cb040", "D": "34782c", "K": "1e4a1e", "W": "e8f0a0", "E": "201810", "Y": "ffd040",
        "M": "e05a7a", "O": "e88a30"}
FROG_SITS = """
...........YYY...
...........YEY...
.......LLLLCCCC..
.....LLCCCCCCCCC.
...LLCCOCCCCCCCCC
..LCCCCCCCOCCDDDD
.LCOCCCCCCCCWWWWW
.CCCCDDDCCCCWWWW.
CCCDCCCCDCCWWWW..
CCDCCCCCCDCWCC...
DCCCCCCCDDDDCC...
.DDDDDDCCC..CCC.."""
FROG_PUFFS = """
...........YYY...
...........YEY...
.......LLLLCCCC..
.....LLCCCCCCCCC.
...LLCCOCCCCCCCCC
..LCCCCCCCOCCDDDD
.LCOCCCCCCCCWWWWW
.CCCCDDDCCCCWWWWW
CCCDCCCCDCCWWWWWW
CCDCCCCCCDCWWWWW.
DCCCCCCCDDDDCC...
.DDDDDDCCC..CCC.."""
FROG_OPEN = """
............YYY..
............YEY..
.......LLLLCCCCC.
.....LLCCCCCCCCCC
...LLCCOCCCCCDDDD
..LCCCCCCCOCDMMM.
.LCOCCCCCCCCMMM..
.CCCCDDDCCCCWWWWW
CCCDCCCCDCCWWWW..
CCDCCCCCCDCWCC...
DCCCCCCCDDDDCC...
.DDDDDDCCC..CCC.."""
FROG_JUMPS = """
...................YYY.
...................YEY.
..............LLLLCCCC.
...........LLLCCCCCCCCC
.........LCCOCCCCCCCCDD
.......LCCCCCCOCCWWWWW.
......CCCCCCCCCWWWWCC..
....DCCCCDCWWWWWW..CC..
..DCCCDD...CC.......CC.
.CCDD.......CC.........
DCC....................
CC....................."""


def make_frog():
    def draw(drawing, x=-8, y=0, blink=False):
        image = Image.new("RGBA", (W, H))
        colors = FROG | ({"E": FROG["C"], "Y": FROG["C"]} if blink else {})
        stamp(image, drawing, MIDDLE + x, GROUND - 12 + y, colors)
        return image

    sits, puffs, jumps = draw(FROG_SITS), draw(FROG_PUFFS), draw(FROG_JUMPS, -11)
    return {
        "stand": ([sits, puffs, sits, puffs, sits, draw(FROG_SITS, blink=True)], 0.3),
        "walk": ([sits, draw(FROG_SITS, y=-1)], 0.1),
        "run": ([sits, draw(FROG_SITS, y=-1)], 0.07),
        "jump": ([jumps], 1),
        "crouch": ([sits], 1),
        "attack": ([draw(FROG_OPEN)], 1),
        "leap": ([jumps], 1),
        "special": ([puffs], 1),
    }


MOLE = {"L": "8a7668", "C": "5e4c44", "D": "3c302c", "K": "241c1a", "N": "ff9aa0", "P": "f0b0a0", "T": "fff0e0",
        "E": "100c0c", "W": "b0a090"}
MOLE_BODY = """
......LLLLLL........
...LLLCCCCCCLL......
..LCCCCCCCCCCCLL....
.LCCCCCCCCCCCCCCLL..
LCCCCCCCCCCCCCECCCN.
CCCCCCCCCCCCCCCCCCNN
DCCCCCCCCCCCCCCWWWW.
.DDCCCCCCCCDDDDD....
...DDDDDDDD........."""
CLAW = """
PPP..
PPPPT
PPPT.
.PPPT
..T.."""


def make_mole():
    def draw(legs, front, body_y=0, blink=False):
        image = Image.new("RGBA", (W, H))
        colors = MOLE | ({"E": MOLE["C"]} if blink else {})
        top = GROUND - 11 + body_y
        # A short tail.
        draw_line(image, MIDDLE - 13, top + 5, MIDDLE - 10, top + 6, rgb(MOLE["P"]))
        far, near = front
        # Arms.
        shoulder_y = top + 6
        for i in range(2):
            draw_line(image, MIDDLE + 5, shoulder_y + i, MIDDLE + 6 + far[0], top + 8 + far[1] + i, rgb(MOLE["K"]), 2)
        stamp(image, CLAW, MIDDLE + 5 + far[0], top + 6 + far[1], {"P": "b87870", "T": "c8b8a8"})
        stamp(image, MOLE_BODY, MIDDLE - 11, top, colors)
        for x, leg in zip((-7, -4), legs):
            draw_line(image, MIDDLE + x + leg, GROUND - 2, MIDDLE + x + leg + 2, GROUND - 2, rgb(MOLE["P"]))
            draw_line(image, MIDDLE + x + leg, GROUND - 1, MIDDLE + x + leg + 3, GROUND - 1, rgb(MOLE["P"]))
        for i in range(2):
            draw_line(image, MIDDLE + 1, shoulder_y + i, MIDDLE + 2 + near[0], top + 8 + near[1] + i, rgb(MOLE["D"]), 2)
        stamp(image, CLAW, MIDDLE + 1 + near[0], top + 6 + near[1], MOLE)
        return image

    walk = []
    for i in range(6):
        swing = [round(step(i / 6 + offset, 2, 1)[0]) for offset in (0, 0.5)]
        up = [-round(step(i / 6 + offset, 2, 2)[1]) for offset in (0.5, 0)]
        walk.append(draw(swing, ((swing[1], up[0]), (swing[0], up[1])), body_y=i % 3 == 1))
    dig = [
        draw((0, 0), ((6, -4), (4, 0))),
        draw((-1, 1), ((5, -1), (7, -5))),
        draw((0, 0), ((8, 0), (6, -3))),
        draw((1, -1), ((7, -5), (3, 0))),
    ]
    rest = ((0, 0), (0, 0))
    return {
        "stand": ([draw((0, 0), rest, blink=i == 3, body_y=i in (2, 3)) for i in range(6)], 0.28),
        "walk": (walk, 0.09),
        "run": (walk, 0.05),
        "jump": ([draw((-1, -1), ((3, -2), (3, -1)))], 1),
        "crouch": ([draw((0, 0), rest, body_y=1)], 1),
        "attack": (dig, 0.035),
        "leap": (dig, 0.05),
        "special": (dig, 0.05),
    }


TURTLE = {"L": "d0b060", "C": "9a7a3a", "D": "5e4a28", "K": "3a2e1c", "G": "7ac070", "g": "4a8a4c", "h": "2c5a34",
          "E": "141210", "W": "c0e0a0"}
TURTLE_SHELL = """
......LLLLLL......
....LLCCDCCCLL....
...LCCCDLDCCCCL...
..LCCDDLCCDDCCCL..
.LCCDLCCCCCLDCCCL.
.CCCDCCCCCCCDCCCC.
LCDDCDCCCCCDCDDCCL
CDCCCCDDDDDCCCCDCC
KDDDDDDDDDDDDDDDDK
.WWWWWWWWWWWWWWWW."""
TURTLE_HEAD = """
.GGGG..
GGGGGG.
GgGGEGG
gGGGGGG
ggGGWWW
.ggggg."""
# Only the shell, its middle is where animals turn around.
TURTLE_HIDES = """
.....LLLLLL.....
...LLCCDCCCLL...
..LCCCDLDCCCCL..
.LCCDDLCCDDCCCL.
LCCDLCCCCCLDCCCL
LCCDCCCCCCCDCCCC
CDDCDCCCCCDCDDCC
DCCCCDDDDDCCCCDD
KDDDDDDDDDDDDDDK
KWWWWWWWWWWWWWWK
.KWWKKWWWWKKWWK.
..KKKKKKKKKKKK.."""


def make_turtle():
    def draw(legs, head=(0, 0), body_y=0, blink=False):
        image = Image.new("RGBA", (W, H))
        colors = TURTLE | ({"E": TURTLE["G"]} if blink else {})
        top = GROUND - 13 + body_y
        draw_line(image, MIDDLE - 12, top + 9, MIDDLE - 9, top + 8, rgb(TURTLE["g"]))
        for (x, is_far), (foot, lift, _) in zip([(-7, True), (-5, False), (4, True), (6, False)], legs):
            color = rgb(TURTLE["h" if is_far else "g"])
            draw_line(image, MIDDLE + x, top + 9, MIDDLE + x + foot, GROUND - 1 - lift, color, 3)
            draw_line(image, MIDDLE + x + foot, GROUND - 1 - lift, MIDDLE + x + foot + 1, GROUND - 1 - lift, color, 3)
        stamp(image, TURTLE_HEAD, MIDDLE + 7 + head[0], top + 1 + head[1], colors)
        stamp(image, TURTLE_SHELL, MIDDLE - 10, top, colors)
        return image

    still = [(0, 0, 0)] * 4
    walk = []
    for i in range(6):
        legs = [step(i / 6 + offset, 2, 2) for offset in (0, 0.5, 0.75, 0.25)]
        walk.append(draw(legs, head=(i % 3 == 1, 0)))
    hides = Image.new("RGBA", (W, H))
    stamp(hides, TURTLE_HIDES, MIDDLE - 8, GROUND - 12, TURTLE)
    return {
        "stand": ([draw(still, head=(0, i in (2, 3)), blink=i == 3) for i in range(6)], 0.35),
        "walk": (walk, 0.12),
        "run": (walk, 0.08),
        "jump": ([draw([(-2, 0, 0), (-2, 0, 0), (2, 0, 0), (2, 0, 0)], head=(1, -1), body_y=-1)], 1),
        "crouch": ([draw(still, head=(-3, 1), body_y=1)], 1),
        "attack": ([hides], 1),
        "leap": ([hides], 1),
        "special": ([hides], 1),
    }


def make_spirit(animations):
    """The wolves that answer a howl: the same picture in the colors of ghosts."""
    result = {}
    for name in ("stand", "run", "jump"):
        images, wait = animations[name]
        changed = []
        for image in images:
            image = image.copy()
            for x in range(W):
                for y in range(H):
                    red, green, blue, alpha = image.getpixel((x, y))
                    if alpha > 0:
                        light = (red + green + blue) / 3
                        color = [min(255, round(base + light * 0.55)) for base in (40, 140, 110)]
                        image.putpixel((x, y), (*color, alpha))
            changed.append(image)
        result[name] = (changed, wait)
    return result


def save_animations(name, animations):
    frames = max(len(images) for images, _ in animations.values())
    # There is one empty pixel between the frames.
    sheet = Image.new("RGBA", (frames * (W + 1), len(animations) * (H + 1)))
    lines = [
        f'<Sprite filename="mods/{FORMS.as_posix()}/{name}.png" offset_x="{MIDDLE}" offset_y="{GROUND}" '
        'default_animation="stand">'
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
    sheet.save(FORMS / f"{name}.png", optimize=True)
    (FORMS / f"{name}.xml").write_text("\n".join(lines), newline="\n")


# What the staffs look like: the head of the animal on a piece of wood. The letters are the ones of the animal.
STAFF_HEADS = {
    "wolf": ("wolf", """
..K..K....
..CK.CK...
.LCCCCC...
LLCCECCCC.
LCCCCCCCCN
WCCCWWWWW.
.WWWWW...."""),
    "bear": ("bear", """
.CC..CC...
.CDCCDC...
.LCCCCCC..
LCCCECCC..
CCCCCCWWN.
CCCCCWWWW.
.DCCCDDD.."""),
    "bat": (BAT, """
K......K..
KC....CK..
CMC..CMC..
.CCCCCC...
.CECCEC...
.CCDDCC...
.WTWWTW..."""),
    "spider": (SPIDER, """
D..D..D..D
.D..DD..D.
..CLLLLC..
DDCECCECDD
..CCEECC..
.DCCCCCCD.
D..T..T..D"""),
    "frog": (FROG, """
.YYY..YYY.
.YEY..YEY.
.CCCLLCCC.
LCCCCCCCCC
CDDDDDDDDC
CCWWWWWWCC
.CCWWWWCC."""),
    "mole": (MOLE, """
..LLLL....
.LCCCCLL..
LCCCCCCCL.
CCCCCECCCN
CCCCCCCCNN
DCCCCWWWW.
.DDDDDD..."""),
    "panther": ("panther", """
.KK...KK..
.KLCCCLK..
.CCCCCCC..
LCECCCECC.
LCCCCCCCC.
CCCWNWCCC.
.DWWWWWD.."""),
    "turtle": (TURTLE, """
..GGGGG...
.GGGGGGG..
GGGGGEGGG.
gGGGGGGGGG
ggGGGGWWW.
.gggGGGGG.
..ggggg..."""),
}
STAFF = """
.........
.........
.aa......
abba..aaa
bcmmbbbbb
.cmdccccc
..cc....."""


def make_staff(name, element):
    colors, head = STAFF_HEADS[name]
    if isinstance(colors, str):
        colors = FOUR_LEGS[colors]["colors"]
    image = Image.new("RGBA", (16, 12))
    light, middle, dark = ("c8f0a0", "6fb050", "3a6a2a") if element == "" else ELEMENTS[element]
    stamp(image, STAFF, 0, 4, WOOD | {"m": middle, "d": dark})
    put(image, 2, 8, rgb(light))
    # Leaves where the head is tied to the wood.
    for x, y, color in ((6, 6, "6fb050"), (7, 5, "a0d870"), (6, 10, "6fb050"), (8, 11, "3a6a2a")):
        put(image, x, y, rgb(color))
    stamp(image, head, 6, 2, colors)
    return image


def make_gem(element):
    light, middle, dark = ("c8f0a0", "6fb050", "3a6a2a") if element == "" else ELEMENTS[element]
    image = Image.new("RGBA", (3, 3))
    for x, y, color in ((1, 0, light), (0, 1, light), (1, 1, middle), (2, 1, dark), (1, 2, dark)):
        put(image, x, y, rgb(color))
    return image


def make_claws():
    """Four scratches, they end as far away from the middle of the left side as the claws hit."""
    size = 40
    image = Image.new("RGBA", (size, size))
    for y in range(size):
        for x in range(size):
            distance = math.hypot(x + 0.5, y + 0.5 - size / 2)
            angle = math.degrees(math.atan2(y + 0.5 - size / 2, x + 0.5))
            if abs(angle) > 30 or distance > size:
                continue
            part = (angle + 30) / 60
            for number in range(4):
                line = size - 1.4 - number * 6.4 - 3 * part
                thickness = 1.7 * math.sin(max(0.0, min(1.0, part)) * math.pi)
                if abs(distance - line) < thickness:
                    image.putpixel((x, y), (255, 240 - number * 12, 225 - number * 25, 235 - number * 40))
    return image


def make_jaws():
    """Two rows of teeth that close, the longest ones are where the bite ends."""
    size = 40
    image = Image.new("RGBA", (size, size))
    for side in (-1, 1):
        for number in range(6):
            angle = side * math.radians(26 - number * 2.4)
            start = 14 + number * 4.6
            x, y = math.cos(angle) * start, size / 2 + math.sin(angle) * start
            length = 5 + number * 1.1
            for i in range(round(length * 2)):
                part = i / (length * 2)
                width = 2.4 * (1 - part)
                for w in range(-2, 3):
                    if abs(w) <= width / 2 + 0.4:
                        px = x + w + part * 2
                        py = y - side * i / 2
                        if math.hypot(px, py - size / 2) <= size:
                            put(image, round(px), round(py), (255, 252, 240, round(240 - 90 * part)))
    return image


def make_sound():
    """A part of a ring, for the cone of the screech."""
    size = 40
    image = Image.new("RGBA", (size, size))
    for y in range(size):
        for x in range(size):
            distance = math.hypot(x + 0.5, y + 0.5 - size / 2)
            angle = abs(math.degrees(math.atan2(y + 0.5 - size / 2, x + 0.5)))
            if angle > 28 or not size - 5 < distance <= size:
                continue
            alpha = round(230 * (1 - (angle / 28) ** 3) * (distance - size + 5) / 5)
            image.putpixel((x, y), (214, 170, 255, alpha))
    return image


def make_ring(color, thickness):
    size = 64
    image = Image.new("RGBA", (size, size))
    for y in range(size):
        for x in range(size):
            distance = math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2)
            if size / 2 - thickness < distance <= size / 2:
                image.putpixel((x, y), (*color, round(230 * (distance - size / 2 + thickness) / thickness)))
    return image


def make_web():
    size = 30
    image = Image.new("RGBA", (size, size))
    middle = size / 2 - 0.5
    color = (232, 238, 236, 220)
    spokes = [i / 8 * 2 * math.pi + 0.2 for i in range(8)]
    for angle in spokes:
        draw_line(image, middle, middle, middle + math.cos(angle) * 14, middle + math.sin(angle) * 14, color)
    for radius in (4, 8, 12):
        for a, b in zip(spokes, spokes[1:] + spokes[:1]):
            draw_line(
                image,
                middle + math.cos(a) * radius,
                middle + math.sin(a) * radius,
                middle + math.cos(b) * radius,
                middle + math.sin(b) * radius,
                (205, 216, 214, 190),
            )
    return image


def make_cloud():
    """Many round clouds inside of a circle, that's exactly where enemies are hurt."""
    size = 80
    image = Image.new("RGBA", (size, size))
    generator = random.Random(7)
    middle = size / 2
    puffs = []
    for _ in range(60):
        angle, distance = generator.random() * 2 * math.pi, 29 * math.sqrt(generator.random())
        puffs.append((middle + math.cos(angle) * distance, middle + math.sin(angle) * distance, generator.uniform(6, 11)))
    for y in range(size):
        for x in range(size):
            strength = 0
            for puff_x, puff_y, radius in puffs:
                near = 1 - math.hypot(x + 0.5 - puff_x, y + 0.5 - puff_y) / radius
                strength = max(strength, near)
            if strength > 0 and math.hypot(x + 0.5 - middle, y + 0.5 - middle) <= middle:
                level = min(3, int(strength * 5))
                color = ("4a7a2a", "6a9a34", "8ab83e", "b0d850")[level]
                image.putpixel((x, y), rgb(color, (120, 160, 190, 210)[level]))
    return image


PICTURES = {
    "drop": ("""
..aab..
aaabbb.
abbbbcc
abbbcc.
..bcc..""", {"a": "f0ffb0", "b": "a0e040", "c": "4a8a20"}),
    "mound": ("""
........abb.........
......aabbbbc.......
....aabbbcbbbcc.....
...abbcbbbbbbbbcc...
..abbbbbbcbbbcbbcc..
.abbcbbbbbbbbbbbbcc.
abbbbbcbbbbcbbbcbbcc
bbbbbbbbbbbbbbbbbbcc""", {"a": "8a6a4a", "b": "644a34", "c": "443022"}),
}
# One pixel wide, they are stretched.
LINES = {
    "thread": ("f4f8f640", "ffffffff", "f4f8f640"),
    "tongue": ("ff9ab0ff", "f0607eff", "b83a58ff"),
}
BARS = {"form": "6fd455", "form_empty": "8a7a6a"}


def make_effects():
    make_claws().save(FORMS / "claws.png")
    make_jaws().save(FORMS / "jaws.png")
    make_sound().save(FORMS / "sound.png")
    make_ring((225, 255, 205), 6).save(FORMS / "ring.png")
    make_ring((176, 142, 104), 9).save(FORMS / "dust_ring.png")
    make_web().save(FORMS / "web.png")
    make_cloud().save(FORMS / "cloud.png")
    for name, (drawing, colors) in PICTURES.items():
        rows = drawing.split()
        assert len({len(row) for row in rows}) == 1, (name, [len(row) for row in rows])
        image = Image.new("RGBA", (len(rows[0]), len(rows)))
        stamp(image, drawing, 0, 0, colors)
        image.save(FORMS / f"{name}.png")
    for name, colors in LINES.items():
        image = Image.new("RGBA", (1, len(colors)))
        for y, color in enumerate(colors):
            put(image, 0, y, tuple(bytes.fromhex(color)))
        image.save(FORMS / f"{name}.png")
    for name, color in BARS.items():
        Image.new("RGBA", (1, 1), rgb(color)).save(CLASSES / "bar" / f"{name}.png")


def make_all():
    animals = {name: make_runner(name) for name in FOUR_LEGS}
    animals |= {
        "bat": make_bat(),
        "spider": make_spider(),
        "frog": make_frog(),
        "mole": make_mole(),
        "turtle": make_turtle(),
    }
    animals["spirit_wolf"] = make_spirit(animals["wolf"])
    return animals


if __name__ == "__main__":
    (FORMS / "items").mkdir(parents=True, exist_ok=True)
    for animal_name, animal_animations in make_all().items():
        save_animations(animal_name, animal_animations)
    for element_name in ELEMENTS:
        suffix = f"_{element_name}" if element_name else ""
        make_gem(element_name).save(FORMS / f"gem{suffix}.png")
        for staff_name in STAFF_HEADS:
            make_staff(staff_name, element_name).save(FORMS / "items" / f"{staff_name}{suffix}.png")
    make_effects()
