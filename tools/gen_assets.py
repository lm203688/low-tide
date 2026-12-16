#!/usr/bin/env python3
"""Deterministic pixel-art + audio asset generator for Hidden Ones: Low Tide.

Outputs go to ../assets. Everything is procedural so the slice ships under 1 MB
and can be regenerated on CI without external art tools.
"""
import math
import os
import random
import struct
import wave

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
AUDIO = os.path.join(ASSETS, "audio")
os.makedirs(AUDIO, exist_ok=True)

W, H = 360, 640
P = {
    "night0": (5, 14, 24), "night1": (9, 27, 39), "night2": (15, 45, 58),
    "sea0": (10, 46, 62), "sea1": (18, 64, 78), "sea2": (42, 118, 130),
    "sea3": (110, 190, 196), "sea4": (180, 235, 232),
    "stone0": (13, 25, 33), "stone1": (23, 41, 51), "stone2": (31, 55, 66),
    "stone3": (46, 78, 90), "stone4": (66, 104, 116),
    "wood0": (24, 28, 30), "wood1": (58, 42, 32), "wood2": (112, 78, 48),
    "wood3": (176, 130, 82), "paper": (246, 230, 194), "paper2": (214, 188, 140),
    "amber": (255, 207, 122), "amber2": (232, 155, 76), "amber3": (164, 96, 48),
    "teal": (127, 211, 216), "moon": (215, 235, 228),
    "ink": (7, 19, 28),
}


def rgba(c, a=255):
    return (c[0], c[1], c[2], a)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def add_glow(img, cx, cy, radius, color, strength=0.55):
    """Soft warm/cool light on an RGBA image, computed per pixel."""
    arr = np.array(img).astype(np.float32)
    yy, xx = np.mgrid[0:arr.shape[0], 0:arr.shape[1]]
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    a = np.clip(1.0 - d / float(radius), 0.0, 1.0) ** 2 * strength
    for i in range(3):
        arr[:, :, i] = arr[:, :, i] + (color[i] - arr[:, :, i]) * a
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_cobbles(d, rng):
    y = 184
    row = 0
    while y < H:
        bh = 11 if row % 3 else 13
        x = -rng.randint(0, 14)
        while x < W:
            bw = rng.randint(16, 24)
            shade = rng.choice([P["stone1"], P["stone2"], P["stone2"], P["stone3"]])
            inset = rng.choice([0, 1, 1, 2])
            d.rectangle([x + 1 + inset, y + 1 + inset, x + bw - 2, y + bh - 2],
                        fill=shade + (255,))
            if rng.random() < 0.22:
                d.line([x + 3, y + 2, x + bw - 4, y + 2],
                       fill=lerp(shade, P["stone4"], 0.55) + (255,))
            x += bw
        y += bh
        row += 1


def make_background():
    rng = random.Random(2031)
    img = Image.new("RGBA", (W, H), P["ink"] + (255,))
    d = ImageDraw.Draw(img)

    # sky
    for y in range(0, 106):
        t = y / 105.0
        c = lerp(P["night0"], P["night2"], t * t)
        d.line([0, y, W, y], fill=c + (255,))
    # stars
    for _ in range(64):
        x, y = rng.randint(0, W - 1), rng.randint(0, 92)
        b = rng.choice([P["teal"], P["moon"], P["amber"]])
        d.point((x, y), fill=b + (rng.choice([110, 170, 230]),))
    # moon + halo
    d.ellipse([284, 26, 316, 58], fill=(27, 58, 70, 255))
    d.ellipse([288, 30, 312, 54], fill=P["moon"] + (255,))
    d.ellipse([292, 34, 298, 40], fill=(190, 214, 208, 255))
    d.ellipse([302, 43, 307, 48], fill=(190, 214, 208, 255))
    img = add_glow(img, 300, 42, 46, P["moon"], 0.28)
    d = ImageDraw.Draw(img)

    # sea
    for y in range(106, 166):
        t = (y - 106) / 59.0
        c = lerp(P["sea1"], P["sea0"], t)
        d.line([0, y, W, y], fill=c + (255,))
    d.line([0, 106, W, 106], fill=P["sea3"] + (255,))
    for _ in range(52):
        y = rng.randint(109, 163)
        x = rng.randint(-8, W - 4)
        ln = rng.randint(4, 18)
        c = rng.choice([P["sea2"], P["sea2"], P["sea3"], P["sea1"]])
        d.line([x, y, x + ln, y], fill=c + (220,))
    # moon reflection
    for i, y in enumerate(range(110, 164, 4)):
        wdt = 10 + i * 2
        x = 300 - wdt // 2 + rng.randint(-2, 2)
        d.line([x, y, x + wdt, y], fill=P["sea4"] + (rng.randint(90, 190),))
    # far boat silhouette
    d.rectangle([54, 118, 74, 122], fill=P["night0"] + (255,))
    d.line([64, 110, 64, 118], fill=P["night0"] + (255,))
    d.point((65, 111), fill=P["amber"] + (255,))

    # promenade wall + railing
    d.rectangle([0, 164, W, 186], fill=P["stone1"] + (255,))
    for y in range(166, 186, 6):
        d.line([0, y, W, y], fill=P["stone0"] + (255,))
    for x in range(6, W, 26):
        d.rectangle([x, 160, x + 2, 186], fill=P["stone3"] + (255,))
    d.line([0, 160, W, 160], fill=P["stone4"] + (255,))
    d.line([0, 186, W, 186], fill=P["stone0"] + (255,))
    # broken railing gap around the old stairs
    for x in range(150, 212):
        d.line([x, 160, x, 165], fill=P["stone1"] + (255,))
        d.line([x, 164, x, 186], fill=P["stone1"] + (255,))
    for x in range(158, 204, 10):
        d.rectangle([x, 170, x + 6, 184], fill=P["stone2"] + (255,))
    # shore barnacles / moss
    for _ in range(40):
        x = rng.randint(0, W)
        y = rng.randint(164, 186)
        d.point((x, y), fill=rng.choice([P["sea2"], P["stone3"], P["stone4"]]) + (200,))

    # ground
    d.rectangle([0, 186, W, H], fill=P["stone0"] + (255,))
    draw_cobbles(d, rng)

    # puddles
    for (px, py, pw, ph) in [(142, 432, 70, 16), (52, 472, 46, 11), (262, 424, 60, 13)]:
        d.ellipse([px, py, px + pw, py + ph], fill=P["sea0"] + (255,))
        d.ellipse([px + 5, py + 3, px + pw - 6, py + ph - 3], fill=P["sea1"] + (255,))
        d.line([px + 11, py + 5, px + 25, py + 5], fill=P["sea3"] + (180,))
        d.line([px + 38, py + ph - 4, px + 52, py + ph - 4], fill=P["teal"] + (130,))

    # seaweed and stones along edges
    for _ in range(30):
        x = rng.choice([rng.randint(0, 14), rng.randint(338, 359)])
        y = rng.randint(190, 620)
        d.line([x, y, x + rng.randint(-2, 2), y + rng.randint(2, 6)],
               fill=rng.choice([P["sea0"], P["sea1"], P["stone2"]]))

    # ---------- School (top-left) ----------
    # body
    d.rectangle([8, 190, 116, 316], fill=P["stone2"] + (255,))
    d.rectangle([8, 190, 116, 196], fill=P["stone3"] + (255,))
    for y in range(198, 316, 8):
        d.line([8, y, 116, y], fill=P["stone1"] + (255,))
    for x in range(8, 117, 18):
        d.line([x, 198, x, 316], fill=P["stone1"] + (200,))
    # roof
    d.polygon([(2, 192), (30, 172), (100, 172), (122, 192), (116, 192), (8, 192)],
              fill=P["night1"] + (255,))
    for x in range(8, 116, 10):
        d.line([x, 178, x + 8, 190], fill=P["stone1"] + (255,))
    # bell tower
    d.rectangle([52, 138, 82, 190], fill=P["stone2"] + (255,))
    d.rectangle([52, 138, 82, 143], fill=P["stone3"] + (255,))
    d.rectangle([48, 132, 86, 138], fill=P["night1"] + (255,))
    d.rectangle([60, 148, 74, 168], fill=P["ink"] + (255,))
    d.arc([60, 146, 74, 162], 180, 360, fill=P["stone4"] + (255,))
    # bell
    d.polygon([(65, 152), (69, 166), (61, 166)], fill=P["amber"] + (255,))
    d.point((65, 168), fill=P["amber2"] + (255,))
    d.line([65, 166, 65, 170], fill=P["amber3"] + (255,))
    # windows (amber)
    for wx in (22, 84):
        d.rectangle([wx - 2, 212, wx + 28, 250], fill=P["ink"] + (255,))
        d.rectangle([wx, 214, wx + 26, 248], fill=P["amber2"] + (255,))
        d.rectangle([wx + 2, 216, wx + 24, 246], fill=P["amber"] + (255,))
        d.line([wx + 13, 214, wx + 13, 248], fill=P["ink"] + (255,))
        d.line([wx, 230, wx + 26, 230], fill=P["ink"] + (255,))
        d.line([wx + 2, 240, wx + 24, 240], fill=P["amber2"] + (255,))
    # door
    d.rectangle([50, 266, 78, 316], fill=P["ink"] + (255,))
    d.rectangle([52, 268, 76, 316], fill=P["wood1"] + (255,))
    d.rectangle([56, 274, 72, 294], fill=P["amber2"] + (255,))
    d.rectangle([58, 276, 70, 292], fill=P["amber"] + (255,))
    d.point((74, 296), fill=P["amber"] + (255,))
    # bell icon plaque
    d.rectangle([36, 200, 48, 208], fill=P["stone0"] + (255,))
    d.polygon([(42, 201), (45, 206), (39, 206)], fill=P["amber"] + (255,))
    img = add_glow(img, 36, 232, 38, P["amber"], 0.42)
    img = add_glow(img, 100, 232, 38, P["amber"], 0.42)
    img = add_glow(img, 64, 282, 28, P["amber"], 0.25)
    img = add_glow(img, 66, 158, 26, P["amber"], 0.35)
    d = ImageDraw.Draw(img)

    # ---------- Chapel (top-right) ----------
    d.rectangle([248, 200, 356, 322], fill=P["stone1"] + (255,))
    d.polygon([(240, 202), (302, 148), (360, 202)], fill=P["night1"] + (255,))
    d.polygon([(244, 200), (302, 152), (358, 200)], fill=(18, 38, 50, 255))
    for i in range(0, 60, 8):
        d.line([244 + i, 200 - i * 0.78, 302, 152], fill=P["night1"] + (255,)) if i < 60 else None
    # steeple
    d.rectangle([286, 116, 320, 162], fill=P["stone1"] + (255,))
    d.polygon([(286, 116), (303, 86), (320, 116)], fill=P["night1"] + (255,))
    d.line([303, 80, 303, 92], fill=P["stone3"] + (255,))
    d.line([298, 85, 308, 85], fill=P["stone3"] + (255,))
    d.rectangle([294, 124, 312, 150], fill=P["ink"] + (255,))
    d.polygon([(303, 128), (309, 144), (297, 144)], fill=P["amber"] + (255,))
    # walls stone lines
    for y in range(206, 322, 10):
        d.line([248, y, 356, y], fill=P["stone0"] + (220,))
    # round window
    d.ellipse([288, 196, 318, 226], fill=P["ink"] + (255,))
    d.ellipse([291, 199, 315, 223], fill=P["amber"] + (255,))
    d.line([303, 199, 303, 223], fill=P["ink"] + (255,))
    d.line([291, 211, 315, 211], fill=P["ink"] + (255,))
    # side windows
    for wx in (256, 338):
        d.rectangle([wx, 232, wx + 10, 270], fill=P["ink"] + (255,))
        d.rectangle([wx + 2, 234, wx + 8, 268], fill=P["amber2"] + (200,))
    # door
    d.rectangle([286, 264, 320, 322], fill=P["ink"] + (255,))
    d.pieslice([286, 252, 320, 286], 180, 360, fill=P["ink"] + (255,))
    d.pieslice([289, 255, 317, 285], 180, 360, fill=P["wood1"] + (255,))
    d.rectangle([289, 270, 317, 322], fill=P["wood1"] + (255,))
    d.line([303, 256, 303, 322], fill=P["wood0"] + (255,))
    d.point((298, 298), fill=P["amber"] + (255,))
    # wall lamp
    d.rectangle([242, 236, 246, 248], fill=P["ink"] + (255,))
    d.rectangle([240, 238, 248, 244], fill=P["amber"] + (255,))
    img = add_glow(img, 303, 211, 34, P["amber"], 0.42)
    img = add_glow(img, 303, 142, 24, P["amber"], 0.35)
    img = add_glow(img, 244, 242, 26, P["amber"], 0.4)
    img = add_glow(img, 303, 300, 26, P["amber"], 0.22)
    d = ImageDraw.Draw(img)

    # ---------- Ferry hut (bottom-right) ----------
    d.rectangle([294, 494, 358, 584], fill=(28, 44, 50, 255))
    for y in range(498, 584, 6):
        d.line([294, y, 358, y], fill=P["wood0"] + (160,))
    d.polygon([(288, 496), (326, 474), (360, 496)], fill=P["night1"] + (255,))
    d.line([288, 496, 360, 496], fill=P["stone1"] + (255,))
    d.rectangle([306, 512, 324, 530], fill=P["ink"] + (255,))
    d.rectangle([308, 514, 322, 528], fill=P["sea2"] + (255,))
    d.line([315, 514, 315, 528], fill=P["ink"] + (255,))
    d.line([308, 521, 322, 521], fill=P["ink"] + (255,))
    d.rectangle([332, 544, 350, 584], fill=P["wood1"] + (255,))
    d.rectangle([336, 552, 346, 566], fill=P["amber2"] + (220,))
    # sign board with little boat
    d.rectangle([300, 540, 330, 552], fill=P["paper2"] + (255,))
    d.polygon([(306, 549), (324, 549), (321, 545), (309, 545)], fill=P["ink"] + (255,))
    d.line([315, 541, 315, 545], fill=P["ink"] + (255,))
    img = add_glow(img, 315, 521, 28, P["sea3"], 0.35)
    img = add_glow(img, 340, 558, 22, P["amber"], 0.3)
    d = ImageDraw.Draw(img)

    # ---------- Memory bench (bottom-center) ----------
    # post shadow
    d.ellipse([146, 550, 222, 568], fill=(5, 12, 18, 190))
    # legs
    d.rectangle([154, 538, 160, 560], fill=P["wood1"] + (255,))
    d.rectangle([208, 538, 214, 560], fill=P["wood1"] + (255,))
    # back slats
    d.rectangle([150, 518, 218, 525], fill=P["wood2"] + (255,))
    d.line([150, 518, 218, 518], fill=P["wood3"] + (255,))
    d.rectangle([150, 528, 218, 535], fill=P["wood2"] + (255,))
    d.line([150, 528, 218, 528], fill=P["wood3"] + (255,))
    # seat
    d.rectangle([146, 538, 222, 547], fill=P["wood2"] + (255,))
    d.line([146, 538, 222, 538], fill=P["wood3"] + (255,))
    d.line([150, 546, 218, 546], fill=P["wood1"] + (255,))
    # side lantern on bench
    d.rectangle([144, 524, 150, 532], fill=P["ink"] + (255,))
    d.rectangle([145, 522, 149, 530], fill=P["amber"] + (255,))
    d.line([147, 516, 147, 522], fill=P["stone3"] + (255,))
    # paper page resting on seat
    d.rectangle([176, 534, 190, 542], fill=P["paper"] + (255,))
    d.line([179, 537, 187, 537], fill=P["paper2"] + (255,))
    img = add_glow(img, 147, 524, 30, P["amber"], 0.6)
    img = add_glow(img, 184, 536, 22, P["amber"], 0.22)
    d = ImageDraw.Draw(img)

    # ---------- Crates / ropes bottom-left ----------
    d.rectangle([22, 540, 54, 566], fill=P["wood1"] + (255,))
    d.rectangle([24, 542, 52, 564], outline=P["wood2"] + (255,))
    d.line([22, 540, 54, 566], fill=P["wood2"] + (255,))
    d.line([38, 540, 38, 566], fill=P["wood0"] + (255,))
    d.rectangle([58, 552, 76, 566], fill=P["stone2"] + (255,))
    d.line([58, 552, 76, 552], fill=P["stone3"] + (255,))
    # broken mooring post
    d.rectangle([80, 536, 86, 566], fill=P["wood1"] + (255,))
    d.rectangle([78, 532, 88, 538], fill=P["wood2"] + (255,))

    # subtle dark vignette + film noise
    arr = np.array(img).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = W / 2, H / 2
    d2 = ((xx - cx) / (W * 0.66)) ** 2 + ((yy - cy) / (H * 0.68)) ** 2
    vig = np.clip(1.0 - 0.36 * np.clip(d2 - 0.35, 0, 4), 0.55, 1.0)
    arr[:, :, :3] *= vig[:, :, None]
    rng2 = np.random.default_rng(2031)
    noise = rng2.normal(0, 2.6, size=(H, W, 1))
    arr[:, :, :3] = np.clip(arr[:, :, :3] + noise, 0, 255)
    img = Image.fromarray(arr.astype(np.uint8), "RGBA")
    img.save(os.path.join(ASSETS, "background.png"))


def make_player():
    sheet = Image.new("RGBA", (40, 28), (0, 0, 0, 0))
    for frame in range(2):
        img = Image.new("RGBA", (20, 28), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        ink = P["ink"] + (255,)
        hood = (29, 76, 88, 255)
        hood_hi = (50, 122, 134, 255)
        face = (232, 195, 154, 255)
        coat = (226, 170, 79, 255)
        coat_sh = (180, 122, 55, 255)
        boot = (19, 36, 45, 255)
        # hood / head
        d.ellipse([4, 1, 15, 12], fill=ink)
        d.ellipse([5, 2, 14, 11], fill=hood)
        d.pieslice([5, 2, 14, 11], 200, 340, fill=hood_hi)
        d.rectangle([7, 5, 12, 9], fill=ink)
        d.rectangle([8, 5, 11, 8], fill=face)
        d.point((8, 6), fill=ink)
        d.point((10, 6), fill=ink)
        # coat body
        d.polygon([(6, 10), (13, 10), (15, 20), (4, 20)], fill=ink)
        d.polygon([(7, 11), (12, 11), (14, 19), (5, 19)], fill=coat)
        d.line([6, 14, 13, 14], fill=coat_sh)
        d.line([5, 18, 14, 18], fill=coat_sh)
        d.line([10, 11, 10, 19], fill=coat_sh)
        # left arm
        d.line([6, 12, 4, 17], fill=ink, width=3)
        d.line([6, 12, 4, 17], fill=coat, width=2)
        # right arm + lantern
        d.line([13, 12, 15, 17], fill=ink, width=3)
        d.line([13, 12, 15, 17], fill=coat, width=2)
        d.line([16, 15, 16, 18], fill=ink)
        d.rectangle([14, 17, 18, 23], fill=ink)
        d.rectangle([15, 18, 17, 22], fill=P["amber"] + (255,))
        d.point((16, 20), fill=(255, 246, 215, 255))
        # legs
        if frame == 0:
            d.rectangle([6, 20, 8, 25], fill=ink)
            d.rectangle([11, 20, 13, 25], fill=ink)
            d.line([6, 21, 6, 25], fill=boot, width=2)
            d.line([11, 21, 11, 25], fill=boot, width=2)
            d.rectangle([5, 25, 8, 27], fill=ink)
            d.rectangle([11, 25, 14, 27], fill=ink)
        else:
            d.line([7, 20, 5, 25], fill=ink, width=2)
            d.line([12, 20, 13, 25], fill=ink, width=2)
            d.line([7, 21, 6, 25], fill=boot, width=1)
            d.line([12, 21, 13, 25], fill=boot, width=1)
            d.rectangle([4, 25, 7, 27], fill=ink)
            d.rectangle([12, 25, 15, 27], fill=ink)
        sheet.paste(img, (frame * 20, 0))
    sheet.save(os.path.join(ASSETS, "player.png"))


def make_fragment():
    img = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ink = P["stone0"] + (255,)
    # page silhouette with torn top-right corner
    d.polygon([(3, 2), (11, 2), (14, 5), (14, 18), (3, 18)], fill=ink)
    d.polygon([(4, 3), (10, 3), (13, 6), (13, 17), (4, 17)], fill=P["paper"] + (255,))
    d.polygon([(10, 3), (13, 6), (10, 6)], fill=P["amber2"] + (255,))
    # burnt edge
    d.line([(4, 17), (13, 17)], fill=P["amber2"] + (255,))
    d.line([(3, 16), (4, 17)], fill=P["amber2"] + (255,))
    # ink lines
    d.line([(6, 8), (11, 8)], fill=P["stone2"] + (255,))
    d.line([(6, 11), (10, 11)], fill=P["stone2"] + (255,))
    d.line([(6, 14), (9, 14)], fill=P["amber3"] + (255,))
    # tiny spark
    d.point((7, 5), fill=P["amber"] + (255,))
    img.save(os.path.join(ASSETS, "fragment.png"))

    # soft radial glow (smooth alpha is fine here; it is a light, not art)
    size = 36
    yy, xx = np.mgrid[0:size, 0:size]
    r = np.sqrt((xx - size / 2 + 0.5) ** 2 + (yy - size / 2 + 0.5) ** 2) / (size / 2)
    a = np.clip(1.0 - r, 0, 1) ** 2
    glow = np.zeros((size, size, 4), np.uint8)
    glow[:, :, 0] = 255
    glow[:, :, 1] = 205
    glow[:, :, 2] = 120
    glow[:, :, 3] = (a * 190).astype(np.uint8)
    Image.fromarray(glow, "RGBA").save(os.path.join(ASSETS, "glow.png"))


def make_icon():
    bg = Image.open(os.path.join(ASSETS, "background.png")).convert("RGBA")
    # focus crop around the bell tower + moon, then stamp a big memory page
    icon = bg.crop((30, 18, 190, 178)).resize((128, 128), Image.Resampling.NEAREST)
    d = ImageDraw.Draw(icon)
    d.rectangle([0, 0, 127, 127], outline=(127, 211, 216, 255), width=2)
    page = Image.open(os.path.join(ASSETS, "fragment.png")).resize((64, 80), Image.Resampling.NEAREST)
    icon.alpha_composite(page, (32, 26))
    icon.save(os.path.join(ASSETS, "icon.png"))


def write_wav(name, samples, rate=22050):
    path = os.path.join(AUDIO, name)
    data = np.clip(samples * 32767, -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(data.tobytes())


def make_audio():
    rate = 22050
    rng = np.random.default_rng(7)
    # 4s seamless-ish surf loop: filtered noise + slow swell
    dur = 4.0
    t = np.linspace(0, dur, int(rate * dur), endpoint=False)
    noise = rng.normal(0, 1, size=t.size)
    # cheap low-pass
    kernel = np.ones(64) / 64.0
    lp = np.convolve(noise, kernel, mode="same")
    swell = 0.35 + 0.25 * np.sin(2 * np.pi * t / dur) + 0.12 * np.sin(2 * np.pi * 2 * t / dur + 1.1)
    wave_s = lp * swell * 0.55
    # fade edges slightly to avoid clicks at loop boundary
    edge = int(0.05 * rate)
    ramp = np.linspace(0, 1, edge)
    wave_s[:edge] *= ramp
    wave_s[-edge:] *= ramp[::-1]
    write_wav("wave_loop.wav", wave_s, rate)

    def bell(freq, dur, amp=0.5):
        tt = np.linspace(0, dur, int(rate * dur), endpoint=False)
        env = np.exp(-tt * (4.0 / dur)) * (1 - np.exp(-tt * 180))
        s = np.sin(2 * np.pi * freq * tt) * 0.65
        s += np.sin(2 * np.pi * freq * 2.01 * tt) * 0.2
        s += np.sin(2 * np.pi * freq * 3.02 * tt) * 0.08
        return s * env * amp

    c1 = np.zeros(int(rate * 0.55))
    for i, f in enumerate([880, 1320]):
        b = bell(f, 0.55, 0.45 if i == 0 else 0.25)
        c1[: len(b)] += b[: len(c1)]
    write_wav("chime_collect.wav", c1, rate)

    c2 = np.zeros(int(rate * 1.5))
    for i, (f, st) in enumerate([(523.25, 0.0), (659.25, 0.12), (783.99, 0.24), (1046.5, 0.36)]):
        b = bell(f, 1.1, 0.4)
        s = int(st * rate)
        c2[s:s + len(b)] += b[: len(c2) - s]
    write_wav("chime_assemble.wav", c2, rate)


if __name__ == "__main__":
    make_background()
    make_player()
    make_fragment()
    make_icon()
    make_audio()
    print("assets generated")