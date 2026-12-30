"""Draws the horses that follow players, one picture for every coat.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

import math
from pathlib import Path

from PIL import Image

PETS = Path("quant.ew/files/system/pets")
W, H = 34, 30
# Where the hooves are, in the middle of the horse. pets.lua puts this point on the ground.
MIDDLE, GROUND = 15, 27

# Light, normal and dark coat, mane, and hooves.
COATS = {
    "brown": ("a9703f", "8a5530", "633a20", "2e1c14", "2a2020"),
    "black": ("4c4a58", "34323e", "22212b", "15141b", "0f0e13"),
    "white": ("f7f4ee", "dcd6cc", "aea79c", "c9b98f", "6b6058"),
    "golden": ("f0c468", "d79d3f", "a8712b", "fbf0d0", "4a3524"),
    "grey": ("b9c0c9", "8f98a4", "666e7b", "444b58", "2d313a"),
    "chestnut": ("cc6a3c", "a94b28", "78301a", "e0955a", "33201a"),
}
EYE = "16131a"

# The body without legs, facing right. The upper left corner is at BODY.
BODY = (3, 5)
HORSE = """
....................m.C......
...................mmCCC.....
..................mmCCCCC....
..................mmLCECCC...
.................mmLCCCCCCC..
.................mmLCCDDCCN..
................mmLCCD.DDD...
...............mmLCCCD.......
..tt...LLLLLLLLmLLCCCD.......
.ttDLLLCCCCCCCCCCCCCCD.......
.ttDCCCCCCCCCCCCCCCCCD.......
tt.DCCCCCCCCCCCCCCCCCD.......
tt.DCCCCCCCCCCCCCCCCD........
tt.DDCCCCCCCCCCCCCCDD........
t...DDDDDCCCCCCCDDDD........."""
# Hips of the legs: two at the back and two at the front. The ones further away are darker.
HIPS = [(7, 18, True), (9, 18, False), (18, 18, True), (20, 18, False)]
LEG = 9


def rgb(code, alpha=255):
    return tuple(int(code[i : i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def draw_line(image, x1, y1, x2, y2, color, width=1):
    steps = max(1, round(max(abs(x2 - x1), abs(y2 - y1)) * 2))
    for i in range(steps + 1):
        x, y = x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps
        for dx in range(width):
            px, py = round(x) + dx, round(y)
            if 0 <= px < W and 0 <= py < H:
                image.putpixel((px, py), color)


def draw_leg(image, hip, foot_x, lift, bend, coat, lower):
    hip_x, hip_y, is_far = hip
    light, normal, dark, _, hoof = coat
    color = rgb(dark if is_far else normal)
    hip_y += lower
    foot = (hip_x + foot_x, GROUND - 1 - lift)
    knee = ((hip_x + foot[0]) / 2 + bend, (hip_y + foot[1]) / 2)
    draw_line(image, hip_x, hip_y, *knee, color, 2)
    draw_line(image, *knee, *foot, color, 2)
    draw_line(image, foot[0], foot[1], foot[0], foot[1], rgb(hoof), 2)


def draw_wing(image, angle, coat, is_far):
    """`angle` is 1 if the wing is up, and -1 if it's down."""
    root_x, root_y = (15, 13) if is_far else (14, 14)
    light, normal, dark = rgb("ffffff"), rgb("dfe6f2"), rgb("aab6cc")
    for i in range(9):
        # Feathers, the first ones are the longest.
        length = 11 - i * 0.8
        x = root_x - i * 0.8
        tip_x = x - 4 - i * 0.35
        tip_y = root_y - length * angle
        color = dark if is_far else (light if i % 3 == 0 else normal)
        draw_line(image, x, root_y, tip_x, tip_y, color)


def draw_frame(coat, legs, body_y=0, tail=0, wing=None, blink=False):
    """`legs` has the position of the foot from its hip, how high it's lifted, and how far the knee is bent."""
    image = Image.new("RGBA", (W, H))
    light, normal, dark, mane, _ = coat
    colors = {"L": light, "C": normal, "D": dark, "N": dark, "m": mane, "t": mane, "E": normal if blink else EYE}
    if wing is not None:
        draw_wing(image, wing, coat, True)
    for hip, leg in zip(HIPS, legs):
        if hip[2]:
            draw_leg(image, hip, *leg, coat, body_y)
    for y, row in enumerate(HORSE.split()):
        for x, pixel in enumerate(row):
            if pixel == ".":
                continue
            px, py = BODY[0] + x, BODY[1] + y + body_y
            if pixel == "t":
                # The end of the tail moves the most.
                px += round(tail * max(0, y - 8) / 6)
            if 0 <= px < W and 0 <= py < H:
                image.putpixel((px, py), rgb(colors[pixel]))
    for hip, leg in zip(HIPS, legs):
        if not hip[2]:
            draw_leg(image, hip, *leg, coat, body_y)
    if wing is not None:
        draw_wing(image, wing, coat, False)
    return image


def step(phase, length, height):
    """Position of a foot, it's on the ground for the first half and goes back to the front in the second one."""
    phase %= 1
    if phase < 0.5:
        return length * (1 - 4 * phase), 0, 0
    part = (phase - 0.5) * 2
    return length * (2 * part - 1), height * math.sin(part * math.pi), 1.2 * math.sin(part * math.pi)


def make_animations(coat):
    still = [(0, 0, 0)] * 4
    stand = [
        draw_frame(coat, still),
        draw_frame(coat, still, tail=-1),
        draw_frame(coat, still, tail=-2),
        draw_frame(coat, still, tail=-1, blink=True),
        draw_frame(coat, still),
        draw_frame(coat, still, tail=1),
    ]
    walk, run, fly = [], [], []
    for i in range(6):
        phase = i / 6
        legs = [step(phase + offset, 2.6, 2) for offset in (0, 0.5, 0.75, 0.25)]
        walk.append(draw_frame(coat, legs, tail=round(math.sin(phase * 2 * math.pi))))
        legs = [step(phase + offset, 5.5, 4) for offset in (0, 0.12, 0.5, 0.62)]
        run.append(draw_frame(coat, legs, body_y=-1 if i in (2, 3) else 0, tail=-3))
        wing = math.cos(phase * 2 * math.pi)
        swing = math.sin(phase * 2 * math.pi)
        legs = [(-3 + swing, 2, -1), (-2 - swing, 3, -1), (3 + swing, 3, 1.5), (4 - swing, 4, 1.5)]
        fly.append(draw_frame(coat, legs, body_y=-round(wing) - 1, tail=-2, wing=wing))
    return {"stand": (stand, 0.32), "walk": (walk, 0.09), "run": (run, 0.06), "fly": (fly, 0.08)}


def make_coat(name, coat):
    animations = make_animations(coat)
    frames = max(len(images) for images, _ in animations.values())
    # There is one empty pixel between the frames.
    sheet = Image.new("RGBA", (frames * (W + 1), len(animations) * (H + 1)))
    lines = [
        f'<Sprite filename="mods/quant.ew/files/system/pets/horse_{name}.png" offset_x="{MIDDLE}" '
        f'offset_y="{GROUND}" default_animation="stand">'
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
    sheet.save(PETS / f"horse_{name}.png", optimize=True)
    (PETS / f"horse_{name}.xml").write_text("\n".join(lines), newline="\n")


if __name__ == "__main__":
    PETS.mkdir(parents=True, exist_ok=True)
    for coat_name, colors in COATS.items():
        make_coat(coat_name, colors)
