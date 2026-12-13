#!/usr/bin/env python3
"""
يولّد أيقونة الإشعار الأحادية اللون (أبيض على شفاف) لسماعة الهاتف: ic_stat_call.png
بكل الكثافات (24dp: mdpi 24px ... xxxhdpi 96px).

الاستعمال:
    python3 tools/generate_call_icon.py android/app/src/main/res

الشكل هو مسار Material «call» (ترخيص Apache-2.0) داخل مربع 24x24.
يحتاج Pillow فقط.
"""
import os
import re
import sys

from PIL import Image, ImageDraw

PATH = ("M6.62 10.79c1.44 2.83 3.76 5.14 6.59 6.59l2.2-2.2c.27-.27.67-.36 1.02-.24"
        " 1.12.37 2.33.57 3.57.57.55 0 1 .45 1 1V20c0 .55-.45 1-1 1-9.39 0-17-7.61-17-17"
        " 0-.55.45-1 1-1h3.5c.55 0 1 .45 1 1 0 1.25.2 2.45.57 3.57.11.35.03.74-.25 1.02l-2.2 2.2z")

DENSITIES = [("mdpi", 24), ("hdpi", 36), ("xhdpi", 48), ("xxhdpi", 72), ("xxxhdpi", 96)]
SS = 16  # تنعيم الحواف


def tokens(d):
    return re.findall(r"[MmLlHhVvCcSsZz]|-?\d*\.?\d+(?:e-?\d+)?", d)


def flatten(d, steps=24):
    t = tokens(d)
    i = 0
    cmd = None
    x = y = 0.0
    sx = sy = 0.0
    last_c2 = None
    pts = []

    def num():
        nonlocal i
        v = float(t[i])
        i += 1
        return v

    while i < len(t):
        if re.match(r"[A-Za-z]", t[i]):
            cmd = t[i]
            i += 1
            if cmd in "Zz":
                pts.append((sx, sy))
                x, y = sx, sy
                last_c2 = None
                continue
        rel = cmd.islower()
        c = cmd.upper()
        if c == "M":
            nx, ny = num(), num()
            if rel:
                nx += x
                ny += y
            x, y = nx, ny
            sx, sy = x, y
            pts.append((x, y))
            cmd = "l" if rel else "L"
            last_c2 = None
        elif c == "L":
            nx, ny = num(), num()
            if rel:
                nx += x
                ny += y
            x, y = nx, ny
            pts.append((x, y))
            last_c2 = None
        elif c == "H":
            nx = num()
            x = nx + x if rel else nx
            pts.append((x, y))
            last_c2 = None
        elif c == "V":
            ny = num()
            y = ny + y if rel else ny
            pts.append((x, y))
            last_c2 = None
        elif c in ("C", "S"):
            if c == "C":
                x1, y1 = num(), num()
                if rel:
                    x1 += x
                    y1 += y
            else:
                if last_c2 is not None:
                    x1, y1 = 2 * x - last_c2[0], 2 * y - last_c2[1]
                else:
                    x1, y1 = x, y
            x2, y2, ex, ey = num(), num(), num(), num()
            if rel:
                x2 += x
                y2 += y
                ex += x
                ey += y
            for k in range(1, steps + 1):
                s = k / steps
                u = 1 - s
                px = u**3 * x + 3 * u * u * s * x1 + 3 * u * s * s * x2 + s**3 * ex
                py = u**3 * y + 3 * u * u * s * y1 + 3 * u * s * s * y2 + s**3 * ey
                pts.append((px, py))
            last_c2 = (x2, y2)
            x, y = ex, ey
        else:
            raise ValueError(cmd)
    return pts


def render(px):
    n = px * SS
    k = n / 24.0
    pts = [(a * k, b * k) for a, b in flatten(PATH)]
    big = Image.new("L", (n, n), 0)
    ImageDraw.Draw(big).polygon(pts, fill=255)
    mask = big.resize((px, px), Image.LANCZOS)
    img = Image.new("RGBA", (px, px), (255, 255, 255, 0))
    img.putalpha(mask)
    return img


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    res = sys.argv[1]
    for name, px in DENSITIES:
        d = os.path.join(res, f"drawable-{name}")
        os.makedirs(d, exist_ok=True)
        render(px).save(os.path.join(d, "ic_stat_call.png"))
        print("wrote", d, px)


if __name__ == "__main__":
    main()
