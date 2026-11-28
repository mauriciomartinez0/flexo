#!/usr/bin/env python3
"""Genera el ícono de Flexo (1024x1024) con Pillow: una figura arqueada sobre fondo turquesa."""
import pathlib
from PIL import Image, ImageDraw

out = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Assets.xcassets/AppIcon.appiconset/icon.png"
S = 1024
img = Image.new("RGB", (S, S))
d = ImageDraw.Draw(img)
for y in range(S):  # degradado vertical
    t = y / S
    d.line([(0, y), (S, y)], fill=(int(32 + 10 * t), int(190 - 60 * t), int(180 - 40 * t)))
white = (255, 255, 255)
d.arc([212, 300, 812, 900], start=180, end=360, fill=white, width=90)   # cuerpo arqueado
d.ellipse([170, 520, 300, 650], fill=white)                              # cabeza
d.line([(767, 600), (767, 800)], fill=white, width=90)                   # piernas
d.line([(257, 650), (257, 800)], fill=white, width=90)                   # brazos
img.save(out)
print(out)
