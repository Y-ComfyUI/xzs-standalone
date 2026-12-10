#!/usr/bin/env python3
"""在 GitHub 的 macOS 编译机上生成 App 图标（1024x1024），供 Xcode 打包使用。"""
import os
from PIL import Image, ImageDraw, ImageFilter

S = 1024
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "XZSN", "Assets.xcassets", "AppIcon.appiconset", "icon-1024.png")

img = Image.new("RGB", (S, S), (8, 11, 15))
glow = Image.new("RGB", (S, S), (8, 11, 15))
dg = ImageDraw.Draw(glow)
for r in (660, 540, 420):
    dg.ellipse((S / 2 - r, S / 2 - r - 90, S / 2 + r, S / 2 + r - 90), fill=(18, 68, 50))
glow = glow.filter(ImageFilter.GaussianBlur(64))
img = Image.blend(img, glow, 0.6)

d = ImageDraw.Draw(img)
d.rounded_rectangle((214, 240, 810, 784), radius=104, fill=(12, 17, 22),
                    outline=(52, 235, 160), width=7)
for i, c in enumerate([(255, 95, 86), (255, 189, 46), (52, 235, 160)]):
    cx = 286 + i * 56
    d.ellipse((cx - 12, 282, cx + 12, 306), fill=c)
d.polygon([(420, 430), (420, 620), (600, 525)], fill=(240, 248, 245))
d.rounded_rectangle((286, 678, 738, 700), radius=11, fill=(34, 44, 52))
d.rounded_rectangle((286, 678, 560, 700), radius=11, fill=(52, 235, 160))

os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT)
print("icon written:", OUT)
