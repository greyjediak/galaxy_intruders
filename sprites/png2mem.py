#!/usr/bin/env python3
# Adapted from https://github.com/projf/fpgatools
"""Convert a PNG exported from Aseprite into a .mem file for $readmemh.

Pixels are written one per line, row by row from the top, left to right in
each row, so  address = row * width + column.  An animation exported as a
vertical strip simply continues: frame 1 starts at address width * frame_height.

Modes
  1bit   one digit per line: 1 where the pixel is bright, 0 elsewhere
         (stars, single-colour sprites)
  12bit  three hex digits per line: R, G, B with 4 bits each (Basys3 colour).
         Transparent pixels and pure magenta (#FF00FF) both become F0F,
         the key colour the renderer treats as "nothing here".

Examples
  python png2mem.py stars.png  stars.mem  --mode 1bit
  python png2mem.py rocket.png rocket.mem --mode 12bit

Needs Pillow:  pip install pillow
"""
import argparse
import sys
from PIL import Image

KEY = "F0F"  # magenta in 12-bit colour


def main():
    ap = argparse.ArgumentParser(description="PNG -> .mem for $readmemh")
    ap.add_argument("png")
    ap.add_argument("mem")
    ap.add_argument("--mode", choices=["1bit", "12bit"], required=True)
    ap.add_argument("--threshold", type=int, default=128,
                    help="1bit mode: brightness (0-255) at or above which a pixel is 1 (default 128)")
    args = ap.parse_args()

    img = Image.open(args.png).convert("RGBA")
    w, h = img.size
    px = img.load()

    lines = []
    opaque = 0            # pixels that will actually be drawn
    near_key = 0          # 12bit: pixels that are not exact magenta but still land on F0F
    x0, y0, x1, y1 = w, h, -1, -1   # bounding box of drawn pixels

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if args.mode == "1bit":
                on = a >= 128 and (r + g + b) / 3 >= args.threshold
                lines.append("1" if on else "0")
                drawn = on
            else:
                if a < 128:
                    val = KEY
                else:
                    val = f"{r >> 4:X}{g >> 4:X}{b >> 4:X}"
                    if val == KEY and (r, g, b) != (255, 0, 255):
                        near_key += 1
                lines.append(val)
                drawn = val != KEY
            if drawn:
                opaque += 1
                x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)

    with open(args.mem, "w") as f:
        f.write("\n".join(lines) + "\n")

    print(f"{args.png}: {w} x {h} pixels -> {args.mem}, {len(lines)} lines ({args.mode})")
    print(f"  drawn pixels: {opaque}   empty/transparent: {len(lines) - opaque}")
    if opaque:
        print(f"  bounding box of drawn pixels: x {x0}..{x1}, y {y0}..{y1} "
              f"(width {x1 - x0 + 1}, height {y1 - y0 + 1})")
    if near_key:
        print(f"  WARNING: {near_key} pixel(s) are not exact magenta but round to {KEY} "
              f"and will be invisible. Check for near-magenta colours or soft edges.",
              file=sys.stderr)


if __name__ == "__main__":
    main()
