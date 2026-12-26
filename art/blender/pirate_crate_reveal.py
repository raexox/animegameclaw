"""Build an articulated copy of the pirate chest for the short opening effect."""
from pathlib import Path
import sys

import bpy
import bmesh

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/blender"))
import kit

OUT = ROOT / "art/export"
SEAM = (4.38 - 3.5) * .2


def on_lid(face):
    # Keep the hanging brass anchor with its ring above the catch.
    p = face.calc_center_median()
    return p.z > SEAM or (abs(p.x) < .18 and p.y < -.652 and p.z > -.02)


def split(source, suffix):
    result = []
    for lid, name in ((False, "PirateChestBase"), (True, "PirateChestLid")):
        part = source.copy()
        part.data = source.data.copy()
        bpy.context.collection.objects.link(part)
        part.name = part.data.name = name + suffix
        mesh = bmesh.new()
        mesh.from_mesh(part.data)
        # Shorten the dark backing inside the planks so it stops below the opening.
        for v in mesh.verts:
            if (abs(abs(v.co.x) - .55) < .0001 and abs(abs(v.co.y) - .53) < .0001
                    and abs(v.co.z - .47) < .0001):
                v.co.z = .14
        discard = [face for face in mesh.faces if on_lid(face) != lid]
        bmesh.ops.delete(mesh, geom=discard, context="FACES")
        bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
        mesh.to_mesh(part.data)
        mesh.free()
        part.data.update()
        bpy.context.view_layer.update()
        print(part.name, kit.tris(part), kit.bounds(part))
        assert 0 < kit.tris(part) <= 20000
        result.append(part)
    return result


bpy.ops.wm.read_factory_settings(use_empty=True)
pieces = []
for suffix in ("Body", "Trim"):
    bpy.ops.import_scene.gltf(filepath=str(OUT / f"CA_PirateCrate{suffix}.glb"))
    source = next(o for o in bpy.context.selected_objects if o.type == "MESH")
    pieces.extend(split(source, suffix))
kit.export_glb(pieces, str(OUT / "CA_PirateChestReveal.glb"))
