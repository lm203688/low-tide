#!/usr/bin/env python3
"""Compose App Store screenshots for Hidden Ones: Low Tide (1.1 chapter set).

Takes the full-screen Godot captures produced at tall-iPhone (1320x2868) and
iPad-13" (2064x2752) resolutions and frames them on store canvases with captions.
All six shots come from the M2 two-layout capture lane.
Usage: python3 tools/make_store_shots.py <capture_tall_dir> <capture_ipad_dir> <out_dir>
       python3 tools/make_store_shots.py <capture_dir> <out_dir>   # legacy single dir
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

CREAM = (244, 234, 210)
AMBER = (240, 180, 92)
INK_TOP = (9, 18, 26)
INK_BOT = (18, 44, 54)
TEAL = (22, 74, 82)

SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/lato/Lato-Medium.ttf"
SANS_BOLD = "/usr/share/fonts/truetype/lato/Lato-Bold.ttf"

SHOTS = [
    ("01-street.png", "The tide went out.\nSomething stayed."),
    ("02-bench.png", "Nine pages.\nThree lost memories."),
    ("05-school-hill.png", "Climb School Hill.\nCount the ninth name."),
    ("09-chapel-lantern.png", "Light the dark glass.\nFind what hides inside."),
    ("03-memory.png", "The last ferry\nnever left."),
    ("10-chapel-truth.png", "Every name returns.\nRead the final invitation."),
]

SMALL_CAPS = "H A D D E N   O N E S   :   L O W   T I D E"
FOOTER = "No ads  ·  No in-app purchases  ·  Plays offline"


def gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", size, top)
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / max(1, h - 1)
        # slight ease
        t = t * t * (3 - 2 * t)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    # subtle amber vignette bottom glow
    glow = Image.new("L", (w, h), 0)
    gd = ImageDraw.Draw(glow)
    gd.ellipse([-w // 2, int(h * 0.72), w + w // 2, h + int(h * 0.35)], fill=34)
    amber_layer = Image.new("RGB", (w, h), (58, 44, 24))
    img = Image.composite(amber_layer, img, glow.point(lambda p: p))
    return img


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return mask


def draw_centered(draw, text, y, font, fill, width, line_gap=18):
    lines = text.split("\n")
    bbox = draw.multiline_textbbox((0, 0), text, font=font, align="center", spacing=line_gap)
    total_h = bbox[3] - bbox[1]
    draw.multiline_text(((width - (bbox[2] - bbox[0])) // 2 - bbox[0], y), text,
                        font=font, fill=fill, align="center", spacing=line_gap)
    return y + total_h


def compose(shot_path, caption, canvas_size, layout):
    w, h = canvas_size
    img = gradient((w, h), INK_TOP, INK_BOT)
    draw = ImageDraw.Draw(img)

    title_font = ImageFont.truetype(SANS_BOLD, layout["title"])
    head_font = ImageFont.truetype(SERIF, layout["head"])
    foot_font = ImageFont.truetype(SANS, layout["foot"])

    # title small caps, tracked
    tw = draw.textlength(SMALL_CAPS, font=title_font)
    draw.text(((w - tw) / 2, layout["title_y"]), SMALL_CAPS, font=title_font, fill=AMBER)
    # thin rules either side of title
    rule_y = layout["title_y"] + layout["title"] * 0.55
    rule_len = layout["rule"]
    draw.line([(w / 2 - tw / 2 - rule_len, rule_y), (w / 2 - tw / 2 - 36, rule_y)], fill=AMBER, width=3)
    draw.line([(w / 2 + tw / 2 + 36, rule_y), (w / 2 + tw / 2 + rule_len, rule_y)], fill=AMBER, width=3)

    draw_centered(draw, caption, layout["head_y"], head_font, CREAM, w, line_gap=layout["head_gap"])

    shot = Image.open(shot_path).convert("RGB")
    sh = layout["shot_h"]
    sw = round(shot.width * sh / shot.height)
    if sw > layout["shot_max_w"]:
        sw = layout["shot_max_w"]
        sh = round(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.NEAREST)
    sx = (w - sw) // 2
    sy = layout["shot_y"]
    radius = layout["radius"]

    # soft shadow
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([sx - 10, sy + 14, sx + sw + 10, sy + sh + 24], radius=radius + 10, fill=(0, 0, 0, 110))
    from PIL import ImageFilter
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    img = Image.alpha_composite(img.convert("RGBA"), shadow).convert("RGB")
    draw = ImageDraw.Draw(img)

    mask = rounded_mask((sw, sh), radius)
    img.paste(shot, (sx, sy), mask)
    # thin frame
    draw.rounded_rectangle([sx - 1, sy - 1, sx + sw, sy + sh], radius=radius, outline=(244, 234, 210), width=2)

    fw = draw.textlength(FOOTER, font=foot_font)
    draw.text(((w - fw) / 2, layout["foot_y"]), FOOTER, font=foot_font, fill=(190, 205, 205))

    return img


def main():
    if len(sys.argv) >= 4:
        src, src_ipad, out = sys.argv[1], sys.argv[2], sys.argv[3]
    else:
        src = sys.argv[1] if len(sys.argv) > 1 else "shots_1320"
        src_ipad = src
        out = sys.argv[2] if len(sys.argv) > 2 else "store/shots"
    os.makedirs(out, exist_ok=True)

    # Captures are now full-screen 19.5:9 (phone) and iPad rail frames, so the
    # device frame is fitted below the caption at its native aspect ratio.
    iphone_layout = dict(title=34, title_y=48, rule=80, head=76, head_y=108, head_gap=18,
                         shot_y=330, shot_h=2350, shot_max_w=1220, radius=40, foot=34, foot_y=2746)
    ipad_layout = dict(title=44, title_y=56, rule=110, head=102, head_y=128, head_gap=24,
                       shot_y=400, shot_h=2160, shot_max_w=1760, radius=50, foot=42, foot_y=2646)

    for i, (name, caption) in enumerate(SHOTS, 1):
        ip = compose(os.path.join(src, name), caption, (1320, 2868), iphone_layout)
        ip.save(os.path.join(out, "iphone-%02d.png" % i), optimize=True)
        pd = compose(os.path.join(src_ipad, name), caption, (2064, 2752), ipad_layout)
        pd.save(os.path.join(out, "ipad-%02d.png" % i), optimize=True)
        print("wrote", i, name, ip.size, pd.size)


if __name__ == "__main__":
    main()