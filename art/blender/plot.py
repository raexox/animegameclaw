"""Plot kit. Roblox plot-local (X, Y, Z) = Blender (-x, z, y); the street is at -Y (Roblox -Z).
Lot origin = plot origin. Showroom modules: origin = floor origin (plot origin + (0, 0.5, 9) + floor height);
floor level z=0, walls to 15.2, next slab 15.2..16. Mirror note: Roblox +X = Blender -x."""
import math
import kit
from kit import box, rbox, cyl, sphere, uvsphere, torus, prism

W, D = 44, 48


def lot():
    p = [rbox((W, D, 0.5), 1.2, (0, 0, 0.25), "paver", bevel=0.12)]
    # tile grid on the walkable lot
    for i in range(1, 11):
        x = -W / 2 + i * 4
        p.append(box((0.18, D - 2, 0.04), (x, 0, 0.51), "paveralt", bevel=0))
    for j in range(1, 12):
        y = -D / 2 + j * 4
        p.append(box((W - 2, 0.18, 0.04), (0, y, 0.51), "paveralt", bevel=0))
    # machine pad (Roblox local z = -13)
    p.append(rbox((14, 11, 0.3), 1.6, (0, -13, 0.65), "lilac", bevel=0.1))
    p.append(rbox((12.6, 9.6, 0.32), 1.2, (0, -13, 0.66), "#D8CCFF", bevel=0.08))
    return kit.join("Plot_Lot", p)


def lot_trim():
    """Tinted curb on sides and back, front lip with a 16-stud entry gap."""
    p = []
    for s in (-1, 1):
        p.append(box((1.2, D + 1.2, 0.9), (s * (W / 2 + 0.0), 0, 0.45), "tint", bevel=0.25))
    p.append(box((W + 1.2, 1.2, 0.9), (0, D / 2, 0.45), "tint", bevel=0.25))
    seg = (W - 16) / 2
    for s in (-1, 1):
        p.append(box((seg, 1.2, 0.9), (s * (8 + seg / 2), -D / 2, 0.45), "tint", bevel=0.25))
        p.append(cyl(0.9, 1.6, (s * 8.6, -D / 2, 0.8), "tint", segs=12, bevel=0.2))
        p.append(sphere(0.7, (s * 8.6, -D / 2, 1.8), "tint", subdiv=1))
    return kit.join("Plot_LotTrim", p)


SX = 17.0      # half width of the showroom slab
Y0, Y1 = -10.5, 15.5   # slab front/back (floor-local)
H = 15.2


def show_floor():
    p = [box((SX * 2, Y1 - Y0, 0.8), (0, (Y0 + Y1) / 2, -0.4), "paver", bevel=0.1)]
    # checker inlay floor
    for i in range(-3, 4):
        for j in range(0, 5):
            if (i + j) % 2 == 0:
                p.append(box((3.6, 3.6, 0.04), (i * 4, -6 + j * 4.6, 0.02), "paveralt", bevel=0))
    # back wall with lilac panelling
    p.append(box((SX * 2, 1, H), (0, 15, H / 2), "cream", bevel=0.1))
    for k in range(-3, 4):
        p.append(rbox((3.6, 0.2, 9), 0.6, (k * 4.6, 14.45, 6.2), "#EFE6FF", bevel=0.05))
    p.append(box((SX * 2, 0.3, 0.6), (0, 14.4, 1.0), "dusk", bevel=0.08))   # skirting
    # side walls with two big windows each
    for s in (-1, 1):
        x = s * 16.5
        p.append(box((1, Y1 - Y0, 2.4), (x, (Y0 + Y1) / 2, 1.2), "cream", bevel=0.1))       # sill wall
        p.append(box((1, Y1 - Y0, 3.0), (x, (Y0 + Y1) / 2, H - 1.5), "cream", bevel=0.1))   # lintel wall
        for yy in (Y0 + 1.5, 2.5, Y1 - 1.5):
            p.append(box((1, 3, H - 5.4), (x, yy, 2.4 + (H - 5.4) / 2), "cream", bevel=0.1))  # piers
        for yy in (Y0 + 1.5 + 7.25, Y1 - 1.5 - 7.25 + 0.5):
            p.append(box((0.3, 9.5, 0.4), (x, yy, 2.4), "dusk", bevel=0.05))
        # window glass panes (pale blue, opaque-ish tint reads as glass in toon style)
        for yy in ((Y0 + 1.5 + 2.5) / 2 + 0.0, (2.5 + Y1 - 1.5) / 2):
            p.append(box((0.2, 9.4, H - 5.6), (x, yy, 2.4 + (H - 5.4) / 2), "#BFE6FF", bevel=0.02))
    # front corner pillars (inside the tint fascia)
    for s in (-1, 1):
        p.append(rbox((1.6, 1.6, H), 0.5, (s * 16.4, Y0 + 0.8, H / 2), "cream", bevel=0.1))
    # wall lamps on the back wall
    for k in (-10, 0, 10):
        p.append(cyl(0.5, 0.8, (k, 14.2, 12), "gold", segs=10, bevel=0.1, rot=(90, 0, 0)))
    # potted plants in the back corners
    for s in (-1, 1):
        p.append(cyl(1.1, 1.6, (s * 14.3, 12.8, 0.8), "dusk", segs=12, bevel=0.15, r2=1.3))
        p.append(sphere(1.6, (s * 14.3, 12.8, 2.6), "leaf", subdiv=2, scale=(1, 1, 1.2)))
    return kit.join("Show_Floor", p)


def show_accent():
    """Tinted: front fascia band with scalloped awning, pillar caps, wall stripe."""
    p = [box((SX * 2 + 0.6, 1.4, 2.0), (0, Y0 + 0.7, H - 1.0), "tint", bevel=0.2)]
    # scalloped awning: alternating tint/white is done with two meshes; here the tint scallops
    n = 9
    for i in range(n):
        x = -SX + (i + 0.5) * (SX * 2 / n)
        p.append(cyl(SX * 2 / n / 2 - 0.05, 0.5, (x, Y0 - 1.2, H - 2.6), "tint", segs=12, bevel=0.05,
                     rot=(90, 0, 0)))
    p.append(box((SX * 2, 2.6, 0.4), (0, Y0 - 0.6, H - 2.0), "tint", bevel=0.1, rot=(-18, 0, 0)))
    for s in (-1, 1):
        p.append(rbox((2, 2, 0.6), 0.6, (s * 16.4, Y0 + 0.8, 0.3), "tint", bevel=0.1))
    p.append(box((SX * 2 - 1.6, 0.2, 0.5), (0, 14.4, 11.2), "tint", bevel=0.05))
    return kit.join("Show_Accent", p)


def show_roof():
    """Roof on top of the top floor (origin = that floor's origin). Billboard frame faces the street."""
    p = [rbox((SX * 2 + 1.4, Y1 - Y0 + 1.4, 1.2), 0.8, (0, (Y0 + Y1) / 2, H + 0.6), "dusk", bevel=0.2)]
    for s in (-1, 1):
        p.append(box((0.8, Y1 - Y0 + 1.4, 1.2), (s * (SX + 0.3), (Y0 + Y1) / 2, H + 1.8), "white", bevel=0.2))
    p.append(box((SX * 2 + 1.4, 0.8, 1.2), (0, Y1 + 0.3, H + 1.8), "white", bevel=0.2))
    # billboard posts and frame (the name panel is a Part added in code at local z=-? see PlotService)
    for s in (-1, 1):
        p.append(cyl(0.4, 6, (s * 9, Y0 + 4, H + 4.2), "dusk", segs=8, bevel=0.05))
    p.append(rbox((22.4, 1.0, 5.6), 0.8, (0, Y0 + 3.6, H + 7.0), "ink", bevel=0.15))
    # AC units / roof clutter
    p.append(rbox((4, 3, 2), 0.4, (10, 10, H + 2.2), "steel", bevel=0.15))
    p.append(cyl(1.0, 0.3, (10, 8.45, H + 2.2), "chrome", segs=14, bevel=0.05, rot=(90, 0, 0)))
    p.append(rbox((3, 3, 1.6), 0.4, (-11, 9, H + 2.0), "steel", bevel=0.15))
    return kit.join("Show_Roof", p)


def show_roof_tint():
    p = [rbox((23.4, 1.2, 6.6), 1.0, (0, Y0 + 3.75, H + 7.0), "tint", bevel=0.2)]
    for x in range(-10, 11, 2):
        p.append(sphere(0.25, (x, Y0 + 3.05, H + 10.05), "tint", subdiv=1))
    return kit.join("Show_RoofTint", p)


def atm():
    p = [rbox((4.2, 3, 7.2), 0.6, (0, 0, 3.6), "#3AC670", bevel=0.2),
         rbox((4.6, 3.4, 1.0), 0.7, (0, 0, 7.7), "dusk", bevel=0.2),
         rbox((3.6, 0.3, 2.9), 0.4, (0, -1.5, 5.1), "ink", bevel=0.08),
         box((3.0, 0.5, 0.8), (0, -1.6, 3.1), "dusk", bevel=0.1, rot=(-25, 0, 0)),
         box((1.6, 0.2, 0.25), (0, -1.55, 2.1), "gold", bevel=0.05),
         rbox((4.4, 3.2, 0.5), 0.6, (0, 0, 0.25), "dusk", bevel=0.1)]
    for i in range(3):
        for j in range(3):
            p.append(box((0.32, 0.12, 0.22), (-0.45 + i * 0.45, -1.92 + j * 0.12, 3.05 + j * 0.25), "white",
                         bevel=0.03, rot=(-25, 0, 0)))
    # big coin emblem on top
    p.append(cyl(1.2, 0.35, (0, 0, 9.2), "gold", segs=20, bevel=0.1, rot=(90, 0, 0)))
    p.append(cyl(0.8, 0.4, (0, 0, 9.2), "golddark", segs=20, bevel=0.08, rot=(90, 0, 0)))
    return kit.join("Atm_Body", p)


def case_parts():
    base = [cyl(2.6, 3.0, (0, 0, 1.5), "white", segs=28, bevel=0.2, r2=2.4),
            cyl(2.75, 0.4, (0, 0, 0.2), "dusk", segs=28, bevel=0.1),
            cyl(2.5, 0.25, (0, 0, 2.2), "ink", segs=28, bevel=0.05),
            box((1.6, 0.2, 0.6), (0, -2.45, 1.3), "gold", bevel=0.06, rot=(0, 0, 0))]
    trim = [cyl(2.85, 0.5, (0, 0, 3.15), "tint", segs=28, bevel=0.15),
            cyl(2.6, 0.45, (0, 0, 9.05), "tint", segs=28, bevel=0.15),
            sphere(0.45, (0, 0, 9.6), "tint", subdiv=2)]
    glass = [cyl(2.35, 5.6, (0, 0, 6.1), "#D6F4FF", segs=28, bevel=0.05)]
    pad = [cyl(2.7, 0.6, (0, 0, 0.3), "#CDD6E6", segs=28, bevel=0.12)]
    for k in range(12):
        a = 2 * math.pi * k / 12
        pad.append(box((1.0, 0.35, 0.12), (math.cos(a) * 2.15, math.sin(a) * 2.15, 0.62), "gold", bevel=0.03,
                       rot=(0, 0, math.degrees(a) + 90)))
    pad.append(box((1.4, 0.4, 0.15), (0, 0, 0.66), "white", bevel=0.05))
    pad.append(box((0.4, 1.4, 0.15), (0, 0, 0.66), "white", bevel=0.05))
    return [kit.join("Case_Base", base), kit.join("Case_Trim", trim), kit.join("Case_Glass", glass, smooth_angle=60),
            kit.join("Case_Pad", pad)]


def elevator():
    p = [rbox((5.6, 1.2, 9.0), 0.4, (0, 0, 4.5), "dusk", bevel=0.15),
         box((2.1, 0.3, 7.6), (-1.1, -0.55, 3.9), "steel", bevel=0.05),
         box((2.1, 0.3, 7.6), (1.1, -0.55, 3.9), "steel", bevel=0.05),
         box((0.1, 0.35, 7.6), (0, -0.6, 3.9), "ink", bevel=0),
         rbox((2.4, 0.3, 0.8), 0.3, (0, -0.6, 8.3), "ink", bevel=0.05),
         sphere(0.25, (0, -0.75, 8.3), "gold", subdiv=1),
         cyl(0.25, 0.2, (2.3, -0.7, 4.2), "gold", segs=10, bevel=0.04, rot=(90, 0, 0))]
    return kit.join("Elev_Door", p)


def ladder():
    p = []
    for s in (-1, 1):
        p.append(box((0.3, 0.3, 16), (s * 0.85, 0, 8), "gold", bevel=0.08))
    for k in range(16):
        p.append(cyl(0.12, 1.7, (0, 0, 0.6 + k), "dusk", segs=6, bevel=0, rot=(0, 90, 0)))
    return kit.join("Ladder", p)


def build():
    kit.scene()
    for pre in ("Plot_", "Show_", "Atm_", "Case_", "Elev_", "Ladder"):
        kit.clear(pre)
    return [lot(), lot_trim(), show_floor(), show_accent(), show_roof(), show_roof_tint(), atm()] + case_parts() + \
        [elevator(), ladder()]


if __name__ == "__main__":
    print({o.name: kit.tris(o) for o in build()})
