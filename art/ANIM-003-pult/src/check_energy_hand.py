"""Re-import ANIM-003, check motion and rasterize the acceptance camera at 2400x1080."""
import json
import math
from pathlib import Path

import bpy
from mathutils import Vector
import numpy as np


ORDER = Path(__file__).resolve().parents[1]
LOCAL = ORDER / "local"
WIDTH, HEIGHT = 2400, 1080
EYE = np.array((-3.4976, 1.4541, -2.0))
YAW, PITCH = map(math.radians, (70, -32))
FORWARD = np.array((-math.sin(YAW) * math.cos(PITCH), math.sin(PITCH),
                    -math.cos(YAW) * math.cos(PITCH)))
RIGHT = np.array((math.cos(YAW), 0, -math.sin(YAW)))
UP = np.cross(RIGHT, FORWARD)
FOCAL = HEIGHT / (2 * math.tan(math.radians(36)))
MIDPOINT = np.array((-4.54575, 1.0, -2.0))


def knob(share, lateral=0):
    height = .72 + .56 * share
    return np.array((-4.52 - .103 * (height - .75), height, -2 + lateral))


def project(points):
    delta = points - EYE
    depth = delta @ FORWARD
    assert np.all(depth > .03), "triangle crosses the near plane"
    return np.column_stack((WIDTH / 2 + FOCAL * (delta @ RIGHT) / depth,
                            HEIGHT / 2 - FOCAL * (delta @ UP) / depth))


def raster(points, triangles):
    mask = np.zeros((HEIGHT, WIDTH), dtype=bool)
    for a, b, c in points[triangles]:
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)), 0).astype(int)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)), (WIDTH, HEIGHT)).astype(int)
        if x0 >= x1 or y0 >= y1:
            continue
        y, x = np.ogrid[y0:y1, x0:x1]
        def edge(p, q):
            return (q[0] - p[0]) * (y + .5 - p[1]) - (q[1] - p[1]) * (x + .5 - p[0])
        ab, bc, ca = edge(a, b), edge(b, c), edge(c, a)
        mask[y0:y1, x0:x1] |= ((ab >= 0) & (bc >= 0) & (ca >= 0)) | (
            (ab <= 0) & (bc <= 0) & (ca <= 0)
        )
    return mask


def world_coordinates(points):
    return np.column_stack((points[:, 0], points[:, 2], -points[:, 1]))


def sample(scene, rig, mesh, action, phase):
    rig.animation_data.action = action
    rig.animation_data.action_slot = action.slots[0]
    start, stop = action.frame_range
    frame = start + (stop - start) * phase
    scene.frame_set(math.floor(frame), subframe=frame % 1)
    evaluated = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    vertices = np.array([tuple(evaluated.matrix_world @ v.co) for v in evaluated.data.vertices])
    triangles = np.array([tuple(t.vertices) for t in evaluated.data.loop_triangles])
    root = rig.pose.bones["Root"]
    assert root.matrix_basis.is_identity
    hand = rig.pose.bones["Hand.R"]
    grip = rig.matrix_world @ hand.matrix @ hand.bone.matrix_local.inverted() @ Vector((0, 0, 0))
    return vertices, triangles, np.array((grip.x, grip.z, -grip.y))


def main():
    LOCAL.mkdir(exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=str(ORDER / "energy-hand-r-anim.glb"))
    rig, = [obj for obj in scene.objects if obj.type == "ARMATURE"]
    mesh, = [obj for obj in scene.objects if obj.type == "MESH"
             and any(mod.type == "ARMATURE" and mod.object == rig for mod in obj.modifiers)]
    assert len(rig.data.bones) == 4
    assert any(mod.type == "ARMATURE" and mod.object == rig for mod in mesh.modifiers)
    assert all(abs(sum(group.weight for group in vertex.groups) - 1) < 1e-4
               for vertex in mesh.data.vertices)
    report, seams = {}, {}
    for name, frames in (("PowerReach", 12), ("PowerSlide", 30), ("PowerRelease", 12)):
        action, = [action for action in bpy.data.actions if name in action.name]
        assert abs((action.frame_range[1] - action.frame_range[0]) - frames) < .001, (name, tuple(action.frame_range))
        report[name], seams[name] = [], {}
        for phase in sorted(set(np.linspace(0, 1, frames + 1)) | {0, .25, .5, .75, 1}):
            vertices, triangles, grip = sample(scene, rig, mesh, action, phase)
            assert len(triangles) == 1064 and np.isfinite(vertices).all()
            if phase in (0, .5, 1):
                seams[name][phase] = vertices
            share = phase if name == "PowerSlide" else .5
            vertices = world_coordinates(vertices) + MIDPOINT
            mask = raster(project(vertices), triangles)
            neighbours = project(np.array([knob(share, side) for side in (-.17, +.17)]))
            grip_error = np.linalg.norm(grip + MIDPOINT - knob(share))
            row = dict(phase=float(phase), pixels=int(mask.sum()),
                       table_pixels=int(mask[190:669, 1660:2361].sum()),
                       blocked_centers=int(sum(mask[int(y), int(x)] for x, y in neighbours)),
                       grip_error_m=float(grip_error))
            report[name].append(row)
    for left, right in (
        (seams["PowerReach"][0], seams["PowerRelease"][1]),
        (seams["PowerReach"][1], seams["PowerSlide"][.5]),
        (seams["PowerRelease"][0], seams["PowerSlide"][.5]),
    ):
        assert np.max(np.abs(left - right)) < 1e-5
    out = LOCAL / "energy-hand-qa.json"
    out.write_text(json.dumps(report, indent=2))
    for name, rows in report.items():
        print(name, "peak pixels", max(row["pixels"] for row in rows),
              "table pixels", max(row["table_pixels"] for row in rows),
              "blocked centers", max(row["blocked_centers"] for row in rows),
              "slide max error", max(row["grip_error_m"] for row in rows) if name == "PowerSlide" else "-")
    assert all(row["pixels"] <= 648000 and row["table_pixels"] == 0
               and row["blocked_centers"] == 0 for rows in report.values() for row in rows)
    assert max(row["grip_error_m"] for row in report["PowerSlide"]) < 1e-4


if __name__ == "__main__":
    main()
