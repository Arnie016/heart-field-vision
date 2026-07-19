"""Build the optimized Heart Field anatomical shell and a provenance render.

Run from Blender in background mode. This script intentionally keeps the NIH
mesh as one visual shell; interactive chambers, vessels, blood and conduction
are separate RealityKit entities so the app never pretends a monolithic mesh is
independently editable anatomy.
"""

from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "Assets" / "Source" / "VH_M_Heart.stl"
BLEND_OUT = ROOT / "Assets" / "HeartField_Master.blend"
USD_OUT = ROOT / "Resources" / "Models" / "Heart.usdc"
PREVIEW_OUT = ROOT / "Proof" / "heart_asset.png"


def reset_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)


def import_and_optimize() -> bpy.types.Object:
    if not SOURCE.exists():
        raise FileNotFoundError(SOURCE)

    bpy.ops.wm.stl_import(filepath=str(SOURCE))
    imported = [obj for obj in bpy.context.selected_objects if obj.type == "MESH"]
    if not imported:
        raise RuntimeError("NIH STL import produced no mesh")

    bpy.context.view_layer.objects.active = imported[0]
    for obj in imported:
        obj.select_set(True)
    if len(imported) > 1:
        bpy.ops.object.join()

    heart = bpy.context.view_layer.objects.active
    heart.name = "Heart_Anatomical_Shell"

    # Normalize the source to a 42 cm tall teaching model centered at origin.
    corners = [heart.matrix_world @ Vector(corner) for corner in heart.bound_box]
    minimum = Vector((min(v.x for v in corners), min(v.y for v in corners), min(v.z for v in corners)))
    maximum = Vector((max(v.x for v in corners), max(v.y for v in corners), max(v.z for v in corners)))
    center = (minimum + maximum) * 0.5
    height = max(maximum.z - minimum.z, 1e-6)
    uniform = 0.42 / height
    heart.scale = (uniform, uniform, uniform)
    # Location is expressed in parent/world units, so the source-space center
    # must be scaled as well. Subtracting the unscaled center pushes the mesh
    # far outside the proof camera for millimetre-authored STL files.
    heart.location = -center * uniform
    bpy.context.view_layer.objects.active = heart
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # A moderate real-time reduction preserves silhouette while keeping the
    # original source alongside the generated asset for reproducibility.
    decimate = heart.modifiers.new(name="Realtime_Decimate", type="DECIMATE")
    decimate.ratio = 0.42
    decimate.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = heart
    bpy.ops.object.modifier_apply(modifier=decimate.name)

    for polygon in heart.data.polygons:
        polygon.use_smooth = True

    material = bpy.data.materials.new("Myocardium_PBR")
    material.diffuse_color = (0.24, 0.008, 0.018, 1.0)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.18, 0.006, 0.014, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.38
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["Coat Weight"].default_value = 0.12
    bsdf.inputs["Coat Roughness"].default_value = 0.22
    heart.data.materials.clear()
    heart.data.materials.append(material)

    root = bpy.data.objects.new("Heart_Field_Root", None)
    bpy.context.collection.objects.link(root)
    heart.parent = root

    # A restrained asymmetric beat is exported as an optional animation. The
    # visionOS app also supplies a deterministic runtime pulse.
    root.scale = (1.0, 1.0, 1.0)
    root.keyframe_insert(data_path="scale", frame=1)
    root.scale = (1.035, 0.985, 1.045)
    root.keyframe_insert(data_path="scale", frame=8)
    root.scale = (0.992, 1.018, 0.985)
    root.keyframe_insert(data_path="scale", frame=14)
    root.scale = (1.0, 1.0, 1.0)
    root.keyframe_insert(data_path="scale", frame=24)
    # Blender 5 stores new actions in layered slots; inserted keyframes already
    # use Bezier interpolation, so no legacy Action.fcurves mutation is needed.
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 24
    bpy.context.scene.render.fps = 24
    return heart


def add_proof_stage(heart: bpy.types.Object) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    bpy.ops.mesh.primitive_plane_add(size=4, location=(0, 0, -0.23))
    floor = bpy.context.object
    floor.name = "Proof_Floor"
    floor_material = bpy.data.materials.new("Proof_Floor_Material")
    floor_material.diffuse_color = (0.008, 0.012, 0.024, 1)
    floor.data.materials.append(floor_material)

    bpy.ops.object.camera_add(location=(0.68, -0.72, 0.32))
    camera = bpy.context.object
    camera.name = "Proof_Camera"
    target = Vector((0, 0, 0.01))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 56
    bpy.context.scene.camera = camera

    lights: list[bpy.types.Object] = []
    for name, location, energy, color, size in (
        ("Key_Red", (0.5, -0.4, 0.65), 310, (1.0, 0.12, 0.09), 0.55),
        ("Fill_Blue", (-0.55, -0.25, 0.25), 220, (0.08, 0.28, 1.0), 0.45),
        ("Rim", (0.0, 0.45, 0.5), 380, (0.48, 0.72, 1.0), 0.35),
    ):
        data = bpy.data.lights.new(name, type="AREA")
        data.energy = energy
        data.color = color
        data.shape = "DISK"
        data.size = size
        light = bpy.data.objects.new(name, data)
        light.location = location
        light.rotation_euler = (target - light.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(light)
        lights.append(light)

    return camera, [floor, *lights]


def render_preview() -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1200
    scene.render.resolution_y = 1200
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(PREVIEW_OUT)
    scene.render.film_transparent = False
    scene.world.color = (0.002, 0.004, 0.012)
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = -1.1
    scene.frame_set(6)
    bpy.ops.render.render(write_still=True)


def export_usd(heart: bpy.types.Object, proof_objects: list[bpy.types.Object]) -> None:
    for obj in bpy.context.scene.objects:
        obj.select_set(False)
    heart.select_set(True)
    if heart.parent:
        heart.parent.select_set(True)
    bpy.context.view_layer.objects.active = heart
    bpy.ops.wm.usd_export(
        filepath=str(USD_OUT),
        selected_objects_only=True,
        export_animation=True,
        export_materials=True,
        relative_paths=True,
        evaluation_mode="RENDER",
    )


def main() -> None:
    for path in (BLEND_OUT.parent, USD_OUT.parent, PREVIEW_OUT.parent):
        path.mkdir(parents=True, exist_ok=True)
    reset_scene()
    heart = import_and_optimize()
    _, proof_objects = add_proof_stage(heart)
    render_preview()
    export_usd(heart, proof_objects)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))
    print(
        {
            "source": str(SOURCE),
            "vertices": len(heart.data.vertices),
            "triangles": len(heart.data.polygons),
            "usd": str(USD_OUT),
            "blend": str(BLEND_OUT),
            "preview": str(PREVIEW_OUT),
        }
    )


if __name__ == "__main__":
    main()
