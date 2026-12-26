"""Export the pirate crate's reusable tintable corner plates."""
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit
import onepiece as pirate


def build_plates():
    parts = []
    metal = pirate.iron("tier_metal", "#FFFFFF", "#FFFFFF", "#FFFFFF")
    studs = pirate.iron("tier_studs", "#FFFFFF", "#FFFFFF", "#FFFFFF")
    hx, hy = 3.2, 3.1
    opts = dict(mat=metal, th=0.18, bevel=0.04, rv=0.13, rsegs=5,
                corners=pirate.ALL4, steps=3, back_rivets=False, stud=studs)
    for z, direction, wide, tall, arm, w in (
        (0.0, 1, 1.35, 1.25, .6, .68),
        (4.34, -1, 1.3, 1.1, .55, .68),
        (6.2, -1, 1.4, 1.45, .65, .72),
    ):
        pirate.corner_plates(parts, hx+.03, hy+.03, z, direction, w=w,
                             wide=wide, tall=tall, arm=arm, **opts)
    for sx, sy in pirate.ALL4:
        points = [(sx*(hx+.1-u), sy*(hy+.1-v)) for u, v in pirate.gusset(.72, 1.45, 1.45, .72, 3)]
        if sx*sy < 0:
            points.reverse()
        parts.append(pirate.M(kit.prism(points, .18, (0, 0, 6.14), "white", .04), metal))
    # The original textured studs stay on the body, including the lid studs.
    plates = [part for part in parts if part.data.materials[0] == metal]
    for part in parts:
        if part not in plates:
            bpy.data.objects.remove(part, do_unlink=True)
    assert len(plates) == 28
    obj = kit.join("PirateCrateTrim", plates)
    obj.data.transform(Matrix.Scale(pirate.CRATE_SCALE, 4)
                       @ Matrix.Translation((0, 0, -pirate.CRATE_PIVOT)))
    obj.data.update()
    kit._paint(obj, "white")
    return obj


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    obj = build_plates()
    assert kit.tris(obj) <= 20000
    print("TRIANGLES", kit.tris(obj))
    kit.export_glb([obj], os.path.join(pirate.ROOT, "art", "export", "CA_PirateCrateTrim.glb"))


if __name__ == "__main__":
    main()
