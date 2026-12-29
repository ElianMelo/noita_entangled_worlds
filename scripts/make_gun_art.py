"""Draws dropped guns that enemies don't have, skins of all of them, and icons of their attachments.

Run it from the root of the repository after changing something here, the results are committed. Needs Pillow.
"""

from pathlib import Path

from PIL import Image

GUN_DROPS = Path("quant.ew/files/system/gun_drops")
GUNS = ["rifle", "shotgun", "sniper", "pistol", "smg", "revolver"]


def rgb(code):
    return tuple(int(code[i : i + 2], 16) for i in (0, 2, 4)) + (255,)


# Colors of the original sprites.
DARK, STEEL, LIGHT = rgb("26282e"), rgb("545a66"), rgb("8e96a4")
WOOD, WOOD_DARK = rgb("784a28"), rgb("54321c")
# How bright a skin should be there. The lens of the sniper rifle isn't here, it's never painted.
SHADES = {DARK: 0, WOOD_DARK: 1, STEEL: 2, WOOD: 2, LIGHT: 3}


# Guns that aren't from the game, in the same style: where the hand is, and the drawing.
NEW_GUNS = {
    "pistol": (
        2,
        """
..........
.slllllllS
.ddssssddd
.nndd.....
.nNd......
.NN.......""",
    ),
    "smg": (
        3,
        """
..............
dddsssssssd...
d.dllllllsSSSl
d.nnddssdd....
d.nN..ds......
..N...ds......""",
    ),
    "revolver": (
        2,
        """
...........d
..dsllllllll
..ssldldddSS
.nndssd.....
.nN.d.......
nNN.........""",
    ),
}
GUN_COLORS = {"d": DARK, "s": STEEL, "S": STEEL, "l": LIGHT, "n": WOOD, "N": WOOD_DARK}


def make_new_guns():
    template = (GUN_DROPS / "rifle_sprite.xml").read_text()
    for name, (grip_x, drawing) in NEW_GUNS.items():
        rows = drawing.split()
        assert len(rows) == 6 and all(len(row) == len(rows[0]) for row in rows), name
        image = Image.new("RGBA", (len(rows[0]), len(rows)))
        for y, row in enumerate(rows):
            for x, pixel in enumerate(row):
                if pixel != ".":
                    image.putpixel((x, y), GUN_COLORS[pixel])
        image.save(GUN_DROPS / f"{name}.png")
        xml = template.replace("rifle.png", f"{name}.png")
        xml = xml.replace('offset_x="4"', f'offset_x="{grip_x}"')
        xml = xml.replace('frame_width="16"', f'frame_width="{image.width}"')
        (GUN_DROPS / f"{name}_sprite.xml").write_text(xml, newline="\n")


def camo(x, y, shade, color):
    patch = (x // 3 + (x + 2 * y) // 4 + y // 2) % 3
    dark = ["23291a", "2e2a1c", "1f2418"]
    normal = ["5f7034", "8c7a4a", "3b4a24"]
    bright = ["7c8f48", "ad9a62", "50632f"]
    return [dark, dark, normal, bright][shade][patch]


def winter(x, y, shade, color):
    patch = (x // 2 + (x + y) // 3) % 3
    dark = ["6f8296", "5d7085", "7f93a6"]
    normal = ["dfe9f1", "a9c3d6", "f7fbfe"]
    bright = ["ffffff", "c9dcea", "ffffff"]
    return [dark, dark, normal, bright][shade][patch]


def metallic(x, y, shade, color):
    # Blue steel, light reflections go diagonally over the gun.
    shine = (x + y) % 6
    dark = ["1d2a42", "1d2a42", "2b3f62", "43608f", "2b3f62", "1d2a42"]
    normal = ["36527f", "4a6da3", "7ea6d8", "e6f3ff", "7ea6d8", "4a6da3"]
    bright = ["4a6da3", "6790c8", "a9cbf0", "ffffff", "a9cbf0", "6790c8"]
    return [dark, dark, normal, bright][shade][shine]


def painted(x, y, shade, color):
    # Strokes of a brush.
    stroke = ((x + 2 * y) // 3) % 5
    paint = ["ff4f9a", "2fd3ea", "ffd93b", "7d4be0", "59d94f"][stroke]
    return "2b2342" if shade == 0 else paint


def engraved(x, y, shade, color):
    # Dark steel with golden lines on it, and red wood.
    if color in (WOOD, WOOD_DARK):
        return "7a2f25" if color == WOOD else "511d18"
    if shade == 0:
        return "1f1c24"
    is_line = (x % 4 == 0) if y % 2 == 0 else (x % 4 in (1, 3))
    if is_line:
        return "ffd866" if shade == 3 else "d49f35"
    return "4a4452" if shade == 3 else "38333f"


def desert(x, y, shade, color):
    patch = (x // 3 + (2 * x + y) // 5) % 3
    dark = ["4a3b26", "5a482e", "40331f"]
    normal = ["d2b27a", "b58f57", "e3cb99"]
    bright = ["ead6a8", "cba66c", "f3e4c2"]
    return [dark, dark, normal, bright][shade][patch]


def jungle(x, y, shade, color):
    # Leaves.
    leaf = (x + y) % 5 == 0 or (x - y) % 5 == 0
    if shade < 2:
        return "15301c" if leaf else "0f2415"
    if leaf:
        return "8fd14a" if shade == 3 else "6cb038"
    return "2f7a3a" if shade == 3 else "23602d"


def digital(x, y, shade, color):
    # Squares like on modern uniforms.
    square = (x // 2 * 7 + y // 2 * 5 + (x // 2) * (y // 2) * 3) % 4
    if shade < 2:
        return ["20262e", "2a323c", "191e25", "2a323c"][square]
    normal = ["6f7f8f", "9fb0bf", "4a5866", "c3cfd9"]
    bright = ["8798a8", "b7c6d3", "5f6f7f", "dde6ee"]
    return (bright if shade == 3 else normal)[square]


def carbon(x, y, shade, color):
    # Woven fibers with a red line.
    if shade == 3 and y % 6 == 1:
        return "e2343c"
    weave = (x + y) % 4 < 2
    return [["0d0e11", "14161a"], ["0d0e11", "14161a"], ["1c1f25", "2f343d"], ["2f343d", "4a515e"]][shade][weave]


def gold(x, y, shade, color):
    shine = (x + 2 * y) % 7
    if shade < 2:
        return "6b4310" if shine % 2 else "835516"
    normal = ["d99a26", "e8b23a", "f6cf5c", "fff3b0", "f6cf5c", "e8b23a", "d99a26"]
    bright = ["efb93c", "f8d462", "ffe88e", "ffffff", "ffe88e", "f8d462", "efb93c"]
    return (bright if shade == 3 else normal)[shine]


def rusted(x, y, shade, color):
    spot = (x * 5 + y * 3 + x * y) % 5
    dark = ["3a2013", "2c1a12", "4a2917", "2c1a12", "3a2013"]
    normal = ["8a4a22", "a65d2a", "6e6a66", "7a3e1d", "b8703a"]
    bright = ["b06a35", "c98348", "8f8b86", "9c5528", "d99a5c"]
    return [dark, dark, normal, bright][shade][spot]


def tiger(x, y, shade, color):
    stripe = (x + (y // 2)) % 4 == 0 or (x + y // 2) % 7 == 3
    if shade < 2:
        return "1a120c" if stripe else "7a3d10"
    if stripe:
        return "1a120c"
    return "ffb648" if shade == 3 else "f08a24"


def lava(x, y, shade, color):
    # Glowing cracks in dark rock.
    crack = (x * 3 + y * 5) % 7
    if crack == 0:
        return "ffe27a"
    if crack in (3, 5):
        return "ff7a1f" if shade > 1 else "c23b12"
    return "4a2a28" if shade == 3 else "2e1a1c" if shade == 2 else "1c1013"


def galaxy(x, y, shade, color):
    if (x * 7 + y * 11) % 13 == 0:
        return "ffffff"
    cloud = (x + y * 2) // 3 % 4
    if shade < 2:
        return ["120f2e", "1b1440", "120f2e", "0d1a3c"][cloud]
    normal = ["2b1f6b", "5a2a9a", "a23cb8", "2a4fb0"]
    bright = ["4432a0", "7d44c8", "d062dc", "4a7be0"]
    return (bright if shade == 3 else normal)[cloud]


def neon(x, y, shade, color):
    # Dark with bright edges, like signs at night.
    if shade == 3:
        return "3cf7ff" if x % 6 < 3 else "ff3cc8"
    if shade == 2 and (x + y) % 6 == 0:
        return "b6ff3c"
    return "0f1020" if shade < 2 else "1c1d3a"


def frozen(x, y, shade, color):
    crystal = (x * 2 + y * 3) % 5
    if shade < 2:
        return ["1d4a78", "2a6297", "17406a", "2a6297", "1d4a78"][crystal]
    normal = ["5bb4e6", "8fd6f5", "c9f1ff", "6fc3ec", "ffffff"]
    return "ffffff" if shade == 3 and crystal % 2 else normal[crystal]


def dragon(x, y, shade, color):
    # Scales, each one is light at the top.
    row = y // 2
    scale = (x + (row % 2) * 2) % 4
    if shade < 2:
        return "2b0d14" if scale == 0 else "431420"
    colors = ["5e1420", "a81f30", "d8384a", "a81f30"] if shade == 2 else ["8a1c2c", "d8384a", "ff7a6a", "d8384a"]
    return colors[scale]


SKINS = [
    camo,
    winter,
    metallic,
    painted,
    engraved,
    desert,
    jungle,
    digital,
    carbon,
    gold,
    rusted,
    tiger,
    lava,
    galaxy,
    neon,
    frozen,
    dragon,
]


def make_skins():
    folder = GUN_DROPS / "skins"
    folder.mkdir(exist_ok=True)
    for gun in GUNS:
        original = Image.open(GUN_DROPS / f"{gun}.png").convert("RGBA")
        sprite = (GUN_DROPS / f"{gun}_sprite.xml").read_text()
        for skin in SKINS:
            image = original.copy()
            for y in range(image.height):
                for x in range(image.width):
                    color = image.getpixel((x, y))
                    if color in SHADES:
                        image.putpixel((x, y), rgb(skin(x, y, SHADES[color], color)))
            name = f"{gun}_{skin.__name__}"
            image.save(folder / f"{name}.png")
            xml = sprite.replace(f"gun_drops/{gun}.png", f"gun_drops/skins/{name}.png")
            assert xml != sprite
            (folder / f"{name}.xml").write_text(xml, newline="\n")


PALETTE = {
    "k": "1b1d23",  # outline
    "d": "3a3f4a",
    "s": "5f6675",
    "l": "949dad",
    "w": "dfe5ee",
    "r": "e8433f",
    "R": "8f1f22",
    "b": "5cc8ee",
    "B": "2a6f94",
    "y": "ffd24a",
    "o": "c9822f",
    "n": "784a28",
    "N": "54321c",
    "g": "6fd455",
}

ICONS = {
    "iron_sights": """
................
................
................
...k........k...
..kwk......kwk..
..klk......klk..
..klk......klk..
..klk.kkkk.klk..
.kkskkssllkkskk.
.kssssssssssssk.
.kddddddddddddk.
.kkkkkkkkkkkkkk.
...kddk..kddk...
...kkkk..kkkk...
................
................""",
    "red_dot": """
................
....kkkkkkk.....
...kllllllsk....
..klk.....ksk...
..klk.....ksk...
..klk..r..ksk...
..klk.rrr.ksk...
..klk..r..ksk...
..klk.....ksk...
..kslkkkkklsk...
..kssssssssskk..
..kddddddddddk..
..kkkkkkkkkkkk..
....kddddk......
....kkkkkk......
................""",
    "holographic": """
................
.kkkkkkkkkkkkkk.
.kllllllllllssk.
.klkkkkkkkkkksk.
.klkBBBrrBBBksk.
.klkBBrBBrBBksk.
.klkBrBrrBrBksk.
.klkBrBrrBrBksk.
.klkBBrBBrBBksk.
.klkBBBrrBBBksk.
.kskkkkkkkkkksk.
.kssssssssssssk.
.kddddddddddddk.
.kkkkkkkkkkkkkk.
................
................""",
    "lpvo": """
................
................
......kkk.......
......ksk.......
.kkk..ksk..kkkk.
kbbkkkkkkkkkssbk
kbwbsllllllslwbk
kbbbssssssssssbk
kBbbssssssssssbk
kBBkkkkkkkkkssbk
.kkk.kdk.kdkkkk.
.....kdk.kdk....
...kkkkkkkkkk...
...kddddddddk...
...kkkkkkkkkk...
................""",
    "scope": """
....kkkkkkkk....
...kllllllssk...
..klkkkkkkkksk..
.klkbbbkbbbbksk.
.klkbbbkbbbbksk.
.klkbwbkbbbbksk.
.klkbbbrbbbbksk.
.klkkkrrrkkkksk.
.klkbbbrbbbBksk.
.klkbbbkbbBBksk.
.klkbbbkbBBBksk.
..kskkkkkkkksk..
...ksssssssdk...
....kkkkkkkk....
................
................""",
    "flash_hider": """
................
................
................
................
kkkk.kkkkkkkkk..
kssskllkllkllkk.
klllklkkklkkklk.
kssskskkkskkksk.
kssskskkkskkksk.
kdddksskssksskk.
kkkk.kkkkkkkkk..
................
................
................
................
................""",
    "compensator": """
................
.....y...y......
....y...y...y...
.....k.k.k.k....
kkkkkkdkdkdkkk..
kssskldldldllk..
klllkldldldllk..
kssskssssssssk..
kssskssssssssk..
kdddkddddddddk..
kkkkkkkkkkkkkk..
................
................
................
................
................""",
    "muzzle_brake": """
................
................
......y..y......
.....yy..yy.....
kkkkkkkkkkkkkk..
kssskllkkllkkk..
klllkllkkllklk..
kssskllkkllklk..
kssskssddssksk..
kdddkssddsskkk..
kkkkkkkkkkkkkk..
.....yy..yy.....
......y..y......
................
................
................""",
    "suppressor": """
................
................
................
................
...kkkkkkkkkkkk.
kkkkllllllllllsk
klskssssssssssdk
kssksdsdsdsdsddk
kssksdsdsdsdsddk
kdskssssssssssdk
kkkkddddddddddkk
...kkkkkkkkkkkk.
................
................
................
................""",
    "short_barrel": """
................
................
................
.r............r.
.rr..........rr.
.rrr........rrr.
.rr..........rr.
.r.kkkkkkkkk..r.
...klllllllk....
...ksssssssk....
...ksssssssk....
...kdddddddk....
...kkkkkkkkk....
................
................
................""",
    "fluted_barrel": """
................
................
................
................
kkkkkkkkkkkkkkkk
kllllllllllllllk
kskkkkkskkkkkksk
kssssssssssssssk
kskkkkkskkkkkksk
kssssssssssssssk
kskkkkkskkkkkksk
kddddddddddddddk
kkkkkkkkkkkkkkkk
................
................
................""",
    "rifled_barrel": """
................
.....kkkkkk.....
...kkllllllkk...
..kllssssssslk..
..klskkkkkkslk..
.klskkwkkkkkslk.
.klskkkwwkkkslk.
.klskkkkkwkkslk.
.klskkwkkkkkslk.
.klskkkwwkkkslk.
.klskkkkkwkkslk.
..klskkkkkkslk..
..kllssssssslk..
...kkddddddkk...
.....kkkkkk.....
................""",
    "long_barrel": """
................
................
................
..g..........g..
.gg..........gg.
gggggggggggggggg
.gg..........gg.
..g..........g..
kkkkkkkkkkkkkkkk
kllllllllllllllk
kssssssssssssssk
kddddddddddddddk
kkkkkkkkkkkkkkkk
................
................
................""",
    "heavy_barrel": """
................
................
................
kkkkkkkkkkkkkkkk
kllllllllllllllk
klwwwwwwwwwwwwlk
kssssssssssssssk
kssssssssssssssk
kssssssssssssssk
kssssssssssssssk
kddddddddddddddk
kddddddddddddddk
kkkkkkkkkkkkkkkk
................
................
................""",
    "stubby_grip": """
................
................
.kkkkkkkkkkkkkk.
.klllllllllllsk.
.kssssssssssssk.
.kkkkkkkkkkkkkk.
....kddddddk....
....kdsdsddk....
....kddddddk....
....kdsdsddk....
....kddddddk....
.....kkkkkk.....
................
................
................
................""",
    "vertical_grip": """
................
.kkkkkkkkkkkkkk.
.klllllllllllsk.
.kssssssssssssk.
.kkkkkkkkkkkkkk.
.....kddddk.....
.....kdssdk.....
.....kddddk.....
.....kdssdk.....
.....kddddk.....
.....kdssdk.....
.....kddddk.....
.....kdssdk.....
.....kddddk.....
......kkkk......
................""",
    "angled_grip": """
................
................
.kkkkkkkkkkkkkk.
.klllllllllllsk.
.kssssssssssssk.
.kkkkkkkkkkkkkk.
.kdddddddddddk..
.kdsdsdsdsddk...
.kdddddddddk....
.kdsdsdsddk.....
.kdddddddk......
.kddddkkk.......
.kkkkk..........
................
................
................""",
    "bipod": """
................
.kkkkkkkkkkkkkk.
.klllllllllllsk.
.kkkkkkkkkkkkkk.
......kddk......
.....kssssk.....
.....kskksk.....
....ksk..ksk....
....ksk..ksk....
...ksk....ksk...
...ksk....ksk...
..ksk......ksk..
..ksk......ksk..
.kddk......kddk.
.kkkk......kkkk.
................""",
    "extended_magazine": """
................
...kkkkkkkk.....
...kyoyoyok.....
...kkkkkkkk.....
...klsssssk.....
...klsssssk.....
...klkkkssk.....
...klsssssk.....
....klssssdk....
....klkkkssk....
....klsssssk....
.....klsssssk...
.....klkkkssk...
.....kddddddk...
.....kkkkkkkk...
................""",
    "drum_magazine": """
......kkkk......
......kyok......
......kyok......
....kkkkkkkk....
...kllllllssk...
..klsssssssssk..
.klsskkkkkkssdk.
.klskyokyokksdk.
.klskkkddkkksdk.
.klskyokyokksdk.
.klsskkkkkkssdk.
..ksssssssssdk..
...kssdddddkk...
....kkkkkkkk....
................
................""",
    "tungsten_rounds": """
................
...k....k....k..
..kwk..kwk..kwk.
..kwk..kwk..kwk.
.kwlk.kwlk.kwlk.
.kllk.kllk.kllk.
.kssk.kssk.kssk.
.kkkk.kkkk.kkkk.
.kyok.kyok.kyok.
.kyok.kyok.kyok.
.kyok.kyok.kyok.
.kyok.kyok.kyok.
.kkkk.kkkk.kkkk.
.kook.kook.kook.
.kkkk.kkkk.kkkk.
................""",
    "flashlight": """
................
............y...
.........y....y.
................
.......kkk...y..
kkkkkkklsk.yy...
klllllklyk....yy
ksdsdskswk.yyyyy
ksdsdskswk.yyyyy
kddddddsyk....yy
kkkkkkkdsk.yy...
.......kkk...y..
................
.........y....y.
............y...
................""",
    "folding_stock": """
................
.....yyyy.......
....y....y......
...y......y.kkk.
..yyy.......klk.
...y....kkkkksk.
....kkkkkllsssk.
kkkkkllsskkkksk.
klssskkkk...ksk.
kskkk.......ksk.
ksk.........ksk.
ksskkkkk....kdk.
kkksssssk...kkk.
..kkkkddk.......
......kkk.......
................""",
    "laser_sight": """
................
................
................
...kkkkkkk......
..kllllllsk.....
..kssssssskk....
..ksgksssksrr.r.
..kssksssksrrrrr
..kssssssskk....
..kdddddddk.....
...kkkkkkk......
...kdk.kdk......
...kkk.kkk......
................
................
................""",
    "heavy_stock": """
................
................
.........kkkkkkk
.....kkkknnnnnnk
kkkkknnnnnnnnnnk
knnnnnnnnnnnnkkk
knnnnnnnnnnNk...
knnnnnnnnNNk....
knnnnnnNNkk.....
knnnnNNkk.......
knnNNkk.........
kNNkk...........
kkk.............
................
................
................""",
    "light_bolt": """
................
................
.............kk.
............kllk
............klsk
...........kskk.
kkkkkkkkkkkskk..
kwlllllllllllsk.
klskkkssssssssk.
ksskkksssssssdk.
kddddddddddddk..
kkkkkkkkkkkkkk..
................
................
................
................""",
    "match_trigger": """
................
.kkkkkkkkkkkkkk.
.klllllllllllsk.
.kssssssssssssk.
.kkkkkkkkkkkkkk.
.ksk..krrk..ksk.
.ksk...krrk.ksk.
.ksk...krrk.ksk.
.ksk...krRk.ksk.
.ksk..krRk..ksk.
.ksk.krRk...ksk.
.kssk.kk...kssk.
..ksskkkkkkssk..
...kssssssssk...
....kkkkkkkk....
................""",
    "burst_selector": """
................
................
.yy..yy..yy.....
.yyy.yyy.yyy....
.yy..yy..yy.....
................
....kkkkkkk.....
...kllllllsk....
..klsskkksssk...
..klskwwkkssk...
..klskkwwkkkkkk.
..klsskkwwwwwwk.
..kssssskkkkkkk.
...kdddddddk....
....kkkkkkk.....
................""",
}


def make_icons():
    folder = GUN_DROPS / "icons"
    folder.mkdir(exist_ok=True)
    for name, drawing in ICONS.items():
        rows = drawing.split()
        assert len(rows) == 16 and all(len(row) == 16 for row in rows), (name, [len(row) for row in rows])
        image = Image.new("RGBA", (16, 16))
        for y, row in enumerate(rows):
            for x, pixel in enumerate(row):
                if pixel != ".":
                    image.putpixel((x, y), rgb(PALETTE[pixel]))
        image.save(folder / f"{name}.png")


LASER_LENGTH = 160


def make_laser_line():
    image = Image.new("RGBA", (LASER_LENGTH, 1))
    for x in range(LASER_LENGTH):
        # Gets weaker with distance.
        image.putpixel((x, 0), (255, 40, 40, round(255 * (1 - x / LASER_LENGTH))))
    image.save(GUN_DROPS / "laser_line.png")
    (GUN_DROPS / "laser_line.xml").write_text(
        f"""<Sprite
    filename="mods/quant.ew/files/system/gun_drops/laser_line.png"
    offset_x="0"
    offset_y="0.5"
    default_animation="default">
    <RectAnimation
        name="default"
        pos_x="0"
        pos_y="0"
        frame_count="1"
        frame_width="{LASER_LENGTH}"
        frame_height="1"
        frame_wait="0.2"
        frames_per_row="1"
        loop="0">
    </RectAnimation>
</Sprite>
""",
        newline="\n",
    )


make_new_guns()
make_skins()
make_icons()
make_laser_line()
