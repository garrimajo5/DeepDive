"""Render MOD-029 motion sheets using the approved panel camera and a side view."""
import math
from pathlib import Path
import subprocess
import sys
import tempfile

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_energy_hand import EYE, FORWARD, MIDPOINT, ORDER, knob


def point(value):
    x, y, z = value
    return Vector((x, -z, y))


def camera(scene, location, direction, orthographic=None):
    bpy.ops.object.camera_add(location=location)
    obj = bpy.context.object
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    if orthographic:
        obj.data.type, obj.data.ortho_scale = "ORTHO", orthographic
    else:
        obj.data.sensor_fit = "VERTICAL"
        obj.data.sensor_height = 32
        obj.data.lens = 32 / (2 * math.tan(math.radians(36)))
    scene.camera = obj
    return obj


def render(scene, camera, filename, width=420, height=189):
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.filepath = str(ORDER / "local" / filename)
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 6
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "PNG"
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.27, .32, .4, 1)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = .8
    bpy.ops.import_scene.gltf(filepath=str(ORDER / "energy-hand-r-anim.glb"))
    rig, = [obj for obj in scene.objects if obj.type == "ARMATURE"]
    rig.location = point(MIDPOINT)
    before = set(bpy.data.objects)
    with tempfile.TemporaryDirectory() as folder:
        file = Path(folder) / "pult-energii.glb"
        file.write_bytes(subprocess.check_output(
            ["git", "show", "54314f48:models/pult-energii.glb"], cwd=ORDER.parents[1]
        ))
        bpy.ops.import_scene.gltf(filepath=str(file))
    panel = set(bpy.data.objects) - before
    placement = Matrix.Translation(point((-4.9, 0, -2))) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
    for obj in panel:
        if obj.parent not in panel:
            obj.matrix_world = placement @ obj.matrix_world
    sliders = {}
    with tempfile.TemporaryDirectory() as folder:
        file = Path(folder) / "polzunok.glb"
        file.write_bytes(subprocess.check_output(
            ["git", "show", "54314f48:models/polzunok.glb"], cwd=ORDER.parents[1]
        ))
        for lateral in (-.34, -.17, 0, .17, .34):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(file))
            objects = set(bpy.data.objects) - before
            mount = bpy.data.objects.new(f"Slider {lateral:+.2f}", None)
            bpy.context.collection.objects.link(mount)
            for obj in objects:
                if obj.parent not in objects:
                    obj.parent = mount
            panel.update(objects)
            sliders[lateral] = mount

    def set_sliders(share):
        for lateral, mount in sliders.items():
            xyz = knob(share, lateral)
            xyz[0] -= .03
            mount.matrix_world = Matrix.Translation(point(xyz)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")
    eye = camera(scene, point(EYE), point(FORWARD))
    target = point(MIDPOINT + (.30, -.24, -.12))
    side = camera(scene, target + Vector((0, -2.3, -.15)), Vector((0, 2.3, -.15)), 2.55)
    bpy.ops.object.light_add(type="AREA", location=point((-3.2, 2.2, -1.5)))
    lamp = bpy.context.object
    lamp.data.energy, lamp.data.size = 180, 1.4
    lamp.rotation_euler = (target - lamp.location).to_track_quat("-Z", "Y").to_euler()

    for name in ("PowerReach", "PowerSlide", "PowerRelease"):
        clip, = [action for action in bpy.data.actions if name in action.name]
        rig.animation_data.action = clip
        rig.animation_data.action_slot = clip.slots[0]
        start, end = clip.frame_range
        for index, phase in enumerate((0, .25, .5, .75, 1)):
            frame = start + (end - start) * phase
            scene.frame_set(math.floor(frame), subframe=frame % 1)
            set_sliders(phase if name == "PowerSlide" else .5)
            render(scene, eye, f"{name}-camera-{index}.png")
            render(scene, side, f"{name}-side-{index}.png", 420, 300)
    for obj in panel:
        obj.hide_render = True
    rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    for index, location in enumerate(((0, -2, 0), (0, 0, 2), (2, 0, 0))):
        direction = Vector(location)
        view = camera(scene, target + direction, -direction, 1.36)
        render(scene, view, f"energy-preview-{index}.png", 400, 360)
    rig.animation_data.action = next(action for action in bpy.data.actions if "PowerSlide" in action.name)
    rig.animation_data.action_slot = rig.animation_data.action.slots[0]
    for obj in panel:
        obj.hide_render = False
    start, end = rig.animation_data.action.frame_range
    for index in range(16):
        frame = start + (end - start) * index / 15
        scene.frame_set(math.floor(frame), subframe=frame % 1)
        set_sliders(index / 15)
        render(scene, eye, f"energy-slide-{index:02}.png")


if __name__ == "__main__":
    main()
