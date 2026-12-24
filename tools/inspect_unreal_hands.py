"""UEA-002: close-up reference images and weighted hand geometry inventory."""
import bpy
import json
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "unreal/AnimationLab/Evidence/Hands"
OUT.mkdir(parents=True, exist_ok=True)
report = {}
for side in ("red", "blue"):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT / f"unreal/AnimationLab/SourceAssets/Soldiers/soldier_{side}_full.blend"))
    rig = next(ob for ob in bpy.context.scene.objects if ob.type == "ARMATURE")
    rig.animation_data_clear()
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    report[side] = {}
    for hand in ("Left", "Right"):
        def point(name):
            return rig.matrix_world @ rig.data.bones[hand + name].head_local
        wrist = point("Hand")
        middle = point("HandMiddle1")
        index = point("HandIndex1")
        forward = (middle - wrist).normalized()
        across = (index - middle).normalized()
        normal = forward.cross(across).normalized()
        center = wrist + forward * 0.08
        inventory = {}
        samples = []
        for ob in scene.objects:
            if ob.type != "MESH" or ob.find_armature() != rig:
                continue
            for vertex in ob.data.vertices:
                p = ob.matrix_world @ vertex.co
                if (p - wrist).length > 0.25:
                    continue
                weights = {ob.vertex_groups[g.group].name: g.weight for g in vertex.groups if g.weight > 0.01}
                if not any(name.startswith(hand + "Hand") for name in weights):
                    continue
                for name in weights:
                    inventory[name] = inventory.get(name, 0) + 1
                offset = p - wrist
                samples.append({"mesh": ob.name, "index": vertex.index,
                                "point": list(p), "along": offset.dot(forward),
                                "across": offset.dot(across), "normal": offset.dot(normal), "weights": weights})
        report[side][hand] = {"wrist": list(wrist), "middle": list(middle), "index": list(index),
                              "weighted_vertex_counts": inventory, "vertices": samples}
        for sign in (-1, 1):
            bpy.ops.object.camera_add(location=center + normal * sign * 0.5)
            camera = bpy.context.object
            camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.type = "ORTHO"
            camera.data.ortho_scale = 0.28
            scene.camera = camera
            scene.render.filepath = str(OUT / f"{side}_{hand}_{sign}.png")
            bpy.ops.render.render(write_still=True)
            bpy.data.objects.remove(camera, do_unlink=True)
        print("HAND_AUDIT", side, hand, json.dumps(inventory))
(OUT / "geometry_inventory.json").write_text(json.dumps(report), encoding="utf-8")
print("HAND_AUDIT COMPLETE")
