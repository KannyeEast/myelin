# The gallery's fixture images, drawn at build time (no network, no files
# from the system): wallpapers, app and tray icons, clipboard images, a
# notification avatar and photo, media cover art. Plain gradients and
# shapes, deterministic.
#
# Usage: images.py <out dir>
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
os.makedirs(out, exist_ok=True)

# Colours in the spirit of the default palette, plus a few warmer ones
HUES = [
    (138, 162, 255),
    (149, 211, 175),
    (241, 216, 165),
    (199, 155, 240),
    (152, 211, 238),
    (255, 107, 122),
    (255, 170, 110),
    (120, 200, 200),
    (230, 140, 190),
    (170, 190, 120),
    (110, 140, 220),
    (220, 200, 120),
]


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(w, h, top, bottom, angle=0.0):
    """A linear gradient from `top` to `bottom`, tilted by `angle` radians."""
    small = Image.new("RGB", (64, 64))
    px = small.load()
    ca, sa = math.cos(angle), math.sin(angle)
    for y in range(64):
        for x in range(64):
            t = ((y / 63 - 0.5) * ca + (x / 63 - 0.5) * sa) + 0.5
            px[x, y] = mix(top, bottom, max(0.0, min(1.0, t)))
    return small.resize((w, h), Image.BICUBIC)


def wallpaper(i):
    a = HUES[i % len(HUES)]
    b = HUES[(i * 5 + 3) % len(HUES)]
    dark = (12, 12, 18)
    img = gradient(1920, 1080, mix(dark, a, 0.55), mix(dark, b, 0.35), angle=0.4 + i * 0.5)
    d = ImageDraw.Draw(img, "RGBA")
    # Soft hills
    for k in range(3):
        y0 = 620 + k * 120 + (i * 37) % 80
        pts = [(x, y0 + 60 * math.sin(x / (260 + 40 * k) + i + k)) for x in range(0, 1921, 40)]
        pts += [(1920, 1080), (0, 1080)]
        d.polygon(pts, fill=mix(dark, b, 0.2 + 0.15 * k) + (220,))
    # A sun or moon
    cx, cy = 300 + (i * 211) % 1300, 220 + (i * 97) % 200
    d.ellipse((cx - 90, cy - 90, cx + 90, cy + 90), fill=mix(a, (255, 255, 255), 0.5) + (200,))
    return img.filter(ImageFilter.GaussianBlur(1))


for i in range(12):
    wallpaper(i).save(os.path.join(out, f"wall-{i + 1:02d}.jpg"), quality=88)


def tile(size, color, shape, radius_ratio=0.22, background=True):
    s = size * 4
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if background:
        d.rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * radius_ratio), fill=mix((20, 22, 30), color, 0.85) + (255,))
        fg = (250, 250, 255, 235)
    else:
        fg = color + (255,)
    m = s * 0.26
    if shape == 0:
        d.ellipse((m, m, s - m, s - m), outline=fg, width=int(s * 0.09))
    elif shape == 1:
        d.rounded_rectangle((m, m, s - m, s - m), radius=int(s * 0.08), outline=fg, width=int(s * 0.09))
    elif shape == 2:
        d.polygon([(s / 2, m), (s - m, s - m), (m, s - m)], fill=fg)
    elif shape == 3:
        for k in range(3):
            y = m + k * (s - 2 * m) / 2
            d.line((m, y, s - m, y), fill=fg, width=int(s * 0.08))
    elif shape == 4:
        d.ellipse((m, m, s - m, s - m), fill=fg)
    elif shape == 5:
        d.line((m, m, s - m, s - m), fill=fg, width=int(s * 0.1))
        d.line((m, s - m, s - m, m), fill=fg, width=int(s * 0.1))
    return img.resize((size, size), Image.LANCZOS)


for i in range(24):
    tile(128, HUES[i % len(HUES)], i % 6).save(os.path.join(out, f"app-{i + 1:02d}.png"))
for i in range(14):
    tile(32, mix(HUES[(i * 7) % len(HUES)], (230, 232, 238), 0.3), (i + 2) % 6, background=False).save(os.path.join(out, f"tray-{i + 1:02d}.png"))


def screenshot(w, h, seed):
    """A desktop-like screenshot: a bar and two windows."""
    img = gradient(w, h, mix((12, 12, 18), HUES[seed], 0.4), (12, 12, 18), angle=0.6)
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w, h // 24), fill=(28, 30, 39))
    d.rounded_rectangle((w * 0.04, h * 0.1, w * 0.55, h * 0.92), radius=10, fill=(22, 23, 31), outline=HUES[seed], width=3)
    for k in range(9):
        y = h * 0.15 + k * h * 0.07
        d.rounded_rectangle((w * 0.07, y, w * (0.2 + 0.03 * (k % 5)), y + h * 0.025), radius=4, fill=(165, 182, 207))
    d.rounded_rectangle((w * 0.58, h * 0.1, w * 0.96, h * 0.6), radius=10, fill=(40, 44, 58))
    return img


screenshot(800, 500, 0).save(os.path.join(out, "clip-shot.png"))
gradient(1200, 800, (240, 200, 150), (80, 60, 120), angle=1.2).save(os.path.join(out, "clip-photo.png"))
screenshot(400, 900, 3).save(os.path.join(out, "clip-tall.png"))
gradient(3000, 500, (40, 70, 120), (230, 150, 90), angle=0.2).save(os.path.join(out, "clip-pano.png"))


def avatar(size, color):
    img = Image.new("RGBA", (size, size), mix((30, 32, 42), color, 0.6) + (255,))
    d = ImageDraw.Draw(img)
    d.ellipse((size * 0.32, size * 0.18, size * 0.68, size * 0.54), fill=(240, 228, 214))
    d.ellipse((size * 0.16, size * 0.6, size * 0.84, size * 1.25), fill=(240, 228, 214))
    return img


avatar(96, HUES[3]).save(os.path.join(out, "avatar.png"))
avatar(96, HUES[1]).save(os.path.join(out, "avatar-2.png"))
gradient(256, 170, (150, 200, 240), (40, 90, 60), angle=0.2).save(os.path.join(out, "photo.png"))


def art(i):
    a, b = HUES[(i * 3) % len(HUES)], HUES[(i * 3 + 5) % len(HUES)]
    img = gradient(512, 512, a, b, angle=0.8 + i)
    d = ImageDraw.Draw(img, "RGBA")
    for k in range(5):
        r = 60 + k * 45
        d.ellipse((256 - r, 256 - r, 256 + r, 256 + r), outline=(255, 255, 255, 60), width=6)
    return img


for i in range(3):
    art(i).save(os.path.join(out, f"art-{i + 1}.png"))
