"""Makes the game-page thumbnails (1920x1080) in art/. Run: python tools/make_thumbs.py"""
import math, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1920, 1080
ART = os.path.join(os.path.dirname(__file__), "..", "art")
FONT = "C:/Windows/Fonts/seguibl.ttf"
PINK, CYAN, GREEN, GOLD = (255, 45, 150), (90, 255, 255), (118, 255, 3), (255, 205, 60)


def gradient(top, bottom):
    img = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return img


def glow(img, draw_fn, radius=28):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer))
    img.paste(layer.filter(ImageFilter.GaussianBlur(radius)), (0, 0), layer.filter(ImageFilter.GaussianBlur(radius)))
    img.paste(layer, (0, 0), layer)


def text(img, xy, s, size, fill, stroke=PINK, anchor="mm", sw=10):
    d = ImageDraw.Draw(img)
    d.text(xy, s, font=ImageFont.truetype(FONT, size), fill=fill, stroke_width=sw, stroke_fill=stroke, anchor=anchor)


def chipmaster(d, cx, cy, r):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(110, 95, 190, 255))
    for ex in (-0.33, 0.33):
        d.ellipse([cx + ex * r - r * 0.13, cy - r * 0.45, cx + ex * r + r * 0.13, cy - r * 0.2], fill=(170, 255, 255, 255))
    d.ellipse([cx - r * 0.55, cy - r * 0.05, cx + r * 0.55, cy + r * 0.7], fill=(200, 30, 120, 255))
    n = 7
    for i in range(n):
        x0 = cx - r * 0.5 + i * (r / n)
        d.polygon([(x0, cy), (x0 + r / n, cy), (x0 + r / (2 * n), cy + r * 0.16)], fill=(255, 255, 255, 255))
    d.rectangle([cx + r * 0.75, cy + r * 0.1, cx + r * 1.05, cy + r * 0.32], fill=(20, 150, 90, 255), outline=(0, 255, 200, 255), width=8)


def beacon(d, cx, base, h, left=True):
    w = 90
    for i in range(6):  # stacked tower rings
        y = base - i * h / 6
        d.rectangle([cx - w + i * 6, y - h / 6 + 8, cx + w - i * 6, y], fill=(40, 55, 90, 255), outline=(90, 255, 255, 255), width=5)
    top = base - h
    if left:
        d.polygon([(cx, top - 55), (cx - 900, top - 330), (cx - 900, top + 160)], fill=(255, 230, 120, 70))
    d.polygon([(cx, top - 55), (cx + 900, top - 300), (cx + 900, top + 120)], fill=(255, 230, 120, 50))
    d.ellipse([cx - 55, top - 110, cx + 55, top], fill=(255, 230, 120, 255))


def steps(d, x, y, n, dx, dy, colors):
    for i in range(n):
        c = colors[i % len(colors)]
        d.rounded_rectangle([x + i * dx, y - i * dy, x + i * dx + 210, y - i * dy + 30], 14, fill=c + (255,))


# 1: two floors, two bosses
img = gradient((20, 10, 45), (60, 20, 90))
glow(img, lambda d: (chipmaster(d, 560, 420, 260), steps(d, 120, 930, 5, 110, 70, [(90, 255, 255), (150, 90, 255), (255, 90, 230)])))
glow(img, lambda d: beacon(d, 1430, 900, 560, left=False))
text(img, (W // 2, 120), "2 FLOORS. 2 BOSSES.", 120, (255, 255, 255))
text(img, (W // 2, 1000), "CHIPMASTER OBBY", 96, (255, 255, 255), sw=8)
img.save(os.path.join(ART, "thumb1.png"))

# 2: the Beacon Engine / Storm Harbor
img = gradient((10, 20, 50), (10, 60, 90))
d = ImageDraw.Draw(img)
for i in range(14):  # waves
    y = 880 + i * 16
    d.line([(x, y + 14 * math.sin(x / 70 + i)) for x in range(0, W, 12)], fill=(40, 140, 200), width=6)
glow(img, lambda d: beacon(d, 1200, 880, 600))
glow(img, lambda d: steps(d, 160, 820, 4, 150, 110, [(90, 255, 255), (118, 255, 3)]))
text(img, (60, 130), "FLOOR 2:", 90, GOLD, stroke=(10, 20, 50), anchor="lm")
text(img, (60, 250), "STORM HARBOR", 130, (255, 255, 255), stroke=(0, 120, 200), anchor="lm")
text(img, (60, 370), "Climb the Beacon Engine", 70, CYAN, stroke=(10, 20, 50), anchor="lm", sw=6)
img.save(os.path.join(ART, "thumb2.png"))

# 3: wall jumps + every platform
img = gradient((25, 10, 40), (70, 15, 70))
d = ImageDraw.Draw(img)
glow(img, lambda d: (d.rectangle([1150, 120, 1260, 1080], fill=(150, 90, 255, 255)), d.rectangle([1560, 0, 1670, 960], fill=(90, 255, 255, 255))))
glow(img, lambda d: [d.ellipse([(1275 if i % 2 == 0 else 1505), 900 - 160 * i, (1315 if i % 2 == 0 else 1545), 940 - 160 * i], fill=GOLD + (255,)) for i in range(6)], 12)
text(img, (80, 360), "WALL JUMP", 150, (255, 255, 255), anchor="lm")
text(img, (80, 520), "YOUR WAY UP", 110, CYAN, stroke=(25, 10, 40), anchor="lm")
text(img, (80, 760), "Xbox  •  Phone  •  PC", 80, GREEN, stroke=(25, 10, 40), anchor="lm", sw=6)
text(img, (80, 960), "CHIPMASTER OBBY", 80, (255, 255, 255), anchor="lm", sw=8)
img.save(os.path.join(ART, "thumb3.png"))
print("ok")
