"""Real grounded bench contacts: no torso cuts in front, real occlusion behind."""
import json
from pathlib import Path
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[2]
base = root / "build/bench-review"
checks = 0
rear_occlusion = False


def frame(name):
    return np.asarray(Image.open(base / f"{name}.png").convert("RGB"), dtype=np.int16)


for pose in json.loads((base / "contact.json").read_text("utf8")):
    i = pose["edge"]
    assert 0.5 < pose["gap"] < 1.2 and abs(pose["position"][1]) < 0.02, pose
    checks += 1
    actor, empty = frame(f"edge{i}_actor"), frame(f"edge{i}_empty")
    mask = np.max(np.abs(actor - empty), axis=2) > 5
    assert np.count_nonzero(mask) > 1000, "Reference character is missing"
    checks += 1
    hidden = []
    for mode in ["proxy", "painted"]:
        image = frame(f"edge{i}_{mode}")
        count = int(np.count_nonzero(mask & (np.max(np.abs(image - actor), axis=2) > 5)))
        hidden.append(count)
        if pose["front"] > 0:
            assert count < 3, f"Bench/ground cuts into the front-facing body: {i} {mode} {count}"
            checks += 1
    assert abs(hidden[0] - hidden[1]) < 30, f"Painted and live depth disagree: {i} {hidden}"
    checks += 1
    if pose["front"] < 0 and min(hidden) > 100:
        rear_occlusion = True
    print(f"edge{i}: grounded, contact gap={pose['gap']:.3f}, occluded body pixels proxy/painted={hidden}")
assert rear_occlusion, "Bench must still occlude a character standing behind it"
checks += 1

# Known clear ground patches. Decode the saved pass and compare with y=0.
passes = root / "experiments/painted_map/passes"
metadata = json.loads((passes / "camera.json").read_text("utf8"))
transform = np.asarray(metadata["transform"])
basis, origin = transform[:9].reshape(3, 3).T, transform[9:]
depth = np.asarray(Image.open(passes / "depth.png").convert("RGB")) / 255.0
height, width = depth.shape[:2]
for u, v in [(0.5, 0.55), (0.6, 0.8), (0.8, 0.9), (0.4, 0.95)]:
    x, y = int(u * width), int(v * height)
    uv = ((x + 0.5) / width, (y + 0.5) / height)
    assert metadata["depth_encoding"] == "rgb5_centered"
    digits = np.clip(np.floor(depth[y, x] * 63 + 0.5) - 16, 0, 31)
    distance = digits @ np.array([1024, 32, 1]) / 32767 * metadata["far"]
    world = origin + basis @ np.array([(uv[0] - 0.5) * metadata["coverage"][0], (0.5 - uv[1]) * metadata["coverage"][1], -distance])
    assert abs(world[1]) < 0.01, f"Ground depth is wrong at {uv}: y={world[1]}"
    checks += 1
    print(f"ground {uv}: decoded height={world[1]:.6f}")

log = (base / "render.log").read_text("utf8")
assert "BENCH_RENDERED" in log and "SCRIPT ERROR" not in log and "\nERROR:" not in log
print(f"OCCLUSION: {checks} rendered checks, 0 failures")
