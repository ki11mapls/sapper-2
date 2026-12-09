"""Check real rendered idle/walk poses: detector attached, not drawn on the back."""
from pathlib import Path
import json
import cv2
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[2]
base = root / "build/detector-review"
checks = 0
poses = json.loads((base / "poses.json").read_text("utf8"))


def frame(name):
    return np.asarray(Image.open(base / f"{name}.png").convert("RGB"), dtype=np.int16)


for direction in ["south", "east", "north", "west"]:
    for pose in ["idle", "walk"]:
        name = f"{direction}_{pose}"
        tool, body, empty = (frame(name + "_" + part) for part in ["tool", "body", "empty"])
        body_mask = np.max(np.abs(body - empty), axis=2) > 5
        tool_mask = np.max(np.abs(tool - body), axis=2) > 5
        visible = np.count_nonzero(tool_mask)
        distance = cv2.distanceTransform((~body_mask).astype(np.uint8), cv2.DIST_L2, 5)
        gap = float(distance[tool_mask].min()) if visible else float("inf")
        print(f"{name}: visible detector={visible} pixels, gap to hand/body={gap:.2f} pixels")
        assert visible > 20 and gap <= 4, f"Detector detached or invisible in {name}"
        checks += 1

        x, y = (round(value) for value in poses[name]["coil"])
        coil_pixels = np.count_nonzero(tool_mask[max(0,y-22):y+23,max(0,x-22):x+23])
        print(f"  visible coil near ground: {coil_pixels} pixels")
        assert coil_pixels > 20, f"Detector coil is hidden under the ground in {name}"
        checks += 1
        if direction == "north":
            overlap = np.count_nonzero(tool_mask & body_mask)
            print(f"  detector over back/body: {overlap} pixels")
            assert overlap < 3, f"Detector is rendered on the back in {name}"
            checks += 1
log = (base / "render.log").read_text("utf8")
assert "DETECTOR_RENDERED" in log and "SCRIPT ERROR" not in log and "\nERROR:" not in log
print(f"DETECTOR: {checks} rendered checks, 0 failures")
