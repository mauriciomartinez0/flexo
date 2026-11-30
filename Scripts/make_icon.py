#!/usr/bin/env python3
"""Genera el ícono de Flexo (1024x1024) con Pillow: un arco fino y un punto, en blanco sobre eucalipto (#3A7564)."""
import math
import pathlib
from PIL import Image, ImageDraw

out = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Assets.xcassets/AppIcon.appiconset/icon.png"
S = 1024
K = 4  # se dibuja a 4x y se reduce para suavizar los bordes
EUCALYPTUS = (0x3A, 0x75, 0x64)
WHITE = (255, 255, 255)

img = Image.new("RGB", (S * K, S * K), EUCALYPTUS)
d = ImageDraw.Draw(img)

def box(x0, y0, x1, y1):
    return [x0 * K, y0 * K, x1 * K, y1 * K]

w = 64 * K
# Arco: una espalda que se estira, abierto hacia abajo.
cx, cy, r = 512, 677, 248
d.arc(box(cx - 280, cy - 280, cx + 280, cy + 280), start=200, end=340, fill=WHITE, width=w)
# Extremos redondeados del arco.
for a in (200, 340):
    x = cx + r * math.cos(math.radians(a))
    y = cy + r * math.sin(math.radians(a))
    d.ellipse(box(x - 32, y - 32, x + 32, y + 32), fill=WHITE)
# Punto: la cabeza, sobre el extremo izquierdo.
hx, hy = cx + (r + 24) * math.cos(math.radians(222)) - 70, cy + (r + 24) * math.sin(math.radians(222)) - 40
d.ellipse(box(hx - 50, hy - 50, hx + 50, hy + 50), fill=WHITE)

img.resize((S, S), Image.LANCZOS).save(out)
print(out)
