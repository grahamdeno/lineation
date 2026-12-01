#!/usr/bin/env python3
"""Draws the first Lineation app icon: lines of verse on warm paper, one wrapped with a hanging indent, over a red rule."""
import sys
from PIL import Image, ImageDraw

S = 1024
paper, ink, red = (246, 243, 236), (31, 36, 48), (179, 38, 30)
img = Image.new("RGB", (S, S), paper)
d = ImageDraw.Draw(img)
left, h, r = 212, 56, 28
rows = [(left, 760), (left + 96, 560), (left, 700), None, (left, 640)]
y = 250
for row in rows:
    if row is None:
        y += 60
        continue
    x, w = row
    d.rounded_rectangle([x, y, x + w - left, y + h], radius=r, fill=ink)
    y += h + 44
d.rectangle([left, y + 30, S - left, y + 30 + 22], fill=red)
img.save(sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png", "PNG")
