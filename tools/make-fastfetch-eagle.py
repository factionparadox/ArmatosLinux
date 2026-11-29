#!/usr/bin/env python3
"""Draw fastfetch's eagle as a transparent sixel image.

Writes packages/armatos-session/usr/share/armatos/fastfetch/eagle.sixel from
art/branding/eagle.png: the eagle gilded top to bottom like the shell's
letters, and nothing drawn around it, so the terminal shows through.
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art/branding/eagle.png")
OUT = os.path.join(ROOT, "packages/armatos-session/usr/share/armatos/fastfetch/eagle.sixel")
WIDTH = 620          # pixels: about 49 cells of foot at the 13 Pro's 1.4x
TOP, BOTTOM = (240, 205, 100), (170, 120, 28)


def eagle():
    im = Image.open(SRC).convert("RGBA")
    px = im.load()
    alpha = Image.new("L", im.size, 0)
    a = alpha.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, al = px[x, y]
            a[x, y] = al if (r > 150 and b < 140 and al > 0) else 0
    box = alpha.getbbox()
    alpha = alpha.crop(box)
    h = round(alpha.height * WIDTH / alpha.width)
    return alpha.resize((WIDTH, h), Image.LANCZOS)


def encode(alpha):
    w, h = alpha.size
    m = alpha.load()
    # Gilt shading by row, blended with the coverage at the edges against a
    # dark ground; 24 shades is plenty and keeps the file small.
    shades = 24
    pal = []
    for i in range(shades):
        t = i / (shades - 1)
        pal.append(tuple(round(TOP[k] + (BOTTOM[k] - TOP[k]) * t) for k in range(3)))
    idx = [[None] * w for _ in range(h)]
    for y in range(h):
        s = min(shades - 1, int(y / h * shades))
        for x in range(w):
            if m[x, y] >= 128:
                idx[y][x] = s
    out = ["\x1bP0;1;0q", f'"1;1;{w};{h}']
    for i, (r, g, b) in enumerate(pal):
        out.append(f"#{i};2;{round(r*100/255)};{round(g*100/255)};{round(b*100/255)}")
    for band in range(0, h, 6):
        rows = range(band, min(band + 6, h))
        used = sorted({idx[y][x] for y in rows for x in range(w)} - {None})
        parts = []
        for c in used:
            chars = []
            for x in range(w):
                bits = 0
                for k, y in enumerate(rows):
                    if idx[y][x] == c:
                        bits |= 1 << k
                chars.append(chr(63 + bits))
            line = "".join(chars).rstrip("?")
            # run-length encode
            enc, i = [], 0
            while i < len(line):
                j = i
                while j < len(line) and line[j] == line[i]:
                    j += 1
                n = j - i
                enc.append(f"!{n}{line[i]}" if n > 3 else line[i] * n)
                i = j
            parts.append(f"#{c}" + "".join(enc))
        out.append("$".join(parts) + "-")
    out.append("\x1b\\")
    return "".join(out)


def main():
    a = eagle()
    with open(OUT, "w") as f:
        f.write(encode(a))
    print(f"{OUT}: {a.width}x{a.height}")


if __name__ == "__main__":
    main()
