"""Claw head (Claw_Head, fixed colours, origin = hub centre; the cable attaches at z=+0.45) and the
prize capsule (Capsule_Top tinted per machine, Capsule_Bottom fixed white + ink band; both origin = capsule centre,
diameter 1.55 so it fits the gameplay grab volume)."""
import math
import kit
from kit import cyl, sphere, uvsphere, tube, torus


def build():
    kit.scene()
    kit.clear("Claw_")
    kit.clear("Capsule_")

    parts = [
        cyl(0.62, 0.5, (0, 0, 0.12), "gold", segs=20, bevel=0.1),
        uvsphere(0.62, (0, 0, 0.37), "gold", segs=20, rings=10, zmin=0.0, scale=(1, 1, 0.6)),
        cyl(0.18, 0.25, (0, 0, 0.62), "steel", segs=10, bevel=0.03),
        cyl(0.72, 0.16, (0, 0, -0.16), "ink", segs=20, bevel=0.04),
        sphere(0.3, (0, 0, -0.3), "golddark", subdiv=2),
    ]
    for k in range(3):
        a = math.radians(90 + k * 120)
        ca, sa = math.cos(a), math.sin(a)
        # Prong: out from the hub, down, then hooking back in under the prize
        prof = [(0.45, -0.1), (0.95, -0.45), (1.12, -0.9), (1.0, -1.3), (0.62, -1.55)]
        pts = [(ca * r, sa * r, z) for r, z in prof]
        parts.append(tube(pts, [0.17, 0.16, 0.15, 0.13, 0.11], "steel", segs=8))
        parts.append(sphere(0.2, (ca * 0.95, sa * 0.95, -0.45), "gold", subdiv=1))
        parts.append(sphere(0.16, (ca * 0.62, sa * 0.62, -1.55), "gold", subdiv=1))
    head = kit.join("Claw_Head", parts, smooth_angle=50)

    r = 0.775
    top = kit.join("Capsule_Top", [
        uvsphere(r, (0, 0, 0), "tint", segs=20, rings=12, zmin=0.0),
    ], smooth_angle=60)
    bottom = kit.join("Capsule_Bottom", [
        uvsphere(r * 0.995, (0, 0, 0), "white", segs=20, rings=12, zmax=0.0),
        torus(r * 0.99, 0.07, (0, 0, 0.0), "ink", segs=24, rsegs=6),
        # small highlight sticker so it reads as a toy capsule
        sphere(0.12, (0.0, -r * 0.93, -0.32), "gold", subdiv=1, scale=(1, 0.35, 1)),
    ], smooth_angle=60)
    return {o.name: kit.tris(o) for o in (head, top, bottom)}


if __name__ == "__main__":
    print(build())
