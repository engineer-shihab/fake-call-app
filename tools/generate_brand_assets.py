#!/usr/bin/env python3
"""
يولّد كل أصول الهوية (أيقونة المشغّل، الأيقونة التكيّفية، طبقة monochrome،
شعار السبلاش، أيقونة الإشعارات) لتطبيق «Fake Call & SMS».

الاستعمال:
    python3 generate_brand_assets.py <مسار-مجلد-res>  [<مسار-ملف-معاينة.png>]

مثال:
    python3 tools/generate_brand_assets.py android/app/src/main/res

يحتاج: Pillow و numpy فقط. لا شبكة ولا أي حزمة Flutter.

الشعار «طيف» = قرص ذهبي (الحاضر) + حلقة ذهبية خلفه (الصدى/الطيف) تنفصل عنه بفجوة.
الأرقام هنا مطابقة حرفياً لثوابت BrandMarkPainter في lib/design/app_widgets.dart،
فإن غيّرت شيئاً هنا غيّره هناك (والعكس) ليبقى شعار التطبيق مطابقاً للأيقونة.
"""
import os
import sys

import numpy as np
from PIL import Image

# ── هندسة الشعار (وحدات مربع الوحدة 0..1) ───────────────────────────
DISC_C = (0.411, 0.589)
DISC_R = 0.225
RING_C = (0.561, 0.439)
RING_R = 0.225
RING_W = 0.055
GAP = 0.04
# صندوق الشعار (يُستعمل لتدرّج الذهب)
BBOX = (0.186, 0.1865, 0.8135, 0.814)

# نسخة أسمك للأحجام الصغيرة (الإشعار + monochrome) حتى لا تضيع التفاصيل
BOLD_RING_W = 0.085
BOLD_GAP = 0.055

# ── الألوان (مطابقة لـ tokens.dart) ─────────────────────────────────
GOLD_STOPS = [
    (0.0, (0xEA, 0xD0, 0x8F)),  # goldLight
    (0.5, (0xD4, 0xAF, 0x6A)),  # gold
    (1.0, (0xB8, 0x89, 0x3F)),  # goldDeep
]
BG = (0x0B, 0x0B, 0x0F)
BG_GLOW = (0x1C, 0x18, 0x10)

DENSITIES = [("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2.0), ("xxhdpi", 3.0), ("xxxhdpi", 4.0)]
SS = 4  # تنعيم الحواف (supersampling)


def _grid(n):
    """إحداثيات مراكز البكسلات بوحدات 0..1 على شبكة n×n."""
    c = (np.arange(n, dtype=np.float32) + 0.5) / n
    return np.meshgrid(c, c)


def _down(arr, n):
    f = arr.shape[0] // n
    return arr.reshape(n, f, n, f).mean(axis=(1, 3))


def _gold_rgb(X, Y, k):
    """تدرّج الذهب القطري فوق صندوق الشعار (مثل LinearGradient topLeft→bottomRight)."""
    x0, y0, x1, y1 = [0.5 + (v - 0.5) * k for v in BBOX]
    dx, dy = x1 - x0, y1 - y0
    t = ((X - x0) * dx + (Y - y0) * dy) / (dx * dx + dy * dy)
    t = np.clip(t, 0.0, 1.0)
    out = np.zeros(X.shape + (3,), dtype=np.float32)
    for ch in range(3):
        xs = [s[0] for s in GOLD_STOPS]
        ys = [s[1][ch] for s in GOLD_STOPS]
        out[..., ch] = np.interp(t, xs, ys)
    return out


def mark_mask(n, k, ring_w=RING_W, gap=GAP):
    """قناع الشعار (ألفا 0..1) بحجم n×n. k = مقياس حول المركز."""
    m = n * SS
    X, Y = _grid(m)

    def c(p):
        return (0.5 + (p[0] - 0.5) * k, 0.5 + (p[1] - 0.5) * k)

    dc, rc = c(DISC_C), c(RING_C)
    dist_d = np.hypot(X - dc[0], Y - dc[1])
    dist_r = np.hypot(X - rc[0], Y - rc[1])
    disc = dist_d <= DISC_R * k
    ring = (np.abs(dist_r - RING_R * k) <= (ring_w * k) / 2) & (dist_d > (DISC_R + gap) * k)
    return _down((disc | ring).astype(np.float32), n)


def mark_rgba(n, k, mono=False, ring_w=RING_W, gap=GAP):
    """الشعار على خلفية شفافة. mono=True ⇒ أبيض صرف (للإشعارات/monochrome)."""
    alpha = mark_mask(n, k, ring_w, gap)
    if mono:
        rgb = np.full((n, n, 3), 255.0, dtype=np.float32)
    else:
        # اللون يُحسب على الشبكة المنعّمة (يكفي لتدرّج ناعم)
        X, Y = _grid(n)
        rgb = _gold_rgb(X, Y, k)
    img = np.dstack([rgb, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(img, "RGBA")


def bg_rgb(n):
    """خلفية أوبسيديان مع وهج دافئ خفيف (مثل RadialGradient في BrandMark)."""
    X, Y = _grid(n)
    d = np.hypot(X - 0.5, Y - 0.25) / 0.9
    d = np.clip(d, 0.0, 1.0)[..., None]
    a = np.array(BG_GLOW, dtype=np.float32)
    b = np.array(BG, dtype=np.float32)
    return a * (1 - d) + b * d


def launcher_legacy(n):
    """أيقونة مشغّل قديمة (قبل أندرويد 8): مربع مستدير + الشعار."""
    m = n * SS
    X, Y = _grid(m)
    # مستطيل مستدير بنصف قطر 0.22
    r = 0.22
    qx = np.abs(X - 0.5) - (0.5 - r)
    qy = np.abs(Y - 0.5) - (0.5 - r)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    tile_mask = _down((outside <= 0).astype(np.float32), n)
    base = np.dstack([bg_rgb(n), tile_mask * 255.0])
    img = Image.fromarray(base.clip(0, 255).astype(np.uint8), "RGBA")
    mark = mark_rgba(n, 1.0)
    img.alpha_composite(mark)
    return img


def adaptive_foreground(n):
    # منطقة الأمان 66/108 ⇒ نصف قطر 0.3056 ؛ أقصى امتداد للشعار 0.3505 ⇒ k=0.86
    return mark_rgba(n, 0.86)


def adaptive_mono(n):
    return mark_rgba(n, 0.86, mono=True, ring_w=BOLD_RING_W, gap=BOLD_GAP)


def splash_mark(n):
    return mark_rgba(n, 1.0)


def notif_icon(n):
    return mark_rgba(n, 1.44, mono=True, ring_w=BOLD_RING_W, gap=BOLD_GAP)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print("wrote", path, img.size)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    res = sys.argv[1]

    for d, s in DENSITIES:
        save(launcher_legacy(round(48 * s)), f"{res}/mipmap-{d}/ic_launcher.png")
        save(adaptive_foreground(round(108 * s)), f"{res}/mipmap-{d}/ic_launcher_foreground.png")
        save(adaptive_mono(round(108 * s)), f"{res}/mipmap-{d}/ic_launcher_monochrome.png")
        save(splash_mark(round(192 * s)), f"{res}/drawable-{d}/splash_mark.png")
        save(notif_icon(round(24 * s)), f"{res}/drawable-{d}/ic_stat_brand.png")

    if len(sys.argv) >= 3:
        # ورقة معاينة (للتفحّص البصري فقط، ليست جزءاً من المشروع)
        W = 1400
        sheet = Image.new("RGBA", (W, 520), (40, 40, 48, 255))
        x = 20
        icon = launcher_legacy(192)
        sheet.alpha_composite(icon, (x, 20)); x += 212
        # تكيّفي بقناع دائري
        fg = adaptive_foreground(432)
        bgim = Image.fromarray(bg_rgb(432).clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
        bgim.alpha_composite(fg)
        yy, xx = np.mgrid[0:432, 0:432]
        circ = (np.hypot(xx - 215.5, yy - 215.5) <= 216 * 0.92).astype(np.uint8) * 255
        bgim.putalpha(Image.fromarray(circ, "L"))
        sheet.alpha_composite(bgim.resize((192, 192), Image.LANCZOS), (x, 20)); x += 212
        mono = adaptive_mono(432).resize((192, 192), Image.LANCZOS)
        mb = Image.new("RGBA", (192, 192), (200, 200, 210, 255)); mb.alpha_composite(Image.eval(mono, lambda v: v))
        # monochrome: ألفا أبيض ⇒ نعرضه بالأسود على فاتح
        arr = np.array(mono); arr[..., :3] = 20
        mb = Image.new("RGBA", (192, 192), (200, 200, 210, 255)); mb.alpha_composite(Image.fromarray(arr, "RGBA"))
        sheet.alpha_composite(mb, (x, 20)); x += 212
        # السبلاش
        sp = Image.new("RGBA", (192, 340), BG + (255,))
        sp.alpha_composite(splash_mark(192), (0, 74))
        sheet.alpha_composite(sp, (x, 20)); x += 212
        # أيقونات الإشعار بخلفية رمادية (محاكاة شريط الحالة) بالأحجام 24/36/48dp
        for px in (24, 48, 96):
            n = notif_icon(px)
            bar = Image.new("RGBA", (px + 24, px + 24), (70, 70, 78, 255))
            bar.alpha_composite(n, (12, 12))
            sheet.alpha_composite(bar, (x, 20)); x += px + 36
        # الأيقونة الكبيرة
        big = launcher_legacy(300)
        sheet.alpha_composite(big, (20, 230))
        big2 = Image.new("RGBA", (300, 300), BG + (255,)); big2.alpha_composite(mark_rgba(300, 1.0), (0, 0))
        sheet.alpha_composite(big2, (340, 230))
        sheet.convert("RGB").save(sys.argv[2])
        print("preview", sys.argv[2])


if __name__ == "__main__":
    main()
