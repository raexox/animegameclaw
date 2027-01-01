"""Blender -b --factory-startup -P art/blender/pirate_crate_hd.py -- <original two-panel PNG>

Re-export the three textured meshes only. The existing tintable metal meshes, local
origins and lid hinge are unchanged. Run in a separate background Blender session.
"""
import sys
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art/export"
sys.path.insert(0, str(ROOT / "art/blender"))
import kit


def bake_sheet(source):
    # Pack the two existing materials at native texel density. Only unused
    # transparent margins of the supplied illustration fall outside the sheet.
    original = bpy.data.images.load(str(ROOT / "art/textures/onepiece/PirateCrate_Final_Normal.png"))
    panels = bpy.data.images.load(str(source))
    assert tuple(original.size) == (1024, 1024) and tuple(panels.size) == (1152, 864)
    atlas = bpy.data.images.new("PirateCrateHD", 2048, 1024, alpha=False)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.render.bake.margin = 0
    scene.render.bake.use_clear = True
    bpy.ops.mesh.primitive_plane_add()
    plane = bpy.context.object
    material = bpy.data.materials.new("SheetLayout")
    material.use_nodes = True
    plane.data.materials.append(material)
    tree = material.node_tree
    nodes = tree.nodes
    link = tree.links.new
    uv = nodes.new("ShaderNodeTexCoord").outputs["UV"]
    mix = nodes.new("ShaderNodeMixRGB")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    link(uv, separate.inputs[0])
    right = nodes.new("ShaderNodeMath")
    right.operation = "GREATER_THAN"
    link(separate.outputs["X"], right.inputs[0])
    right.inputs[1].default_value = 0.5
    link(right.outputs[0], mix.inputs[0])
    for i, image in enumerate((original, panels)):
        mapping = nodes.new("ShaderNodeMapping")
        link(uv, mapping.inputs["Vector"])
        mapping.inputs["Scale"].default_value = (2048 / image.size[0], 1024 / image.size[1], 1)
        if i:
            mapping.inputs["Location"].default_value = (-960 / 1152, -80 / 864, 0)
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.interpolation = "Closest"
        tex.extension = "CLIP"
        link(mapping.outputs[0], tex.inputs["Vector"])
        link(tex.outputs["Color"], mix.inputs[i+1])
    emission = nodes.new("ShaderNodeEmission")
    link(mix.outputs[0], emission.inputs["Color"])
    link(emission.outputs[0], nodes.get("Material Output").inputs["Surface"])
    target = nodes.new("ShaderNodeTexImage")
    target.image = atlas
    nodes.active = target
    bpy.ops.object.bake(type="EMIT")
    atlas.filepath_raw = str(OUT / "PirateCrateHD.png")
    atlas.file_format = "PNG"
    atlas.save()
    atlas.pack()
    bpy.data.objects.remove(plane, do_unlink=True)
    return atlas


def remap(obj):
    mesh = obj.data
    uv = mesh.uv_layers.active.data
    counts = [0, 0, 0]
    for face in mesh.polygons:
        verts = [mesh.vertices[k].co for k in face.vertices]
        # Only outward board faces. Map by physical position so the seams
        # remove the correct slice of artwork, even on the hinged base.
        front = all(abs(p.y + .58) < .0001 for p in verts)
        side = next((s for s in (-1, 1) if all(abs(p.x - s*.60) < .0001 for p in verts)), 0)
        if front or side:
            counts[0 if front else (1 if side < 0 else 2)] += 1
        for j, p in zip(face.loop_indices, verts):
            if not front and not side:
                uv[j].uv.x *= .5
                continue
            u = .5 + (p.x / 1.04 if front else side * p.y / .992)
            v = (.05 - p.z) / .61
            x = 211 + u * 730
            y = 85 + v * 325 if front else 490 + v * 318
            uv[j].uv = ((960 + x) / 2048, 1 - (80 + y) / 1024)
    assert counts == ([0, 0, 0] if "Lid" in obj.name else [8, 10, 10]), counts
    mesh.update()


def main():
    assert bpy.app.background, "Run in background mode"
    source = Path(sys.argv[sys.argv.index("--") + 1]).resolve(strict=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    atlas = bake_sheet(source)
    material = bpy.data.materials.new("PirateCrateHD")
    material.use_nodes = True
    tree = material.node_tree
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = atlas
    tree.links.new(tex.outputs["Color"], tree.nodes.get("Principled BSDF").inputs["Base Color"])
    bodies = []
    for stem in ("CA_PirateCrateBody", "CA_PirateChestReveal"):
        bpy.ops.import_scene.gltf(filepath=str(OUT / (stem + ".glb")))
        for obj in list(bpy.context.selected_objects):
            if obj.type != "MESH" or not obj.name.endswith("Body"):
                continue
            remap(obj)
            obj.data.materials.clear()
            obj.data.materials.append(material)
            print(obj.name, kit.tris(obj), obj.dimensions)
            bodies.append(obj)
    assert len(bodies) == 3
    kit.export_glb(bodies, str(OUT / "CA_PirateCrateHD.glb"))


if __name__ == "__main__":
    main()
