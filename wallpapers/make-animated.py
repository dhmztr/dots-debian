#!/usr/bin/env python3
"""Build the animated wallpaper from the static one.

    python3 wallpapers/make-animated.py   # -> wallpapers/no-one-is-safe.gif

"NO ONE IS SAFE FROM EVIL" types itself letter by letter behind a red block
cursor, stays for a while, clears and starts again, in a loop. The letters
are cut out of the static PNG, so the result matches it exactly. Only the
text line changes, so the GIF stays small and awww/swww play it with little
CPU. Needs Pillow.
"""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "no-one-is-safe.png")
OUT = os.path.join(HERE, "no-one-is-safe.gif")
BOX = (150, 510, 1230, 615)  # the text line in the PNG
CHAR_MS = 170     # one letter (as in the original intro)
BLINK_MS = 500    # cursor on/off while idle
START_BLINKS = 4  # empty line with a blinking cursor before typing
HOLD_MS = 4000    # full text before it clears
RED = (232, 20, 28)

base = Image.open(SRC).convert("RGB")
r, g, _ = base.split()
mask = Image.eval(ImageChops.subtract(r, g), lambda v: 255 if v > 60 else 0)
mask = mask.crop(BOX)
# background without the text: fill the letters, widened to catch their soft
# edges, with the backdrop colour right above the line
wide = mask.filter(ImageFilter.MaxFilter(7))
bg = base.copy()
bg.paste(base.getpixel((BOX[0] + 40, BOX[1] + 5)), BOX, wide)

# split the line into letters by empty columns
w, h = mask.size
cols = [any(mask.getpixel((x, y)) for y in range(h)) for x in range(w)]
letters, x = [], 0
while x < w:
    if cols[x]:
        s = x
        while x < w and cols[x]:
            x += 1
        letters.append((s, x))
    x += 1
rows = [y for y in range(h) if any(mask.getpixel((x, y)) for x in range(w))]
top, bottom = BOX[1] + rows[0], BOX[1] + rows[-1] + 1
cw = max(e - s for s, e in letters)        # cursor = widest letter
gap = min(letters[i + 1][0] - letters[i][1] for i in range(len(letters) - 1))


def frame(n, cursor):
    """first n letters visible, cursor block after them (or at the start)"""
    f = bg.copy()
    if n:
        right = BOX[0] + letters[n - 1][1]
        f.paste(base.crop((BOX[0], BOX[1], right, BOX[3])), BOX[:2],
                wide.crop((0, 0, right - BOX[0], h)))
    if cursor:
        if n == 0:
            cx = BOX[0] + letters[0][0]
        elif n < len(letters):
            cx = BOX[0] + letters[n][0]   # where the next letter goes
        else:
            cx = BOX[0] + letters[-1][1] + gap
        ImageDraw.Draw(f).rectangle((cx, top, cx + cw - 1, bottom - 1), fill=RED)
    return f


frames, durations = [], []
def add(img, ms):
    frames.append(img.quantize(colors=128, method=Image.Quantize.MEDIANCUT,
                               dither=Image.Dither.NONE))
    durations.append(ms)

for i in range(START_BLINKS):
    add(frame(0, True), BLINK_MS)
    add(frame(0, False), BLINK_MS)
for n in range(1, len(letters) + 1):
    add(frame(n, True), CHAR_MS)
add(frame(len(letters), False), HOLD_MS)

frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=durations,
               loop=0, optimize=True, disposal=1)
print(OUT, len(letters), "letters,", os.path.getsize(OUT) // 1024, "KiB")
