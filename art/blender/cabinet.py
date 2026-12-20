"""Claw machine cabinet. Origin = bottom centre of the cabinet (ClawService baseCF). Front = -Y.
Matches the gameplay volume: base top z=4.2 (prize bed), glass 4.2..11.8 inside +-5.4 x +-3.9, marquee 11.8..14.2.
Modules: Cab_Body (tint: pool colour), Cab_Frame (tint: tier primary), Cab_Marquee (tint: tier accent),
Cab_Details (fixed colours)."""
import math
import kit
from kit import box, rbox, cyl, sphere, prism


def star_pts(r_out, r_in, n=5):
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + i * math.pi / n
        r = r_out if i % 2 == 0 else r_in
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def build():
    kit.scene()
    kit.clear("Cab_")

    body = kit.join("Cab_Body", [
        rbox((12, 9, 3.7), 1.0, (0, 0, 2.35), "tint", bevel=0.18),
        # raised side panels give the flank some form
        rbox((0.3, 6.8, 2.4), 0.4, (6.05, 0, 2.3), "tint", bevel=0.1),
        rbox((0.3, 6.8, 2.4), 0.4, (-6.05, 0, 2.3), "tint", bevel=0.1),
    ])

    frame = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            frame.append(rbox((0.9, 0.9, 7.6), 0.32, (sx * 5.6, sy * 4.1, 8.0), "tint", bevel=0.08))
    for z in (4.3, 11.8):
        h = 0.6 if z < 5 else 0.5
        for sy in (-1, 1):
            frame.append(box((12.0, 0.7, h), (0, sy * 4.15, z), "tint", bevel=0.1))
        for sx in (-1, 1):
            frame.append(box((0.7, 8.9, h), (sx * 5.65, 0, z), "tint", bevel=0.1))
    frame = kit.join("Cab_Frame", frame)

    marquee = kit.join("Cab_Marquee", [
        rbox((12.8, 9.6, 2.4), 1.2, (0, 0, 13.0), "tint", bevel=0.2),
        rbox((11.2, 8.0, 0.9), 1.0, (0, 0, 14.6), "tint", bevel=0.25),
    ])

    d = []
    # Kick plate and ink band around the base
    d.append(rbox((11.4, 8.4, 0.5), 0.8, (0, 0, 0.25), "ink", bevel=0.08))
    d.append(rbox((12.12, 9.12, 0.32), 1.05, (0, 0, 3.55), "ink", bevel=0.06))
    # Prize bed (dusk) inside the glass, flush with the base top
    d.append(box((10.6, 7.6, 0.08), (0, 0, 4.21), "dusk", bevel=0))
    # Control deck: dusk ledge with a gold lip, joystick and buttons
    d.append(rbox((12.0, 2.6, 1.2), 0.5, (0, -5.25, 3.6), "dusk", bevel=0.14))
    d.append(box((12.1, 0.3, 0.3), (0, -6.45, 3.15), "gold", bevel=0.08))
    d.append(cyl(0.55, 0.15, (-3.2, -5.35, 4.27), "gold", segs=16, bevel=0.04))
    d.append(cyl(0.13, 0.95, (-3.2, -5.35, 4.75), "steel", segs=8, bevel=0.02))
    d.append(sphere(0.42, (-3.2, -5.35, 5.3), "red", subdiv=2))
    d.append(cyl(0.68, 0.2, (2.8, -5.35, 4.28), "gold", segs=20, bevel=0.05))
    d.append(cyl(0.52, 0.32, (2.8, -5.35, 4.44), "red", segs=20, bevel=0.08))
    for i, x in enumerate((0.6, 4.8)):
        d.append(cyl(0.28, 0.24, (x, -5.6, 4.3), "#5DEBDB" if i == 0 else "#CF9BFF", segs=12, bevel=0.05))
    # Coin door and prize chute on the front face
    d.append(rbox((2.4, 0.24, 1.9), 0.3, (3.0, -4.56, 1.6), "dusk", bevel=0.06))
    d.append(box((0.9, 0.1, 0.22), (3.0, -4.7, 2.0), "gold", bevel=0.03))
    d.append(box((0.9, 0.1, 0.22), (3.0, -4.7, 1.3), "gold", bevel=0.03))
    d.append(rbox((3.2, 0.5, 2.2), 0.4, (-2.6, -4.7, 1.55), "chrome", bevel=0.08))
    d.append(rbox((2.4, 0.3, 1.3), 0.3, (-2.6, -4.88, 1.45), "ink", bevel=0.05))
    # Feet
    for sx in (-1, 1):
        for sy in (-1, 1):
            d.append(cyl(0.5, 0.3, (sx * 5.2, sy * 3.7, 0.15), "ink", segs=12, bevel=0.05))
    # Marquee sign recess (the game puts the machine name on a part here) and bulbs
    d.append(rbox((10.6, 0.25, 1.7), 0.4, (0, -4.78, 13.0), "dusk", bevel=0.06))
    for i in range(13):
        x = -5.7 + i * 0.95
        c = "gold" if i % 2 == 0 else "white"
        d.append(sphere(0.17, (x, -4.86, 14.02), c, subdiv=1))
        d.append(sphere(0.17, (x, -4.86, 11.98), "white" if i % 2 == 0 else "gold", subdiv=1))
    # Star topper
    d.append(prism(star_pts(1.3, 0.6), 0.5, (0, 0, 16.3), "gold", bevel=0.1, rot=(90, 0, 0)))
    d.append(cyl(0.18, 0.9, (0, 0, 15.3), "gold", segs=8, bevel=0.03))
    details = kit.join("Cab_Details", d)

    mods = [body, frame, marquee, details]
    return {m.name: kit.tris(m) for m in mods}


if __name__ == "__main__":
    print(build())
