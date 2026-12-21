"""Painted artwork for the One Piece ("Grand Crew") machine, prize chest and display case. Plain Python + Pillow:
    python art/blender/onepiece_paint.py
Writes transparent PNGs to art/textures/onepiece/; onepiece.py projects them onto the wood and bakes.
Shapes are drawn 3x oversized and scaled down. y points down, like the image."""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "textures", "onepiece")
SS = 3
INK, BONE, STRAW, STRAWDK, RED = "#3A1712", "#F3EBD8", "#F2B51F", "#B9791A", "#C22A25"
NAVY, BLUE, MID, PALE, FOAM = "#17305A", "#2A5488", "#5C93B8", "#A9CBD6", "#F0EBDA"


def spline(pts, n=24):
    """Catmull-Rom through pts."""
    p = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                    + (3 * b - a - 3 * c + d) * t ** 3)
                             for a, b, c, d in zip(p[i - 1], p[i], p[i + 1], p[i + 2])))
    return out + [pts[-1]]


def resample(pts, n):
    ds = [0.0]
    for a, b in zip(pts, pts[1:]):
        ds.append(ds[-1] + math.dist(a, b))
    out, j = [], 0
    for i in range(n):
        d = ds[-1] * i / (n - 1)
        while j < len(ds) - 2 and ds[j + 1] < d:
            j += 1
        f = (d - ds[j]) / max(1e-9, ds[j + 1] - ds[j])
        out.append((pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f, pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f))
    return out


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def poly(self, pts, fill):
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill)

    def line(self, pts, width, fill):
        """Round-capped line; width may be a function of t in 0..1 (brush taper)."""
        pts = resample(pts, max(8, len(pts) * 2))
        n = len(pts)
        for i, (x, y) in enumerate(pts):
            r = (width(i / (n - 1)) if callable(width) else width) / 2 * SS
            if r > 0.3:
                self.d.ellipse((x * SS - r, y * SS - r, x * SS + r, y * SS + r), fill=fill)
                if i:
                    q = pts[i - 1]
                    self.d.line((q[0] * SS, q[1] * SS, x * SS, y * SS), fill=fill, width=max(1, int(2 * r)))

    def dot(self, x, y, rx, fill, ry=None):
        ry = ry or rx
        self.d.ellipse(((x - rx) * SS, (y - ry) * SS, (x + rx) * SS, (y + ry) * SS), fill=fill)

    def save(self, name):
        os.makedirs(OUT, exist_ok=True)
        im = self.im.resize((self.w, self.h), Image.LANCZOS)
        im.save(os.path.join(OUT, name + ".png"))


def ell(cx, cy, rx, ry, a0=0, a1=360, n=60):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def skull(c, cx, cy, s):
    """Straw-hat skull over crossbones. s = half width of the crossed bones; o = outline."""
    u = s / 110.0
    o = 4.5 * u
    P = lambda x, y: (cx + x * u, cy + y * u)
    for grow, col in ((o, INK), (0, BONE)):
        for sx in (-1, 1):
            a, b = P(-92 * sx, -84), P(92 * sx, 92)
            c.line([a, b], 21 * u + 2 * grow, col)
            ang = math.atan2(b[1] - a[1], b[0] - a[0])
            for (x, y), sg in ((a, -1), (b, 1)):
                for off in (-1, 1):
                    kx = x + math.cos(ang) * 7 * u * sg - math.sin(ang) * 13 * u * off
                    ky = y + math.sin(ang) * 7 * u * sg + math.cos(ang) * 13 * u * off
                    c.dot(kx, ky, 14 * u + grow, col)
    # jaw then cranium
    jaw = lambda g: spline([P(-46 - g, 30), P(-41 - g, 62), P(-30 - g, 86 + g), P(0, 93 + g), P(30 + g, 86 + g),
                            P(41 + g, 62), P(46 + g, 30)])
    og = o / u
    c.poly(jaw(og), INK)
    c.poly(ell(*P(0, 0), 70 * u + o, 57 * u + o), INK)
    c.poly(ell(*P(0, 0), 70 * u, 57 * u), BONE)
    c.poly(jaw(0), BONE)
    # teeth: two lip lines and verticals
    for y, w in ((42, 38), (60, 37), (76, 32)):
        c.line(spline([P(-w, y - 4), P(0, y), P(w, y - 4)]), 3.4 * u, INK)
    for x in (-22, -7.5, 7.5, 22):
        c.line([P(x, 41), P(x * 0.86, 89)], 3.2 * u, INK)
    for sx in (-1, 1):
        c.dot(*P(sx * 29, 9), 20 * u, INK, 20 * u)
    c.dot(*P(0, 31), 6.5 * u, INK, 7.5 * u)
    # hat: dome, band, brim
    dome = lambda g: ell(*P(0, -30), (62 + g) * u, (60 + g) * u, 180, 360)
    c.poly(dome(og), INK)
    c.poly(dome(0), STRAW)
    rng = random.Random(4)
    for _ in range(16):  # straw flecks
        x, y = rng.uniform(-42, 42), rng.uniform(-80, -60)
        if (x / 58) ** 2 + ((y + 30) / 56) ** 2 < 0.9:
            c.line([P(x, y), P(x + 5, y + 3)], 2 * u, STRAWDK)
    c.poly([P(-63, -48), P(63, -48), P(66, -28), P(-66, -28)], RED)
    c.line(spline([P(-60, -48), P(0, -51), P(60, -48)]), 3 * u, INK)
    c.poly(ell(*P(0, -24), 106 * u + o, 13 * u + o), INK)
    c.poly(ell(*P(0, -24), 106 * u, 13 * u), STRAW)
    c.line(spline([P(-88, -21), P(0, -15), P(88, -21)]), 2.4 * u, STRAWDK)


def curl(c, x0, y0, w, h, flip=False, claws=True, seed=1, stripes=9):
    """One breaking wave curling to the right (or left with flip) in a w x h box whose base-left is (x0, y0)."""
    def T(p):
        x = 1 - p[0] if flip else p[0]
        return (x0 + x * w, y0 - p[1] * h)
    n = 90
    back = resample(spline([(-0.25, -0.05), (0.02, 0.16), (0.17, 0.48), (0.34, 0.82), (0.56, 0.99), (0.78, 0.95),
                            (0.93, 0.8), (0.97, 0.62)]), n)
    face = resample(spline([(1.25, -0.05), (0.92, 0.06), (0.66, 0.2), (0.53, 0.42), (0.55, 0.62), (0.68, 0.72),
                            (0.84, 0.7), (0.97, 0.62)]), n)
    o = max(2.0, h * 0.011)
    mix = lambda s: [(b[0] + (f[0] - b[0]) * s, b[1] + (f[1] - b[1]) * s) for b, f in zip(back, face)]
    ribbon = lambda s0, s1: [T(p) for p in mix(s0)] + [T(p) for p in reversed(mix(s1))]
    c.poly(ribbon(-0.02, 1.02), NAVY)
    cols = [BLUE, NAVY, MID, NAVY, PALE, BLUE, NAVY, MID, PALE]
    for i in range(stripes):
        s0 = 0.06 + i * 0.92 / stripes
        c.poly(ribbon(s0, s0 + 0.62 / stripes), cols[i % len(cols)])
    # foam cap along the back with a scalloped lower edge
    rng = random.Random(seed)
    cap0 = int(n * 0.42)
    lower = []
    for i in range(cap0, n):
        t = (i - cap0) / (n - cap0)
        depth = 0.42 * math.sin(math.pi * min(1, t * 0.8 + 0.08)) + 0.05
        b, f = back[i], face[i]
        lower.append((b[0] + (f[0] - b[0]) * depth, b[1] + (f[1] - b[1]) * depth))
    cap = [T(p) for p in back[cap0:]] + [T(p) for p in reversed(lower)]
    for p in lower[::3]:
        c.dot(*T(p), h * 0.034 + o, NAVY)
    c.line([T(p) for p in back[int(n * .3):]], o * 2.2, NAVY)
    c.poly(cap, FOAM)
    for k, p in enumerate(lower[::3]):
        c.dot(*T(p), h * (0.034 if k % 2 else 0.026), FOAM)
    for p in back[cap0::4]:
        c.dot(*T(p), h * 0.03 + o, NAVY)
    for p in back[cap0::4]:
        c.dot(*T(p), h * 0.03, FOAM)
    # pale-blue scallops inside the foam
    for p in lower[2::6]:
        q = T((p[0], p[1] + 0.045))
        c.line(ell(q[0], q[1], h * 0.028, h * 0.022, 20, 200, 12), o * 0.9, MID)
    # claw fingers reaching off the lip
    if claws:
        lip = face[int(n * 0.62):] + [back[-3], back[-7], back[-11], back[-15]]
        idx = [int(i * (len(lip) - 1) / 13) for i in range(14)]
        fingers = []
        for k, i in enumerate(idx):
            p = lip[i]
            a = math.radians(-105 + 75 * k / 13 + rng.uniform(-8, 8))
            L = (0.13 if k % 2 else 0.09) * (0.75 + 0.5 * k / 13)
            q1 = (p[0] + math.cos(a) * L * 0.6, p[1] + math.sin(a) * L * 0.6)
            q2 = (q1[0] + math.cos(a - 1.0) * L * 0.55, q1[1] + math.sin(a - 1.0) * L * 0.55)
            fingers.append(spline([T(p), T(q1), T(q2)], 8))
        for grow, col in ((o * 2, NAVY), (0, FOAM)):
            for f in fingers:
                c.line(f, lambda t: h * 0.062 * (1 - t) ** 0.8 + h * 0.012 + grow, col)
        for f in fingers:
            c.line(f[2:-3], o * 0.7, PALE)
        for _ in range(16):  # spray
            c.dot(*T((rng.uniform(0.62, 1.12), rng.uniform(0.74, 1.12))), rng.uniform(0.006, 0.014) * h, FOAM)


def swell(c, x0, x1, y, amp, wl, phase, depth, seed=0, foam=True):
    """Rolling water band across the picture: striped body with a foam edge."""
    xs = [x0 + (x1 - x0) * i / 160 for i in range(161)]
    top = lambda x: y - amp * (math.sin(2 * math.pi * (x / wl) + phase) + 0.35 * math.sin(4.3 * math.pi * x / wl + phase))
    c.poly([(x, top(x)) for x in xs] + [(x1, y + depth), (x0, y + depth)], NAVY)
    bands = 7
    for b, col in zip(range(bands), (BLUE, PALE, NAVY, MID, NAVY, BLUE, MID)):
        s0 = depth * (0.1 + b * 0.13)
        f = lambda x, s: top(x) * (1 - s / depth * 0.75) + y * (s / depth * 0.75) + s
        c.poly([(x, f(x, s0)) for x in xs] + [(x, f(x, s0 + depth * 0.06)) for x in reversed(xs)], col)
    if foam:
        c.line([(x, top(x)) for x in xs], lambda t: amp * (0.16 + 0.14 * math.sin(t * 40 + seed) ** 2), FOAM)
        rng = random.Random(seed)
        for x in xs[::5]:
            if math.sin(2 * math.pi * (x / wl) + phase) > 0.15:
                c.dot(x, top(x) + amp * 0.15, amp * rng.uniform(0.12, 0.22), FOAM)
                c.dot(x + amp * 0.2, top(x) - amp * rng.uniform(0.3, 0.6), amp * 0.05, FOAM)


def fuji(c, x, y, s):
    c.poly([(x - s * 1.5, y), (x - s * 0.22, y - s * 0.95), (x + s * 0.22, y - s * 0.95), (x + s * 1.5, y)], NAVY)
    c.poly([(x - s * 0.75, y - s * 0.52), (x - s * 0.2, y - s * 0.92), (x + s * 0.2, y - s * 0.92),
            (x + s * 0.75, y - s * 0.52), (x + s * 0.4, y - s * 0.62), (x + s * 0.15, y - s * 0.44),
            (x - s * 0.15, y - s * 0.64), (x - s * 0.42, y - s * 0.46)], FOAM)


def snowcap(c, x, y, w, h):
    """The big foreground swell of the print, peaked like a snowy mountain."""
    L = spline([(x - w, y), (x - w * 0.5, y - h * 0.42), (x - w * 0.12, y - h * 0.9), (x, y - h)])
    R = spline([(x, y - h), (x + w * 0.14, y - h * 0.86), (x + w * 0.5, y - h * 0.4), (x + w, y)])
    c.line(L + R, h * 0.05, NAVY)
    c.poly(L + R, FOAM)
    rng = random.Random(int(x))
    for i in range(15):  # water streaks running down from the foam cap
        t = (i + 0.5) / 15 * 2 - 1
        bx, tx = x + t * w * 0.95, x + t * w * 0.5
        ty = y - h * (1 - abs(t) * 0.55) * rng.uniform(0.5, 0.68)
        c.line([(tx, ty), ((tx + bx) / 2, (ty + y) / 2 - h * 0.02), (bx, y + 6)],
               lambda q: w * 0.115 * q ** 0.7 + 1, (NAVY, BLUE, NAVY, MID)[i % 4])
    for i in range(12):
        t = rng.uniform(-0.3, 0.3)
        c.dot(x + t * w, y - h * (1 - abs(t) * 1.25) * rng.uniform(0.7, 0.85), h * 0.012, MID)


def machine_front():
    # base front is 11.6 x 3.5 studs; the control deck hides the top 1 stud, the chute sits at the left
    c = Canvas(2048, 618)
    swell(c, -50, 2100, 440, 40, 760, 0.4, 220, 3)
    curl(c, 1350, 575, 600, 440, flip=True, seed=2)
    fuji(c, 1330, 470, 46)
    swell(c, -50, 2100, 505, 32, 620, 2.2, 160, 5)
    snowcap(c, 1600, 632, 300, 200)
    curl(c, 640, 640, 380, 330, seed=6)
    swell(c, -50, 2100, 572, 22, 520, 0.9, 90, 8)
    skull(c, 1130, 408, 172)
    c.save("machine_front")


def machine_side(name, flip):
    # base side is 8.6 x 3.5 studs
    c = Canvas(1536, 626)
    swell(c, -50, 1600, 430, 44, 640, 1.2, 220, 4)
    curl(c, 820 if not flip else 20, 590, 680, 540, flip=not flip, seed=3)
    x = 520 if not flip else 1010
    fuji(c, x, 470, 58)
    swell(c, -50, 1600, 520, 32, 560, 2.9, 160, 7)
    snowcap(c, 1120 if not flip else 400, 650, 300, 200)
    swell(c, -50, 1600, 580, 22, 470, 0.5, 90, 9)
    skull(c, 520 if not flip else 1016, 300, 225)
    c.save(name)


def gaps(c, n):
    """Dark seams between the display case's boards (its panels are single flat faces)."""
    for i in range(1, n):
        x = c.w * i / n
        c.line([(x, 0), (x, c.h)], 7, "#3A0D0E")
        c.line([(x + 6, 0), (x + 6, c.h)], 3, "#D0584A")


def case_back():
    # back wall 4.6 x 7 : skull above, waves at the foot
    c = Canvas(1024, 1558)
    swell(c, -50, 1100, 1350, 40, 620, 1.0, 260, 2)
    curl(c, -40, 1480, 540, 480, seed=2)
    curl(c, 640, 1470, 440, 380, flip=True, seed=5)
    fuji(c, 590, 1385, 48)
    snowcap(c, 300, 1550, 300, 210)
    swell(c, -50, 1100, 1460, 30, 560, 2.6, 180, 6)
    skull(c, 512, 560, 400)
    gaps(c, 5)
    c.save("case_back")


def case_base(name, w):
    # low swirling waves around the case's base
    c = Canvas(w, 300)
    swell(c, -50, w + 50, 215, 26, w * 0.62, 1.1, 130, 3)
    curl(c, 5, 292, w * 0.36, 272, seed=4, stripes=7)
    curl(c, w * 0.66, 292, w * 0.33, 250, flip=True, seed=7, stripes=7)
    swell(c, -50, w + 50, 252, 18, w * 0.55, 3.4, 80, 6, foam=False)
    gaps(c, 5)
    c.save(name)


def chest_front():
    # recessed front panel of the prize chest, 5.16 x 3.05: skull over waves that climb both corners
    c = Canvas(1400, 828)
    swell(c, -50, 1450, 742, 20, 520, 0.6, 120, 3)
    curl(c, -20, 800, 290, 330, seed=4, stripes=7)
    curl(c, 1130, 800, 290, 330, flip=True, seed=7, stripes=7)
    curl(c, 930, 830, 230, 200, flip=True, seed=9, stripes=6)
    swell(c, -50, 1450, 782, 14, 430, 2.4, 70, 6)
    skull(c, 700, 440, 345)
    c.save("chest_front")


def chest_side():
    # side panel 4.96 x 3.05: waves climbing the front and back corners, no skull
    c = Canvas(1346, 828)
    swell(c, -50, 1400, 735, 22, 500, 1.4, 120, 5)
    curl(c, -20, 805, 300, 390, seed=5, stripes=7)
    curl(c, 1040, 805, 320, 470, flip=True, seed=8, stripes=7)
    curl(c, 210, 830, 220, 210, seed=11, stripes=6)
    swell(c, -50, 1400, 782, 14, 410, 3.0, 70, 8)
    c.save("chest_side")


def boards(name, w, h, n):
    c = Canvas(w, h)
    gaps(c, n)
    c.save(name)


def marquee_carve():
    """Carved relief for the marquee board: white strokes = grooves (used for colour and bump)."""
    w, h = 2048, 330
    c = Canvas(w, h)
    W = "#FFFFFF"

    def spiral(cx, cy, r, turns, a0, sg):
        pts = [(cx + sg * r * (1 - t) * math.cos(a0 + t * turns * 2 * math.pi),
                cy + r * (1 - t) * math.sin(a0 + t * turns * 2 * math.pi)) for t in [i / 60 * 0.9 for i in range(61)]]
        c.line(pts, lambda t: 9 - 4 * t, W)

    for sg, ox in ((1, 0), (-1, w)):
        X = lambda x: ox + sg * x
        # the big curl at the outer end
        for k, off in enumerate((0, 24, 48)):
            c.line(spline([(X(40 + off * 1.5), 292), (X(82 + off * 1.1), 180 + off * .6), (X(150 + off * .6), 92 + off),
                           (X(238), 62 + off * 1.1), (X(300 - off), 104 + off * .7), (X(290 - off), 150)]), 9, W)
        for i in range(5):
            c.line(spline([(X(238 + i * 22), 62 + i * 14), (X(262 + i * 22), 40 + i * 20), (X(286 + i * 20), 48 + i * 24)]),
                   lambda t: 9 * (1 - t) + 3, W)
        # rolling scrolls toward the skull
        for bx, by, r in ((420, 236, 46), (575, 214, 54), (735, 240, 44)):
            spiral(X(bx), by, r, 1.4, math.pi * 0.9, sg)
            c.line(spline([(X(bx - 150), by + 46), (X(bx - 85), by + 24), (X(bx - r), by - 14)]), 8, W)
        for off in (0, 26):
            c.line(spline([(X(130), 300 - off * .5), (X(330), 292 - off), (X(500), 304 - off), (X(660), 288 - off),
                           (X(850), 300 - off)]), 8, W)
        for bx, by, r in ((380, 120, 9), (450, 74, 7), (520, 128, 8), (640, 92, 9), (700, 140, 6), (345, 60, 6)):
            c.dot(X(bx), by, r, W)
    c.save("marquee_carve")


if __name__ == "__main__":
    machine_front()
    machine_side("machine_right", False)
    machine_side("machine_left", True)
    case_back()
    case_base("case_front", 1100)
    case_base("case_side", 1000)
    boards("case_boards", 1024, 512, 7)
    chest_front()
    chest_side()
    marquee_carve()
    print("painted", sorted(os.listdir(OUT)))
