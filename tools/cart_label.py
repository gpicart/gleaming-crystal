#!/usr/bin/env python3
"""Draws cart/label.png, the cartridge's label art (cart/export_g1rcart.lua).

The art is the cart's own: three crystals over a teal sky and the title
(1.x's label is the same drawing in violet, so the two lines tell apart),
drawn here from polygons on a 125x110 grid and scaled by four, with nothing
taken from the ROM or from anyone's art.  The launcher's own Game Boy Color
labels are 500x441, so that is the size written.

    python3 tools/cart_label.py [out.png]      (needs Pillow and DejaVu Sans Bold)
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFont

W, H, SCALE = 125, 110, 4
SIZE = (500, 441)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
INK = (14, 10, 34)
BLUE = ((150, 220, 255), (90, 170, 240), (60, 90, 190), (228, 246, 255))
VIOLET = ((210, 170, 255), (160, 110, 230), (100, 60, 170), (240, 226, 255))


def sky(im):
    top, bottom, bands = (8, 20, 44), (24, 112, 128), 9
    px = im.load()
    for y in range(H):
        t = round(y / (H - 1) * bands) / bands
        colour = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(W):
            px[x, y] = colour


def crystal(d, cx, cy, w, h, pal):
    light, mid, dark, shine = pal
    top, bottom, shoulder = (cx, cy - h), (cx, cy + h // 2), cy - h + h // 3
    left, right = (cx - w, shoulder), (cx + w, shoulder)
    ml, mr = (cx - w // 3, shoulder), (cx + w // 3, shoulder)
    d.polygon([top, left, ml], fill=mid)
    d.polygon([top, ml, mr], fill=shine)
    d.polygon([top, mr, right], fill=light)
    d.polygon([left, ml, bottom], fill=dark)
    d.polygon([ml, mr, bottom], fill=mid)
    d.polygon([mr, right, bottom], fill=dark)
    d.line([top, left, bottom, right, top], fill=INK)
    d.line([ml, bottom], fill=INK)


def gleam(d, x, y, r):
    d.line([(x - r, y), (x + r, y)], fill=(255, 255, 255))
    d.line([(x, y - r), (x, y + r)], fill=(255, 255, 255))
    if r > 3:
        d.point([(x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1)], fill=(200, 230, 255))


def word(im, cx, y, text, size, shades, outline):
    """One word in hard pixels: three bands of colour and a dark outline."""
    mask = Image.new("1", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.fontmode = "1"
    font = ImageFont.truetype(FONT, size)
    d.text((int(cx - d.textlength(text, font=font) / 2), y), text, font=font, fill=1)
    m, px = mask.load(), im.load()
    cells = [(x, yy) for x in range(W) for yy in range(H) if m[x, yy]]
    for x, yy in cells:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1, 2):
                if 0 <= x + dx < W and 0 <= yy + dy < H:
                    px[x + dx, yy + dy] = outline
    y0, y1 = min(c[1] for c in cells), max(c[1] for c in cells)
    for x, yy in cells:
        t = (yy - y0) / max(1, y1 - y0)
        px[x, yy] = shades[0] if t < 0.34 else shades[1] if t < 0.67 else shades[2]


def draw():
    rng = random.Random(3)
    im = Image.new("RGB", (W, H))
    sky(im)
    d = ImageDraw.Draw(im)
    for _ in range(55):
        d.point((rng.randrange(W), rng.randrange(72)),
                fill=rng.choice([(255, 255, 255), (170, 170, 230), (120, 110, 190)]))
    # A glow behind the tall crystal, in rings.
    for r, colour in ((30, (16, 66, 92)), (23, (22, 86, 110)), (16, (32, 110, 132))):
        d.ellipse([63 - r, 44 - r, 63 + r, 44 + r], fill=colour)
    crystal(d, 36, 56, 9, 22, BLUE)
    crystal(d, 90, 58, 8, 19, BLUE)
    crystal(d, 63, 50, 16, 40, VIOLET)
    gleam(d, 70, 20, 5)
    gleam(d, 32, 38, 2)
    gleam(d, 95, 44, 2)
    gleam(d, 16, 16, 1)
    gleam(d, 108, 24, 1)
    # The title's band.
    d.rectangle([0, 76, W, H], fill=INK)
    d.line([(0, 76), (W, 76)], fill=(255, 210, 90))
    d.line([(0, 78), (W, 78)], fill=(120, 90, 40))
    word(im, 63, 79, "GLEAMING", 17, ((255, 246, 190), (255, 222, 110), (232, 160, 50)), (70, 40, 10))
    word(im, 63, 96, "CRYSTAL 2.0", 11, ((230, 248, 255), (160, 222, 255), (96, 170, 240)), (20, 30, 90))
    return im


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "..", "cart", "label.png")
    small = draw().resize((W * SCALE, H * SCALE), Image.NEAREST)
    label = Image.new("RGB", SIZE, INK)
    label.paste(small, (0, 0))
    label.save(out, optimize=True)
    print(f"wrote {out}: {SIZE[0]}x{SIZE[1]}, {os.path.getsize(out)} bytes")


if __name__ == "__main__":
    main()
