"""Claw head (Claw_Head, fixed colours, origin = hub centre; the cable attaches at z=+0.45), the animated claw rig
(Claw_Hub + one Claw_Prong cloned 3x and hinged by the client, Claw_Carriage, Claw_Bridge) and the
prize capsule (Capsule_Top tinted per machine, Capsule_Bottom fixed white + ink band; both origin = capsule centre,
diameter 1.55 so it fits the gameplay grab volume)."""
import math
import kit
from kit import box, rbox, cyl, sphere, uvsphere, tube, torus

# Prong hinge on the hub: radius from the hub axis and height (Blender z). The client mirrors these numbers.
HINGE_R, HINGE_Z = 0.45, -0.1
# Prong centreline as (outward, z) offsets from its hinge; closed pose cups a 1.55 capsule hung 1.25 below.
PRONG = [(0.0, 0.0), (0.3, -0.16), (0.5, -0.35), (0.63, -0.58), (0.67, -0.8), (0.63, -1.02), (0.55, -1.2),
         (0.38, -1.36), (0.17, -1.45)]


def smooth_radii(n, r0, r1):
    return [r0 + (r1 - r0) * i / (n - 1) for i in range(n)]


def build_rig():
    """Animated claw: hub, one prong (origin = hinge, reaching out along -Y), carriage and bridge."""
    hub = kit.join("Claw_Hub", [
        cyl(0.56, 0.42, (0, 0, 0.14), "gold", segs=24, bevel=0.1),
        uvsphere(0.56, (0, 0, 0.35), "gold", segs=24, rings=12, zmin=0.0, scale=(1, 1, 0.55)),
        cyl(0.6, 0.08, (0, 0, 0.36), "golddark", segs=24, bevel=0.02),
        cyl(0.19, 0.22, (0, 0, 0.64), "steel", segs=12, bevel=0.04),
        torus(0.13, 0.05, (0, 0, 0.8), "steel", segs=16, rsegs=6, rot=(90, 0, 0)),
        cyl(0.68, 0.16, (0, 0, -0.1), "ink", segs=24, bevel=0.05),
        uvsphere(0.34, (0, 0, -0.18), "golddark", segs=16, rings=8, zmax=0.0, scale=(1, 1, 0.7)),
        # cute status "eye" on the front
        sphere(0.1, (0, -0.55, 0.16), "red", subdiv=2, scale=(1, 0.5, 1)),
        sphere(0.06, (0.28, -0.48, 0.16), "white", subdiv=1, scale=(1, 0.5, 1)),
        sphere(0.06, (-0.28, -0.48, 0.16), "white", subdiv=1, scale=(1, 0.5, 1)),
    ] + [
        box((0.36, 0.22, 0.2), (math.cos(a) * 0.5, math.sin(a) * 0.5, HINGE_Z + 0.02), "dusk", bevel=0.05,
            rot=(0, 0, math.degrees(a) + 90))
        for a in (math.radians(-90 + k * 120) for k in range(3))
    ], smooth_angle=50)

    pts = [(0, -o, z) for o, z in PRONG]
    prong = kit.join("Claw_Prong", [
        cyl(0.15, 0.3, (0, 0, 0), "gold", segs=14, bevel=0.04, rot=(0, 90, 0)),
        tube(pts, smooth_radii(len(pts), 0.15, 0.1), "steel", segs=10),
        sphere(0.17, (0, -0.5, -0.35), "gold", subdiv=2),
        # rubber grip on the hooked tip
        sphere(0.14, (0, -0.2, -1.43), "red", subdiv=2, scale=(1.1, 1.3, 0.9)),
    ], smooth_angle=60)

    carriage = kit.join("Claw_Carriage", [
        rbox((1.5, 1.3, 0.5), 0.32, (0, 0, -0.02), "gold", bevel=0.1),
        rbox((1.56, 1.36, 0.12), 0.34, (0, 0, -0.24), "ink", bevel=0.03),
        box((1.4, 0.12, 0.55), (0, 0.36, 0.42), "dusk", bevel=0.04),
        box((1.4, 0.12, 0.55), (0, -0.36, 0.42), "dusk", bevel=0.04),
        cyl(0.22, 1.0, (0, 0, -0.42), "steel", segs=14, bevel=0.05, rot=(0, 90, 0)),
        cyl(0.12, 0.2, (0, 0, -0.58), "ink", segs=10, bevel=0.03, r2=0.07),
        box((0.9, 0.05, 0.1), (0, -0.66, 0.0), "white", bevel=0.02),
    ] + [
        cyl(0.12, 0.08, (sx * 0.45, sy * 0.27, 0.66), "steel", segs=12, bevel=0.02, rot=(90, 0, 0))
        for sx in (-1, 1) for sy in (-1, 1)
    ], smooth_angle=40)

    bridge = kit.join("Claw_Bridge", [
        box((10.3, 0.42, 0.32), (0, 0, 0), "dusk", bevel=0.06),
        box((10.3, 0.2, 0.05), (0, 0, 0.17), "gold", bevel=0.02),
        box((10.3, 0.05, 0.08), (0, -0.22, -0.05), "golddark", bevel=0.01),
        box((10.3, 0.05, 0.08), (0, 0.22, -0.05), "golddark", bevel=0.01),
    ] + [
        rbox((0.5, 1.1, 0.55), 0.18, (sx * 5.15, 0, 0.12), "gold", bevel=0.06) for sx in (-1, 1)
    ] + [
        cyl(0.14, 0.1, (sx * 5.15, sy * 0.36, 0.42), "steel", segs=12, bevel=0.02, rot=(0, 90, 0))
        for sx in (-1, 1) for sy in (-1, 1)
    ], smooth_angle=40)
    return [hub, prong, carriage, bridge]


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
    rig = build_rig()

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
    return {o.name: kit.tris(o) for o in [head, top, bottom] + rig}


if __name__ == "__main__":
    print(build())
