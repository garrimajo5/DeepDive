"""Test the shoulder placement and heading envelope approved in issue #727."""
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).parent))
from gltf_support import Matrix
from neutral_wrist_20261127 import (
    SHARES, Vector, accessor, m, make_poses, measure, np, panel_points, passes, read, reference,
)


def placed_pose(rig, base, heading, shoulder_z):
    rotation = Matrix.Rotation(math.radians(heading - 90), 4, "Y")
    shoulder = rotation @ base[rig.names["RightArm"]].translation
    # Reference root at ship z=-2. Model +X points toward ship -Z at heading 90.
    root_z = shoulder_z + shoulder.x
    transform = Matrix.Translation(Vector((-2 - root_z, 0, 0))) @ rotation
    return root_z, {index: transform @ bone for index, bone in base.items()}


def search(sex, seeds):
    doc, binary = read(m.REPO / "models" / f"ekipazh-{sex}.glb")
    rig, base = m.sample(doc, binary, "PostIdle")
    primitive = doc["meshes"][0]["primitives"][0]
    triangles = accessor(doc, binary, primitive["indices"]).astype(int).reshape(-1, 3)
    _, weights, joints = m.skin(doc, binary, rig, base)
    right_arm = [rig.j.index(rig.names["Right" + name]) for name in ("Shoulder", "Arm", "ForeArm", "Hand")]
    influence = np.sum(weights * np.isin(joints, right_arm), axis=1)
    chosen = triangles[influence[triangles].mean(axis=1) > .5]
    vertex_ids, triangle_ids = np.unique(chosen, return_inverse=True)
    arm_triangles = triangle_ids.reshape(-1, 3)
    points = accessor(doc, binary, primitive["attributes"]["POSITION"])[vertex_ids]
    homogeneous = np.column_stack((points, np.ones(len(points))))
    arm_weights, arm_joints = weights[vertex_ids], joints[vertex_ids]
    bind = accessor(doc, binary, doc["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    neighbours = {share: panel_points(share) for share in SHARES}

    minima = np.array([-.14, -.17, -.16, .10, -.7, -.7, .17, -1.25, -.52, -2.4, -2.4, 70, -2.2])
    maxima = np.array([.14, -.015, .065, 1.2, 1.2, .9, .45, 1.25, .52, 2.4, 2.4, 110, -1.7])
    spread = np.array([.031, .028, .03, .14, .24, .20, .035, .4, .23, .4, .4, 8, .074])
    rng = np.random.default_rng(72729)
    pool = []
    best_by_cell = {}
    reachable = visible = 0
    for trial in range(6200):
        if trial < len(seeds):
            values = np.array([*seeds[trial], 90, -2.0])
        elif trial % 4 == 0 or not pool:
            values = np.array([*seeds[rng.integers(len(seeds))], rng.uniform(70, 110), rng.uniform(-2.2, -1.7)])
            values = np.clip(values + rng.normal(size=13) * spread * .7, minima, maxima)
        else:
            parent = pool[rng.integers(len(pool))][2]
            values = np.clip(parent + rng.normal(size=13) * spread * rng.choice((.25, .7, 1.3)), minima, maxima)
        heading, shoulder_z = values[-2:]
        root_z, placed = placed_pose(rig, base, heading, shoulder_z)
        poses = make_poses(rig, placed, values[:-2], (0, .25, .5, .75, 1))
        if poses is None:
            continue
        reachable += 1
        hits = 0
        for share, pose in poses.items():
            transforms = np.array([np.array(pose[joint]) for joint in rig.j]) @ bind
            current = sum(
                arm_weights[:, i, None] * np.einsum("nij,nj->ni", transforms[arm_joints[:, i]], homogeneous)
                for i in range(4)
            )[:, :3]
            hits += sum(reference.hits(current, arm_triangles, neighbours[share]))
        visible += hits == 0
        score = hits + .1 * (abs(values[3]) + abs(values[4]) + 3 * np.linalg.norm(values[:3]))
        entry = (score, trial, values, hits)
        pool = sorted([*pool, entry], key=lambda row: row[:2])[:45]
        cell = (round(heading / 5), round(shoulder_z / .05))
        if cell not in best_by_cell or score < best_by_cell[cell][0]:
            best_by_cell[cell] = entry
    print(sex, "reachable", reachable, "visible centres at five shares", visible, flush=True)
    tested = []
    finalists = {row[1]: row for row in [*pool[:14], *sorted(best_by_cell.values(), key=lambda row: row[:2])[:18]]}
    for _, _, values, quick_hits in sorted(finalists.values(), key=lambda row: row[:2]):
        heading, shoulder_z = values[-2:]
        root_z, placed = placed_pose(rig, base, heading, shoulder_z)
        poses = make_poses(rig, placed, values[:-2])
        samples = [measure(doc, binary, rig, pose, triangles, share) for share, pose in poses.items()]
        tested.append({
            "heading_deg": float(heading), "shoulder_z_m": float(shoulder_z), "root_z_m": float(root_z),
            "values": values[:-2].tolist(), "quick_hits": quick_hits, "samples": samples, "passes": passes(samples),
        })
    print(sex, "diagnostic passes", sum(row["passes"] for row in tested), flush=True)
    return {"trials": 6200, "reachable": reachable, "visible_centres": visible, "tested": tested}


if __name__ == "__main__":
    sources = json.loads((m.ROOT / "offset-panel-20261128.json").read_text())["models"]
    previous = json.loads((m.ROOT / "neutral-wrist-20261127.json").read_text())
    results = {
        sex: search(sex, [row["values"] for row in sources[sex]["tested"] + previous[sex]["tested"]])
        for sex in ("muzhchina", "zhenshchina")
    }
    (m.ROOT / "panel-heading-20261129.json").write_text(json.dumps(results, indent=2) + "\n")
