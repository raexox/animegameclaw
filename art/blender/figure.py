"""Chibi display figure (one showcase figure; the rest of the roster uses rigs later).
Origin = stand bottom centre, front -Y. Sits on the display case trim (case-local y 3.4).
Meshes: Fig_Stand (tint = rarity), Fig_Chibi (fixed skin/face/legs), Fig_ChibiOutfit (tint = figure accent),
Fig_ChibiHair (tint = hair colour)."""
import math
import kit
from kit import cyl, sphere, uvsphere, torus, tube

STAND = 0.3
HEAD = (0, 0, STAND + 2.95)


def stand():
    return kit.join("Fig_Stand", [
        cyl(1.5, STAND, (0, 0, STAND / 2), "tint", segs=32, bevel=0.1),
        torus(1.5, 0.08, (0, 0, STAND), "gold", segs=32, rsegs=6),
    ])


def chibi():
    z = STAND
    p = []
    for s in (-1, 1):
        p.append(cyl(0.24, 0.8, (s * 0.28, 0, z + 0.5), "dusk", segs=12, bevel=0.06))
        p.append(sphere(0.3, (s * 0.28, -0.08, z + 0.13), "white", scale=(1, 1.4, 0.6), subdiv=2))
        p.append(sphere(0.2, (s * 0.86, -0.12, z + 0.9), "skin", subdiv=2))
        p.append(sphere(0.2, (s * 1.0, 0.02, HEAD[2] - 0.05), "skin", subdiv=2))
        # eyes: tall ink ovals following the face curve, white glint, blush below
        p.append(sphere(0.26, (s * 0.36, -0.875, HEAD[2] - 0.1), "eye", scale=(0.75, 0.35, 1.15), subdiv=2,
                        rot=(0, 0, s * 20)))
        p.append(sphere(0.08, (s * 0.31, -0.955, HEAD[2] + 0.03), "white", subdiv=1))
        p.append(sphere(0.14, (s * 0.62, -0.72, HEAD[2] - 0.33), "blush", scale=(1.3, 0.3, 0.7), subdiv=1,
                        rot=(0, 0, s * 35)))
    p.append(cyl(0.2, 0.3, (0, 0, z + 2.02), "skin", segs=10, bevel=0.04))
    p.append(sphere(1.0, HEAD, "skin", scale=(1.05, 0.95, 0.95), subdiv=3))
    p.append(sphere(0.07, (0, -0.875, HEAD[2] - 0.4), "eye", scale=(1.6, 0.4, 0.8), subdiv=1))
    p.append(cyl(0.6, 0.16, (0, 0, z + 0.98), "ink", segs=20, bevel=0.04))
    return kit.join("Fig_Chibi", p, smooth_angle=60)


def outfit():
    z = STAND
    p = [cyl(0.58, 1.0, (0, 0, z + 1.4), "tint", segs=20, bevel=0.2, r2=0.48)]
    for s in (-1, 1):
        p.append(sphere(0.26, (s * 0.55, 0, z + 1.8), "tint", subdiv=2))
        p.append(tube([(s * 0.55, 0, z + 1.8), (s * 0.78, -0.05, z + 1.4), (s * 0.84, -0.1, z + 1.05)],
                      [0.19, 0.17, 0.16], "tint", segs=10))
        p.append(cyl(0.2, 0.14, (s * 0.84, -0.1, z + 1.08), "white", segs=10, bevel=0.03))   # cuffs
    p.append(torus(0.34, 0.07, (0, 0, z + 1.9), "white", segs=20, rsegs=6))                # collar
    return kit.join("Fig_ChibiOutfit", p, smooth_angle=50)


def hair():
    hx, hy, hz = HEAD
    p = [uvsphere(1.08, (hx, hy + 0.1, hz + 0.05), "tint", scale=(1.04, 1.0, 1.0), segs=24, rings=14, zmin=-0.15)]
    # back of the head down to the neck
    p.append(sphere(0.95, (hx, hy + 0.35, hz - 0.25), "tint", scale=(1.05, 0.8, 0.9), subdiv=2))
    # spikes radiating over top and back: (tilt from vertical, azimuth, length)
    # (tilt from vertical, azimuth: 0 = front, 180 = back, length): fat bases buried in the cap, swept up/back
    spikes = [(20, 180, 0.85), (40, 180, 0.95), (45, 140, 0.85), (45, 220, 0.85), (65, 160, 0.75),
              (65, 200, 0.75), (30, 100, 0.7), (30, 260, 0.7), (25, 30, 0.6), (25, 330, 0.6)]
    for tilt, az, length in spikes:
        t, a = math.radians(tilt), math.radians(az)
        d = (math.sin(t) * math.sin(a) * -1, math.sin(t) * math.cos(a) * -1, math.cos(t))
        r = 0.75 + length / 2
        p.append(cyl(0.55, length, (hx + d[0] * r, hy + 0.1 + d[1] * r, hz + d[2] * r), "tint", segs=12,
                     bevel=0.06, r2=0.04, rot=(tilt, 0, az)))
    # fringe: short wedges over the forehead, pointing down-forward
    for x, tilt, az in ((-0.45, 140, -12), (0, 148, 0), (0.45, 140, 12), (-0.8, 125, -35), (0.8, 125, 35)):
        p.append(cyl(0.34, 0.55, (hx + x, hy - 0.7, hz + 0.6), "tint", segs=10, bevel=0.05, r2=0.04,
                     rot=(tilt, 0, az)))
    return kit.join("Fig_ChibiHair", p, smooth_angle=30)


def build():
    kit.scene()
    kit.clear("Fig_")
    return [stand(), chibi(), outfit(), hair()]


if __name__ == "__main__":
    print({o.name: kit.tris(o) for o in build()})
