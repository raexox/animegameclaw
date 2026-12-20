"""Plaza kit ("Sakura Arcade Street"). Static big pieces are modelled at world position (origin = world origin,
island top at z=0); props are modelled at their own origin (bottom centre, front -Y) and placed by Plaza.luau.
Blender (x, y, z) -> Roblox (-x, z, y)."""
import math, random
import kit
from kit import box, rbox, cyl, sphere, uvsphere, torus, tube, prism

ISLAND_X, ISLAND_Y = 312, 184   # Roblox X by Z
WALK_LEN, WALK_HALF = 304, 17


def island():
    top = kit.join("Pz_IslandTop", [
        rbox((ISLAND_X, ISLAND_Y, 3), 26, (0, 0, -1.5), "grass", bevel=0.6, segs=6),
        rbox((ISLAND_X + 1.6, ISLAND_Y + 1.6, 1.4), 27, (0, 0, -2.5), "grassdark", bevel=0.5, segs=6),
    ], smooth_angle=40)
    rnd = random.Random(3)
    cliff = [
        rbox((ISLAND_X - 2, ISLAND_Y - 2, 15), 25, (0, 0, -10.4), "earth", bevel=0.4, segs=6),
        rbox((ISLAND_X - 0.6, ISLAND_Y - 0.6, 2.2), 25.5, (0, 0, -7.5), "earthdark", bevel=0.4, segs=6),
        rbox((ISLAND_X - 0.6, ISLAND_Y - 0.6, 2.2), 25.5, (0, 0, -13.5), "earthdark", bevel=0.4, segs=6),
    ]
    # Boulders hugging the cliff base break the straight line
    hx, hy = ISLAND_X / 2 - 1, ISLAND_Y / 2 - 1
    perim = 2 * (ISLAND_X + ISLAND_Y)
    n = 70
    for i in range(n):
        d = perim * i / n + rnd.uniform(-4, 4)
        if d < ISLAND_X:
            x, y = -ISLAND_X / 2 + d, -hy
        elif d < ISLAND_X + ISLAND_Y:
            x, y = hx, -ISLAND_Y / 2 + (d - ISLAND_X)
        elif d < 2 * ISLAND_X + ISLAND_Y:
            x, y = ISLAND_X / 2 - (d - ISLAND_X - ISLAND_Y), hy
        else:
            x, y = -hx, ISLAND_Y / 2 - (d - 2 * ISLAND_X - ISLAND_Y)
        # pull corner boulders onto the rounded corner
        cx = max(min(x, ISLAND_X / 2 - 26), -ISLAND_X / 2 + 26)
        cy = max(min(y, ISLAND_Y / 2 - 26), -ISLAND_Y / 2 + 26)
        v = (x - cx, y - cy)
        L = math.hypot(*v)
        if L > 26:
            x, y = cx + v[0] / L * 26, cy + v[1] / L * 26
        r = rnd.uniform(3.5, 6.5)
        cliff.append(sphere(r, (x, y, -17 + rnd.uniform(-1, 1.5)), "earthdark" if i % 3 == 0 else "earth",
                            scale=(1.2, 1.0, rnd.uniform(0.6, 0.9)), subdiv=1, rot=(0, 0, rnd.uniform(0, 360))))
    cliff = kit.join("Pz_IslandCliff", cliff, smooth_angle=20)
    foam = kit.join("Pz_Foam", [rbox((ISLAND_X + 10, ISLAND_Y + 10, 0.4), 31, (0, 0, -19.3), "white", bevel=0.1, segs=6)])
    return [top, cliff, foam]


def walkway():
    p = [box((WALK_LEN, WALK_HALF * 2, 0.4), (0, 0, 0.2), "paver", bevel=0.05)]
    x = -WALK_LEN / 2 + 6
    i = 0
    while x < WALK_LEN / 2 - 6:
        i += 1
        if abs(x) > 18:
            p.append(box((5, WALK_HALF * 2 - 3, 0.06), (x, 0, 0.42), "paveralt", bevel=0))
            if i % 2 == 0:
                p.append(box((2.4, 2.4, 0.08), (x, 0, 0.44), "lilac", bevel=0.02, rot=(0, 0, 45)))
        x += 12
    for s in (-1, 1):
        p.append(box((WALK_LEN, 1.4, 0.7), (0, s * (WALK_HALF + 0.7), 0.35), "lilac", bevel=0.2))
    # Hub rings around spawn
    p.append(cyl(15.5, 0.5, (0, 0, 0.25), "lilac", segs=48, bevel=0.1))
    p.append(cyl(13.5, 0.56, (0, 0, 0.28), "paver", segs=48, bevel=0.1))
    p.append(cyl(8, 0.6, (0, 0, 0.3), "sakuralight", segs=40, bevel=0.1))
    star = []
    for k in range(10):
        a = math.pi / 2 + k * math.pi / 5
        r = 6 if k % 2 == 0 else 2.6
        star.append((math.cos(a) * r, math.sin(a) * r))
    p.append(prism(star, 0.2, (0, 0, 0.62), "gold", bevel=0.05))
    return [kit.join("Pz_Walkway", p)]


def gantry():
    top = 46
    p = []
    for s in (-1, 1):
        y = s * 14.5
        p.append(cyl(3, 2, (0, y, 1), "dusk", segs=20, bevel=0.3))
        z, n = 2, 0
        while z < top - 2:
            n += 1
            p.append(cyl(1.8, 4, (0, y, z + 2), "white" if n % 2 == 0 else "gold", segs=20, bevel=0.15))
            z += 4
        p.append(sphere(2.5, (0, y, top), "gold", subdiv=2))
    p.append(rbox((3, 32, 3), 1, (0, 0, top - 1.5), "dusk", bevel=0.3))
    p.append(box((3.4, 32.4, 0.8), (0, 0, top - 3.2), "gold", bevel=0.2))
    p.append(rbox((5, 5, 3), 1.2, (0, 0, top - 4.5), "sakura", bevel=0.3))
    p.append(cyl(0.25, 12, (0, 0, top - 12), "steel", segs=8, bevel=0))
    return [kit.join("Pz_Gantry", p)]


def gate():
    """Torii-style gate, origin bottom centre, spanning X (width 44), front -Y."""
    p = []
    for s in (-1, 1):
        p.append(cyl(2.3, 1.6, (s * 15.5, 0, 0.8), "ink", segs=16, bevel=0.2))
        p.append(cyl(1.6, 22, (s * 15.5, 0, 12.6), "torii", segs=16, bevel=0.15, r2=1.4))
        p.append(tube([(s * 22.8, 0, 26.6), (s * 21, 0, 26.1)], 0.7, "ink", segs=8))
    p.append(box((40, 3, 2.2), (0, 0, 24.2), "torii", bevel=0.25))
    p.append(box((44, 3.6, 1.2), (0, 0, 25.9), "ink", bevel=0.25))
    for s in (-1, 1):
        p.append(box((3.6, 3.0, 1.4), (s * 22.8, 0, 26.1), "ink", bevel=0.25, rot=(0, -s * 12, 0)))
    p.append(box((34, 2, 1.2), (0, 0, 19.5), "torii", bevel=0.2))
    p.append(box((23, 0.8, 5.8), (0, 0.1, 21.8), "gold", bevel=0.2))
    return [kit.join("Pz_Gate", p)]


def leaderboard():
    p = [rbox((14, 5, 1.6), 1.4, (0, 0, 0.8), "dusk", bevel=0.2)]
    for s in (-1, 1):
        p.append(cyl(0.6, 15, (s * 6.4, 0, 8.6), "gold", segs=12, bevel=0.1))
        p.append(sphere(0.9, (s * 6.4, 0, 16.3), "gold", subdiv=1))
    p.append(rbox((13, 1.2, 14.6), 0.6, (0, 0.2, 9.4), "ink", bevel=0.2))
    star = []
    for k in range(10):
        a = math.pi / 2 + k * math.pi / 5
        r = 1.5 if k % 2 == 0 else 0.7
        star.append((math.cos(a) * r, math.sin(a) * r))
    p.append(prism(star, 0.6, (0, 0, 20.0), "gold", bevel=0.12, rot=(90, 0, 0)))
    return [kit.join("Pz_Leaderboard", p)]


def sakura(name, seed, scale=1.0):
    r = random.Random(seed)
    s = scale
    p = [cyl(0.85 * s, 6 * s, (0, 0, 3 * s), "trunk", segs=10, bevel=0.1, r2=0.65 * s)]
    p.append(tube([(0, 0, 5.5 * s), (0.5 * s, 0.9 * s, 8 * s), (0.9 * s, 1.6 * s, 9.6 * s)],
                  [0.65 * s, 0.5 * s, 0.4 * s], "trunk", segs=8))
    p.append(tube([(0, 0, 5 * s), (-1.4 * s, -0.4 * s, 7.6 * s), (-2.2 * s, -0.6 * s, 8.8 * s)],
                  [0.5 * s, 0.38 * s, 0.3 * s], "trunk", segs=8))
    crown = (0.4 * s, 0.6 * s, 10.2 * s)
    blobs = [((0, 0, 1.2), 3.9), ((3, 1, -0.2), 2.9), ((-3, -0.8, 0), 3.0), ((0.6, -3, -0.4), 2.6),
             ((-0.8, 3, 0.2), 2.7), ((1.4, 0.4, 3.0), 2.4), ((-1.6, 1.2, 2.4), 2.1)]
    for i, (o, d) in enumerate(blobs):
        k = r.uniform(0.9, 1.1)
        p.append(sphere(d * s * k, (crown[0] + o[0] * s, crown[1] + o[1] * s, crown[2] + o[2] * s),
                        "sakuralight" if i % 3 == 2 else "sakura", subdiv=2,
                        scale=(1, 1, 0.82), rot=(0, 0, r.uniform(0, 360))))
    return kit.join(name, p, smooth_angle=50)


def lantern():
    p = [cyl(1.1, 0.8, (0, 0, 0.4), "ink", segs=12, bevel=0.15),
         cyl(0.3, 9, (0, 0, 5), "dusk", segs=8, bevel=0.05),
         box((0.4, 2.6, 0.4), (0, -1.1, 9.2), "dusk", bevel=0.08),
         cyl(0.95, 2.2, (0, -2.2, 7.9), "cream", segs=14, bevel=0.3),
         cyl(1.05, 0.35, (0, -2.2, 9.15), "ink", segs=14, bevel=0.08),
         cyl(1.05, 0.35, (0, -2.2, 6.65), "ink", segs=14, bevel=0.08),
         cyl(1.0, 0.3, (0, -2.2, 7.9), "torii", segs=14, bevel=0.05),
         cyl(0.12, 0.7, (0, -2.2, 9.6), "ink", segs=6, bevel=0)]
    return kit.join("Pz_Lantern", p)


def bench():
    wood = "#D69460"
    p = []
    for s in (-1, 1):
        p.append(box((0.6, 2.2, 1.6), (s * 2.6, 0, 0.8), "dusk", bevel=0.12))
        p.append(box((0.5, 0.4, 1.6), (s * 2.6, 1.0, 2.4), "dusk", bevel=0.1))
    for i in range(3):
        p.append(box((6.4, 0.7, 0.3), (0, -0.8 + i * 0.8, 1.75), wood, bevel=0.1))
    p.append(box((6.4, 0.3, 1.2), (0, 1.15, 2.9), wood, bevel=0.1, rot=(-12, 0, 0)))
    return kit.join("Pz_Bench", p)


def gashapon():
    p = [rbox((3, 3, 3.6), 0.6, (0, 0, 1.8), "tint", bevel=0.15),
         box((2.2, 0.2, 1.6), (0, -1.55, 2.0), "white", bevel=0.05),
         cyl(0.55, 0.4, (0, -1.75, 2.2), "gold", segs=12, bevel=0.08, rot=(90, 0, 0)),
         box((1.0, 0.3, 0.7), (0, -1.6, 1.0), "ink", bevel=0.05),
         cyl(1.6, 0.4, (0, 0, 3.8), "ink", segs=20, bevel=0.1),
         uvsphere(1.55, (0, 0, 5.2), "#D6F4FF", segs=18, rings=10, zmin=-1.4)]
    r = random.Random(5)
    for i in range(7):
        p.append(sphere(0.4, (r.uniform(-0.7, 0.7), r.uniform(-0.7, 0.7), 4.3 + r.uniform(0, 0.5)),
                        ["sakura", "gold", "lilac", "#28C4D2", "#6CCE58"][i % 5], subdiv=1))
    return kit.join("Pz_Gashapon", p)


def vending():
    p = [rbox((4.4, 3, 8), 0.5, (0, 0, 4), "tint", bevel=0.15),
         box((2.9, 0.2, 5), (-0.4, -1.52, 4.8), "dusk", bevel=0.05),
         box((0.7, 0.2, 3), (1.65, -1.52, 4.8), "white", bevel=0.05),
         box((2.9, 0.3, 0.9), (-0.4, -1.55, 1.2), "ink", bevel=0.05)]
    cols = ["sakura", "gold", "#28C4D2", "lilac"]
    for row in range(3):
        for col in range(4):
            p.append(cyl(0.22, 1.0, (-1.45 + col * 0.7, -1.68, 3.2 + row * 1.5), cols[(row + col) % 4], segs=8,
                         bevel=0.04))
    return kit.join("Pz_Vending", p)


def flowerbed():
    p = [rbox((16, 8, 0.8), 1.2, (0, 0, 0.4), "paveralt", bevel=0.15),
         rbox((15, 7, 0.82), 0.9, (0, 0, 0.42), "earthdark", bevel=0.1)]
    r = random.Random(11)
    cols = ["sakura", "gold", "lilac", "white", "red"]
    for i in range(22):
        x, y = r.uniform(-6.6, 6.6), r.uniform(-2.8, 2.8)
        p.append(sphere(r.uniform(0.6, 0.9), (x, y, 1.0), "leaf", subdiv=1))
        p.append(sphere(0.35, (x, y, 1.6), cols[i % 5], subdiv=1))
    return kit.join("Pz_FlowerBed", p)


def hedge():
    """Straight hedge segment 20 long (X), origin bottom centre."""
    p = [rbox((20, 2.6, 2.4), 1.2, (0, 0, 1.2), "leaf", bevel=0.4)]
    r = random.Random(2)
    for i in range(9):
        p.append(sphere(r.uniform(1.1, 1.5), (-8.8 + i * 2.2, r.uniform(-0.3, 0.3), 2.3), "leaf", subdiv=1,
                        scale=(1, 1, 0.75)))
    return kit.join("Pz_Hedge", p, smooth_angle=50)


def cloud():
    r = random.Random(7)
    p = [sphere(r.uniform(6, 11), ((k - 2) * 8, r.uniform(-3, 3), r.uniform(-1.5, 3)), "white", subdiv=2,
                scale=(1, 0.8, 0.75)) for k in range(5)]
    return kit.join("Pz_Cloud", p, smooth_angle=60)


def build():
    kit.scene()
    kit.clear("Pz_")
    objs = island() + walkway() + gantry() + gate() + leaderboard()
    objs += [sakura("Pz_Sakura", 4), sakura("Pz_SakuraB", 9, 0.85), lantern(), bench(), gashapon(), vending(),
             flowerbed(), hedge(), cloud()]
    return objs


if __name__ == "__main__":
    print({o.name: kit.tris(o) for o in build()})
