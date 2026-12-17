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


def make_school_hill_background():
    """District 2: School Hill - night schoolhouse, bell tower, hill steps and yard."""
    rng = random.Random(2032)
    img = Image.new("RGBA", (W, H), P["ink"] + (255,))
    d = ImageDraw.Draw(img)

    # night sky (0..170)
    for y in range(0, 172):
        t = y / 170.0
        c = lerp(P["night0"], P["night2"], t * t)
        d.line([0, y, W, y], fill=c + (255,))
    for _ in range(70):
        x, y = rng.randint(0, W - 1), rng.randint(0, 150)
        b = rng.choice([P["teal"], P["moon"], P["amber"]])
        d.point((x, y), fill=b + (rng.choice([110, 170, 230]),))
    d.ellipse([274, 30, 306, 62], fill=(27, 58, 70, 255))
    d.ellipse([278, 34, 302, 58], fill=P["moon"] + (255,))
    d.ellipse([282, 38, 288, 44], fill=(190, 214, 208, 255))
    d.ellipse([292, 47, 297, 52], fill=(190, 214, 208, 255))
    img = add_glow(img, 290, 46, 46, P["moon"], 0.26)
    d = ImageDraw.Draw(img)

    # distant hills
    d.polygon([(0, 170), (70, 138), (150, 156), (232, 130), (360, 166), (360, 196), (0, 196)],
              fill=(10, 28, 40, 255))
    d.line([0, 170, 70, 138, 150, 156, 232, 130, 360, 166], fill=(22, 52, 64, 255))
    for (rx, ry) in [(36, 152), (318, 150)]:
        d.rectangle([rx, ry, rx + 22, ry + 10], fill=(8, 22, 32, 255))
        d.polygon([(rx - 2, ry), (rx + 11, ry - 8), (rx + 24, ry)], fill=(8, 22, 32, 255))
        d.point((rx + 8, ry + 4), fill=P["amber"] + (160,))

    # ---------- School yard ground first (y 236..640) ----------
    d.rectangle([0, 236, W, H], fill=P["stone0"] + (255,))
    y = 236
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
    # central worn path from the school steps down to the lower gate
    for py in range(240, 596, 5):
        if rng.random() < 0.5:
            d.line([154 + rng.randint(-5, 5), py, 206 + rng.randint(-5, 5), py],
                   fill=lerp(P["stone2"], P["stone3"], 0.4) + (150,))
    # puddles in the yard
    for (px, py, pw, ph) in [(58, 448, 64, 15), (236, 462, 62, 13), (152, 348, 54, 11)]:
        d.ellipse([px, py, px + pw, py + ph], fill=P["sea0"] + (255,))
        d.ellipse([px + 5, py + 3, px + pw - 6, py + ph - 3], fill=P["sea1"] + (255,))
        d.line([px + 11, py + 5, px + 25, py + 5], fill=P["sea3"] + (180,))
        d.line([px + 36, py + ph - 4, px + 50, py + ph - 4], fill=P["teal"] + (130,))

    # ---------- Schoolhouse facade across the top (y 142..238) ----------
    d.rectangle([34, 168, 326, 238], fill=P["stone2"] + (255,))
    for y2 in range(174, 238, 8):
        d.line([34, y2, 326, y2], fill=P["stone1"] + (220,))
    for x2 in range(34, 327, 22):
        d.line([x2, 174, x2, 238], fill=P["stone1"] + (150,))
    d.polygon([(24, 170), (56, 142), (304, 142), (336, 170), (326, 170), (34, 170)],
              fill=P["night1"] + (255,))
    for x2 in range(44, 316, 12):
        d.line([x2, 148, x2 + 9, 168], fill=P["stone1"] + (255,))
    d.ellipse([168, 146, 192, 170], fill=P["ink"] + (255,))
    d.ellipse([171, 149, 189, 167], fill=P["amber"] + (255,))
    d.line([180, 151, 180, 158], fill=P["ink"] + (255,))
    d.line([180, 158, 186, 161], fill=P["ink"] + (255,))
    for wx in (60, 120, 220, 282):
        d.rectangle([wx - 2, 186, wx + 28, 224], fill=P["ink"] + (255,))
        d.rectangle([wx, 188, wx + 26, 222], fill=P["amber2"] + (255,))
        d.rectangle([wx + 2, 190, wx + 24, 220], fill=P["amber"] + (255,))
        d.line([wx + 13, 188, wx + 13, 222], fill=P["ink"] + (255,))
        d.line([wx, 204, wx + 26, 204], fill=P["ink"] + (255,))
        d.line([wx + 2, 214, wx + 24, 214], fill=P["amber2"] + (255,))
    d.rectangle([154, 194, 206, 238], fill=P["ink"] + (255,))
    d.pieslice([154, 182, 206, 222], 180, 360, fill=P["ink"] + (255,))
    d.pieslice([157, 185, 203, 221], 180, 360, fill=P["wood1"] + (255,))
    d.rectangle([157, 202, 203, 238], fill=P["wood1"] + (255,))
    d.line([180, 188, 180, 238], fill=P["wood0"] + (255,))
    for i, sy in enumerate(range(238, 254, 4)):
        d.rectangle([146 - i * 4, sy, 214 + i * 4, sy + 3], fill=(34, 64, 76, 255))
    img = add_glow(img, 180, 162, 30, P["amber"], 0.34)
    img = add_glow(img, 74, 205, 40, P["amber"], 0.38)
    img = add_glow(img, 134, 205, 40, P["amber"], 0.38)
    img = add_glow(img, 234, 205, 40, P["amber"], 0.38)
    img = add_glow(img, 296, 205, 40, P["amber"], 0.38)
    d = ImageDraw.Draw(img)

    # ---------- Bell tower (right, obstacle x 236..340 y 236..328) ----------
    d.rectangle([262, 96, 316, 142], fill=P["stone1"] + (255,))
    d.polygon([(258, 98), (289, 62), (320, 98)], fill=P["night1"] + (255,))
    d.line([289, 54, 289, 68], fill=P["stone3"] + (255,))
    d.line([283, 60, 295, 60], fill=P["stone3"] + (255,))
    d.rectangle([270, 108, 308, 132], fill=P["ink"] + (255,))
    d.polygon([(289, 111), (297, 128), (281, 128)], fill=P["amber"] + (255,))
    d.point((289, 131), fill=P["amber2"] + (255,))
    d.line([289, 128, 289, 138], fill=P["amber3"] + (255,))
    d.rectangle([244, 236, 340, 328], fill=P["stone2"] + (255,))
    for y2 in range(242, 328, 9):
        d.line([244, y2, 340, y2], fill=P["stone1"] + (220,))
    for x2 in range(244, 341, 20):
        d.line([x2, 242, x2, 328], fill=P["stone1"] + (160,))
    d.rectangle([248, 238, 336, 245], fill=P["stone3"] + (255,))
    d.rectangle([292, 270, 320, 300], fill=P["ink"] + (255,))
    d.rectangle([295, 273, 317, 297], fill=P["sea2"] + (255,))
    d.line([306, 273, 306, 297], fill=P["ink"] + (255,))
    d.line([295, 285, 317, 285], fill=P["ink"] + (255,))
    d.rectangle([258, 282, 276, 328], fill=P["ink"] + (255,))
    d.rectangle([260, 284, 274, 328], fill=P["wood1"] + (255,))
    d.line([267, 300, 267, 322], fill=P["paper2"] + (255,))
    d.line([250, 328, 340, 328], fill=P["stone0"] + (255,))
    img = add_glow(img, 289, 120, 24, P["amber"], 0.36)
    img = add_glow(img, 306, 285, 24, P["sea3"], 0.30)
    d = ImageDraw.Draw(img)

    # ---------- Left annex (obstacle x 24..128 y 236..320) ----------
    d.rectangle([24, 236, 128, 320], fill=(20, 38, 48, 255))
    d.rectangle([24, 236, 128, 242], fill=P["stone3"] + (255,))
    for y2 in range(246, 320, 7):
        d.line([24, y2, 128, y2], fill=P["wood0"] + (140,))
    for x2 in range(32, 129, 16):
        d.line([x2, 242, x2, 320], fill=P["wood0"] + (140,))
    d.rectangle([46, 250, 78, 278], fill=P["ink"] + (255,))
    d.rectangle([49, 253, 75, 275], fill=P["amber2"] + (220,))
    d.line([62, 253, 62, 275], fill=P["ink"] + (255,))
    d.line([49, 264, 75, 264], fill=P["ink"] + (255,))
    d.rectangle([90, 250, 122, 286], fill=P["stone0"] + (255,))
    d.rectangle([92, 252, 120, 284], fill=(38, 54, 52, 255))
    for i in range(3):
        d.rectangle([96 + i * 8, 256 + (i % 2) * 3, 101 + i * 8, 280], fill=P["paper2"] + (200,))
    d.line([24, 320, 128, 320], fill=P["stone0"] + (255,))
    img = add_glow(img, 62, 264, 26, P["amber"], 0.35)
    d = ImageDraw.Draw(img)

    # ---------- Side gate back down the hill (left yard, x 24..68 y 500..560) ----------
    d.rectangle([28, 506, 64, 558], fill=(6, 16, 24, 220))
    d.rectangle([24, 500, 31, 560], fill=P["wood1"] + (255,))
    d.rectangle([61, 500, 68, 560], fill=P["wood1"] + (255,))
    d.line([25, 500, 30, 500], fill=P["wood3"] + (255,))
    d.line([62, 500, 67, 500], fill=P["wood3"] + (255,))
    for gy in range(508, 556, 8):
        d.rectangle([31, gy, 61, gy + 4], fill=P["wood2"] + (255,))
        d.line([31, gy, 61, gy], fill=P["wood3"] + (255,))
    d.line([46, 504, 46, 558], fill=P["wood0"] + (255,))
    d.rectangle([40, 526, 44, 532], fill=P["amber"] + (255,))
    for sy in range(560, 574, 4):
        d.rectangle([30, sy, 62, sy + 2], fill=(30, 56, 68, 255))
    img = add_glow(img, 42, 529, 22, P["amber"], 0.5)
    d = ImageDraw.Draw(img)

    # ---------- Memory bench (bottom-center) ----------
    d.ellipse([146, 550, 222, 568], fill=(5, 12, 18, 190))
    d.rectangle([154, 538, 160, 560], fill=P["wood1"] + (255,))
    d.rectangle([208, 538, 214, 560], fill=P["wood1"] + (255,))
    d.rectangle([150, 518, 218, 525], fill=P["wood2"] + (255,))
    d.line([150, 518, 218, 518], fill=P["wood3"] + (255,))
    d.rectangle([150, 528, 218, 535], fill=P["wood2"] + (255,))
    d.line([150, 528, 218, 528], fill=P["wood3"] + (255,))
    d.rectangle([146, 538, 222, 547], fill=P["wood2"] + (255,))
    d.line([146, 538, 222, 538], fill=P["wood3"] + (255,))
    d.line([150, 546, 218, 546], fill=P["wood1"] + (255,))
    d.rectangle([144, 524, 150, 532], fill=P["ink"] + (255,))
    d.rectangle([145, 522, 149, 530], fill=P["amber"] + (255,))
    d.line([147, 516, 147, 522], fill=P["stone3"] + (255,))
    d.rectangle([176, 534, 190, 542], fill=P["paper"] + (255,))
    d.line([179, 537, 187, 537], fill=P["paper2"] + (255,))
    img = add_glow(img, 147, 524, 30, P["amber"], 0.6)
    img = add_glow(img, 184, 536, 22, P["amber"], 0.22)
    d = ImageDraw.Draw(img)

    # ---------- Downhill gate steps (bottom-center, y 596..640) ----------
    d.rectangle([150, 596, 210, 640], fill=P["stone0"] + (255,))
    for i, sy in enumerate(range(600, 638, 7)):
        d.rectangle([150 - i * 2, sy, 210 + i * 2, sy + 4], fill=P["stone2"] + (255,))
        d.line([150 - i * 2, sy, 210 + i * 2, sy], fill=P["stone3"] + (255,))
    d.rectangle([140, 588, 150, 632], fill=P["stone2"] + (255,))
    d.rectangle([210, 588, 220, 632], fill=P["stone2"] + (255,))
    d.rectangle([140, 586, 150, 592], fill=P["stone4"] + (255,))
    d.rectangle([210, 586, 220, 592], fill=P["stone4"] + (255,))

    # subtle vignette + film noise
    arr = np.array(img).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = W / 2, H / 2
    d2 = ((xx - cx) / (W * 0.66)) ** 2 + ((yy - cy) / (H * 0.68)) ** 2
    vig = np.clip(1.0 - 0.36 * np.clip(d2 - 0.35, 0, 4), 0.55, 1.0)
    arr[:, :, :3] *= vig[:, :, None]
    rng2 = np.random.default_rng(2032)
    noise = rng2.normal(0, 2.6, size=(H, W, 1))
    arr[:, :, :3] = np.clip(arr[:, :, :3] + noise, 0, 255)
    img = Image.fromarray(arr.astype(np.uint8), "RGBA")
    img.save(os.path.join(ASSETS, "background_school_hill.png"))


def make_chapel_vault_background():
    """District 3: The Chapel Vault - flooded undercroft with dark stained-glass windows."""
    rng = random.Random(2033)
    img = Image.new("RGBA", (W, H), (7, 16, 25, 255))
    d = ImageDraw.Draw(img)

    # ---------- vault wall (y 0..252) ----------
    wall_base = (11, 24, 34)
    d.rectangle([0, 0, W, 252], fill=wall_base + (255,))
    for row, y in enumerate(range(8, 252, 16)):
        x = -rng.randint(0, 18)
        while x < W:
            bw = rng.randint(22, 34)
            c = lerp((10, 22, 32), (24, 44, 56), rng.random() * 0.75)
            d.rectangle([x + 1, y + 1, x + bw - 2, y + 14], fill=c + (255,))
            x += bw
    # ribbed vault arches
    for ax in (0, 120, 240, 360):
        d.polygon([(ax - 10, 0), (ax, 0), (ax + 26, 96), (ax + 12, 96)], fill=(9, 20, 28, 255))
    for cx in (180,):
        d.line([cx, 0, cx, 22], fill=(30, 56, 68, 255))

    # three tall lancet windows (dark glass; lantern reveals the pages near them)
    windows = [(48, 104), (152, 208), (256, 312)]
    for wi, (x0, x1) in enumerate(windows):
        cx = (x0 + x1) // 2
        top = 100
        bottom = 232
        d.pieslice([x0, top - 26, x1, top + 34], 180, 360, fill=(6, 14, 22, 255))
        d.pieslice([x0 + 4, top - 20, x1 - 4, top + 28], 180, 360, fill=(15, 34, 48, 255))
        d.rectangle([x0, top, x1, bottom], fill=(6, 14, 22, 255))
        d.rectangle([x0 + 4, top, x1 - 4, bottom], fill=(15, 34, 48, 255))
        # lead lattice + very dim glass colours
        glass_cols = [(18, 44, 58), (24, 52, 60), (30, 40, 54), (22, 48, 56)]
        for gy in range(top + 4, bottom - 8, 12):
            for gx in range(x0 + 5, x1 - 6, 12):
                col = glass_cols[rng.randint(0, len(glass_cols) - 1)]
                d.rectangle([gx, gy, gx + 9, gy + 9], fill=col + (255,))
                if rng.random() < 0.25:
                    d.rectangle([gx + 2, gy + 2, gx + 6, gy + 6], fill=(36, 70, 82, 255))
        # lead lines
        for gx in range(x0 + 4, x1 - 3, 12):
            d.line([gx, top, gx, bottom], fill=(6, 14, 22, 255))
        for gy in range(top + 4, bottom, 12):
            d.line([x0 + 4, gy, x1 - 4, gy], fill=(6, 14, 22, 255))
        d.line([cx, top - 18, cx, bottom], fill=(6, 14, 22, 255))
        d.line([x0 + 4, 166, x1 - 4, 166], fill=(6, 14, 22, 255))
        # stone sill
        d.rectangle([x0 - 4, bottom, x1 + 4, bottom + 7], fill=(40, 68, 80, 255))
        d.line([x0 - 4, bottom, x1 + 4, bottom], fill=(58, 92, 106, 255))

    # altar beneath the centre window
    d.rectangle([124, 224, 236, 252], fill=(30, 54, 66, 255))
    d.rectangle([120, 220, 240, 228], fill=(46, 78, 92, 255))
    d.line([120, 220, 240, 220], fill=(72, 108, 122, 255))
    d.rectangle([148, 230, 212, 248], fill=(18, 50, 58, 255))
    d.line([148, 230, 212, 230], fill=(58, 120, 126, 255))
    d.rectangle([132, 210, 138, 226], fill=(12, 26, 34, 255))
    d.rectangle([226, 210, 232, 226], fill=(12, 26, 34, 255))
    d.line([135, 206, 135, 212], fill=(90, 70, 48, 255))
    d.line([229, 206, 229, 212], fill=(90, 70, 48, 255))
    img = add_glow(img, 135, 198, 26, P["amber"], 0.18)
    img = add_glow(img, 229, 198, 26, P["amber"], 0.18)
    d = ImageDraw.Draw(img)

    # ---------- flooded stone floor (y 252..640) ----------
    d.rectangle([0, 252, W, H], fill=(10, 24, 32, 255))
    y = 252
    row = 0
    while y < H:
        bh = 14 if row % 2 == 0 else 16
        x = -rng.randint(0, 16)
        while x < W:
            bw = rng.randint(24, 34)
            shade = rng.choice([(13, 32, 42), (16, 38, 48), (20, 44, 54), (24, 52, 62)])
            d.rectangle([x + 1, y + 1, x + bw - 2, y + bh - 2], fill=shade + (255,))
            x += bw
        y += bh
        row += 1
    # central aisle runner
    d.rectangle([150, 252, 210, 640], fill=(14, 44, 54, 210))
    d.line([150, 252, 150, 640], fill=(52, 104, 110, 255))
    d.line([210, 252, 210, 640], fill=(52, 104, 110, 255))
    for ry in range(268, 640, 42):
        d.polygon([(180, ry), (190, ry + 9), (180, ry + 18), (170, ry + 9)], outline=(86, 142, 142, 255))
    # shallow flood water on both sides: small dark pools with pale glints
    for (px, py, pw, ph) in [(26, 340, 92, 46), (240, 340, 92, 44), (24, 546, 88, 36), (252, 566, 34, 18)]:
        d.ellipse([px, py, px + pw, py + ph], fill=(8, 30, 42, 255))
        d.ellipse([px + 4, py + 3, px + pw - 4, py + ph - 3], fill=(11, 38, 50, 255))
        for i in range(4):
            sy = py + 9 + i * 9
            if sy < py + ph - 4:
                sx = px + 10 + rng.randint(0, 14)
                d.line([sx, sy, sx + rng.randint(14, 30), sy], fill=(36, 96, 110, 255))
        d.arc([px, py, px + pw, py + ph], 200, 340, fill=(42, 92, 106, 255))
    d.line([0, 252, W, 252], fill=(46, 78, 92, 255))

    # ---------- dark side pews (obstacles: left x24..96 y430..486, right x264..336 y430..486) ----------
    for (px0, px1) in [(24, 96), (264, 336)]:
        d.rectangle([px0 + 2, 430, px1 - 2, 486], fill=(6, 14, 20, 160))
        d.rectangle([px0, 438, px1, 444], fill=(52, 38, 30, 255))
        d.line([px0, 438, px1, 438], fill=(92, 66, 46, 255))
        d.rectangle([px0, 456, px1, 468], fill=(64, 46, 34, 255))
        d.line([px0, 456, px1, 456], fill=(108, 80, 56, 255))
        d.rectangle([px0 + 4, 468, px1 - 4, 486], fill=(34, 26, 22, 255))
        for lx in (px0 + 4, px1 - 10):
            d.rectangle([lx, 444, lx + 5, 486], fill=(44, 34, 26, 255))
            d.line([lx, 444, lx + 5, 444], fill=(92, 70, 48, 255))

    # ---------- side stairs back up to School Hill (bottom-right x292..336 y500..562) ----------
    d.rectangle([292, 500, 336, 562], fill=(8, 20, 28, 255))
    d.rectangle([298, 500, 302, 562], fill=(46, 78, 90, 255))
    d.rectangle([326, 500, 330, 562], fill=(46, 78, 90, 255))
    d.pieslice([296, 480, 332, 520], 180, 360, fill=(24, 46, 58, 255))
    for i, sy in enumerate(range(506, 560, 8)):
        d.rectangle([300, sy, 328, sy + 4], fill=(30, 60, 72, 255))
        d.line([300, sy, 328, sy], fill=(58, 100, 112, 255))
    img = add_glow(img, 314, 508, 26, P["amber"], 0.28)
    d = ImageDraw.Draw(img)

    # ---------- Memory bench (bottom-centre x144..222 y518..570) ----------
    d.ellipse([146, 552, 222, 570], fill=(3, 8, 12, 200))
    d.rectangle([154, 540, 160, 562], fill=(50, 36, 28, 255))
    d.rectangle([208, 540, 214, 562], fill=(50, 36, 28, 255))
    d.rectangle([150, 520, 218, 527], fill=P["wood1"] + (255,))
    d.line([150, 520, 218, 520], fill=(104, 76, 52, 255))
    d.rectangle([150, 530, 218, 537], fill=P["wood1"] + (255,))
    d.line([150, 530, 218, 530], fill=(104, 76, 52, 255))
    d.rectangle([146, 540, 222, 549], fill=P["wood1"] + (255,))
    d.line([146, 540, 222, 540], fill=(104, 76, 52, 255))
    d.line([150, 548, 218, 548], fill=(36, 26, 20, 255))
    d.rectangle([144, 526, 150, 534], fill=P["ink"] + (255,))
    d.rectangle([145, 524, 149, 532], fill=P["amber"] + (255,))
    d.line([147, 518, 147, 524], fill=(90, 76, 56, 255))
    d.rectangle([176, 536, 190, 544], fill=P["paper"] + (255,))
    d.line([179, 539, 187, 539], fill=P["paper2"] + (255,))
    img = add_glow(img, 147, 526, 30, P["amber"], 0.5)
    d = ImageDraw.Draw(img)

    # vignette + noise (darker than School Hill: it is an undercroft)
    arr = np.array(img).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    cx, cy = W / 2, H / 2
    d2 = ((xx - cx) / (W * 0.66)) ** 2 + ((yy - cy) / (H * 0.68)) ** 2
    vig = np.clip(1.0 - 0.50 * np.clip(d2 - 0.28, 0, 4), 0.42, 1.0)
    arr[:, :, :3] *= vig[:, :, None]
    rng2 = np.random.default_rng(2033)
    noise = rng2.normal(0, 2.6, size=(H, W, 1))
    arr[:, :, :3] = np.clip(arr[:, :, :3] + noise, 0, 255)
    img = Image.fromarray(arr.astype(np.uint8), "RGBA")
    img.save(os.path.join(ASSETS, "background_chapel_vault.png"))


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
    make_school_hill_background()
    make_chapel_vault_background()
    make_player()
    make_fragment()
    make_icon()
    make_audio()
    print("assets generated")