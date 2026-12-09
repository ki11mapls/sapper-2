"""Check real GPU frames for the reported light/self-shadow regressions."""
from pathlib import Path
import hashlib
import json
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[2]
base = root / "build/lighting-fix-review"
checks = 0


def check(condition, label):
    global checks
    checks += 1
    assert condition, label


def frame(name):
    return np.asarray(Image.open(base / f"{name}.png").convert("RGB"), dtype=np.float32)


def difference(a, b):
    return np.max(np.abs(a - b), axis=2) > 5


for direction in ["north", "east", "south", "west"]:
    shadowed = frame(direction + "_caster")
    clear = frame(direction + "_clear")
    off = frame(direction + "_off")
    self_shadow = np.count_nonzero(difference(shadowed, clear))
    lit = np.count_nonzero(difference(clear, off))
    print(f"{direction}: self-shadow pixels={self_shadow}, illuminated pixels={lit}")
    check(self_shadow < 25, direction + ": actor obstructs its flashlight")
    check(lit > 3000, direction + ": flashlight fails to illuminate the level")

actor_day, empty_day = frame("actor_day"), frame("empty_day")
actor_night, empty_night = frame("actor_night"), frame("empty_night")
mask = difference(actor_day, empty_day) & difference(actor_night, empty_night)
mask[:65] = False
mask[680:] = False
day_rgb, night_rgb = actor_day[mask].mean(0), actor_night[mask].mean(0)
print("Actor RGB in daylight / night:", day_rgb, night_rgb)
check(day_rgb.mean() > night_rgb.mean() * 1.15, "actor ignores day/night lighting")
porch, porch_empty = frame("porch_actor"), frame("porch_empty")
porch_mask = difference(porch, porch_empty)
porch_mask[:65] = False
porch_mask[680:] = False
porch_rgb = porch[porch_mask].mean(0)
print("Actor RGB by the warm lamp:", porch_rgb)
check(porch_rgb[0] / max(porch_rgb[1], 1) > night_rgb[0] / max(night_rgb[1], 1) * 1.08, "actor ignores local lamp color")
check(np.count_nonzero(difference(frame("shadow_on"), frame("shadow_off"))) > 50, "actor stopped casting sun/level shadows")
check(np.count_nonzero(difference(frame("crate_shadow"), frame("crate_no_shadow"))) > 50, "proxy geometry does not cast a flashlight shadow")
art_directory = root / "experiments/painted_map/art"
active = json.loads((art_directory / "active.json").read_text("utf8"))
art = art_directory / active["asset"]
record = json.loads((art_directory / active["provenance"]).read_text("utf-8"))
check(hashlib.sha256(art.read_bytes()).hexdigest() == record["sha256"], "original drawing changed")
log = (base / "render.log").read_text("utf-8")
check("LIGHTING_FIX_RENDERED" in log and "SCRIPT ERROR" not in log and "\nERROR:" not in log, "renderer failed")
print(f"LIGHTING_RENDER: {checks} checks, 0 failures")
