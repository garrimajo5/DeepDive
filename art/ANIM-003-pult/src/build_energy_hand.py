"""Build ANIM-003 from accepted MOD-029. Run in Blender 4.5 with -- [base ref]."""
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import bpy
from mathutils import Vector


ORDER = Path(__file__).resolve().parents[1]
REPO = ORDER.parents[1]
BASE = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "origin/main"
FPS = 30
HANDLE_MID = 1.0
SLIDER_TRAVEL = 0.56
SLIDER_SLOPE = -0.103


def blender_point(x, y, z):
    return Vector((x, -z, y))


def smoothstep(value):
    value = min(1.0, max(0.0, value))
    return value * value * (3 - 2 * value)


def import_model():
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp) / "energy-hand-r.glb"
        source.write_bytes(subprocess.check_output(
            ["git", "show", f"{BASE}:models/energy-hand-r.glb"], cwd=REPO
        ))
        bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    assert len(meshes) == 1
    mesh = meshes[0]
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return mesh


def create_rig(mesh):
    skeleton = bpy.data.armatures.new("EnergyHandSkeleton")
    rig = bpy.data.objects.new("EnergyHandRig", skeleton)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    grip = blender_point(0, 0, 0)
    wrist = blender_point(.186, -.035, .001)
    elbow = blender_point(.427, -.021, -.278)
    cuff = blender_point(.810, -.700, -.400)
    chain = [
        ("Root", grip, blender_point(0, .1, 0), None),
        ("UpperArm.R", cuff, elbow, "Root"),
        ("Forearm.R", elbow, wrist, "UpperArm.R"),
        ("Hand.R", wrist, grip, "Forearm.R"),
    ]
    for name, head, tail, parent in chain:
        bone = skeleton.edit_bones.new(name)
        bone.head = head
        bone.tail = tail
        if parent:
            bone.parent = skeleton.edit_bones[parent]
        bone.use_deform = parent is not None
    bpy.ops.object.mode_set(mode="OBJECT")

    groups = {name: mesh.vertex_groups.new(name=name) for name, *_ in chain[1:]}
    for vertex in mesh.data.vertices:
        x = vertex.co.x
        hand = 1 - smoothstep((x - .135) / .125)
        upper = smoothstep((x - .345) / .185)
        for name, weight in (
            ("Hand.R", hand), ("Forearm.R", 1 - hand - upper), ("UpperArm.R", upper)
        ):
            if weight > 0:
                groups[name].add([vertex.index], weight, "REPLACE")
    modifier = mesh.modifiers.new("EnergyHandSkin", "ARMATURE")
    modifier.object = rig
    mesh.parent = rig
    return rig


def pose(rig, clip, fraction):
    upper = rig.pose.bones["UpperArm.R"]
    forearm = rig.pose.bones["Forearm.R"]
    hand = rig.pose.bones["Hand.R"]
    if clip == "PowerSlide":
        height = SLIDER_TRAVEL * (fraction - .5)
        displacement = blender_point(SLIDER_SLOPE * height, height, 0)
        rest = 0
    else:
        rest = 1 - smoothstep(fraction) if clip == "PowerReach" else smoothstep(fraction)
        displacement = blender_point(.13 * rest, -1.25 * rest, -.055 * rest)
    upper.location = upper.bone.matrix_local.to_3x3().inverted() @ displacement
    forearm.rotation_euler = (math.radians(-12) * rest, math.radians(5) * rest, 0)
    hand.rotation_euler = (math.radians(8) * rest, 0, math.radians(-5) * rest)


def create_actions(rig):
    data = rig.animation_data_create()
    animated = (
        ("UpperArm.R", "location"),
        ("Forearm.R", "rotation_euler"),
        ("Hand.R", "rotation_euler"),
    )
    for name, _ in animated:
        rig.pose.bones[name].rotation_mode = "XYZ"
    for clip, duration in (("PowerReach", 12), ("PowerSlide", 30), ("PowerRelease", 12)):
        action = bpy.data.actions.new(clip)
        data.action = action
        action.use_fake_user = True
        for frame in range(duration + 1):
            pose(rig, clip, frame / duration)
            for name, path in animated:
                rig.pose.bones[name].keyframe_insert(data_path=path, frame=frame, group=name)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    rig = create_rig(import_model())
    create_actions(rig)
    bpy.context.scene.frame_set(0)
    bpy.ops.export_scene.gltf(
        filepath=str(ORDER / "energy-hand-r-anim.glb"),
        export_format="GLB",
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_image_format="AUTO",
    )


if __name__ == "__main__":
    main()
