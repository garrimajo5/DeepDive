"""Re-run the bounded-wrist test with the root placement supplied in #727."""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).parent))
from gltf_support import Matrix, Vector
from neutral_wrist_20261127 import m, search

# At heading 90 degrees, ship +Z is model -X. The scene camera and
# all panel world coordinates stay at the positions used by the existing test.
ROOT_SHIFT = Vector((-.20, 0, 0))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    sex_filter = (args[0],) if args else ("muzhchina", "zhenshchina")
    shift = float(args[1]) if args else .20
    report_name = "offset-panel-20261128.json" if not args else f"offset-{sex_filter[0]}-{shift:.3f}-20261128.json"
    initial = json.loads((m.ROOT / "planted-sweep-20261125.json").read_text())
    previous = json.loads((m.ROOT / "planted-refine-20261125.json").read_text())
    sample = m.sample

    def shifted_sample(*args, **kwargs):
        rig, pose = sample(*args, **kwargs)
        transform = Matrix.Translation(Vector((-shift, 0, 0)))
        return rig, {joint: transform @ value for joint, value in pose.items()}

    m.sample = shifted_sample
    try:
        results = {
            sex: search(sex, initial[sex]["measured"], previous[sex]["results"])
            for sex in sex_filter
        }
    finally:
        m.sample = sample
    (m.ROOT / report_name).write_text(
        json.dumps({"root_ship_xyz_m": [-2.85, 0, -2 + shift], "heading_deg": 90, "models": results}, indent=2)
        + "\n"
    )


if __name__ == "__main__":
    main()
