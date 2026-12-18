#!/usr/bin/env python3
"""Build the animated wallpaper from the static one.

    python3 wallpapers/make-animated.py   # -> wallpapers/no-one-is-safe.gif

The red text flickers like a failing neon sign, now and then glitches
(slices shift sideways with a red/cyan split), and the whole frame breathes
slightly. Only the text area changes, so the GIF stays small and awww/swww
play it with little CPU. Needs Pillow.
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "no-one-is-safe.png")
OUT = os.path.join(HERE, "no-one-is-safe.gif")
FPS = 12
SECONDS = 6
BOX = (150, 510, 1230, 615)  # the "NO ONE IS SAFE FROM EVIL" line

random.seed(7)  # same file on every run
base = Image.open(SRC).convert("RGB")
# mask of the red letters (bright red, little green/blue)
r, g, b = base.split()
mask = Image.eval(ImageChops.subtract(r, g), lambda v: 255 if v > 90 else 0)
text = Image.composite(base, Image.new("RGB", base.size), mask)
bg = Image.composite(Image.new("RGB", base.size, base.getpixel((60, 60))), base, mask)

n = FPS * SECONDS
# flicker: mostly on, short dips; two glitch bursts per loop
level = []
for i in range(n):
    v = 0.88 + 0.12 * math.sin(2 * math.pi * i / n)  # slow breathing
    if random.random() < 0.07:
        v *= random.choice((0.15, 0.35, 0.6))
    level.append(v)
for start in (int(n * 0.3), int(n * 0.78)):
    level[start] = level[start + 1] = 0.05
glitch = {int(n * 0.3) + 2, int(n * 0.3) + 3, int(n * 0.78) + 2}

frames = []
for i in range(n):
    t = ImageEnhance.Brightness(text).enhance(level[i])
    if i in glitch:
        crop = t.crop(BOX)
        w, h = crop.size
        out = Image.new("RGB", crop.size)
        y = 0
        while y < h:
            sh = random.randint(4, 18)
            dx = random.randint(-40, 40)
            out.paste(crop.crop((0, y, w, y + sh)), (dx, y))
            y += sh
        red = out.copy()
        cyan = ImageChops.offset(out, 6, 0)
        _, cg, cb = cyan.split()
        rr, _, _ = red.split()
        out = Image.merge("RGB", (rr, ImageChops.multiply(cg, Image.new("L", out.size, 120)), cb))
        t.paste(out, BOX[:2])
    frame = ImageChops.add(bg, t)
    frames.append(frame.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))

frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=1000 // FPS,
               loop=0, optimize=True, disposal=1)
print(OUT, os.path.getsize(OUT) // 1024, "KiB")
