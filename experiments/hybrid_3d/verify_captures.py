"""Analyze real Godot captures; requires Pillow, only for optional visual QA."""
from collections import Counter
from pathlib import Path
from PIL import Image, ImageChops

root = Path(__file__).resolve().parents[2]
captures = root / "build/hybrid_3d"


def changed_pixels(first: str, second: str) -> int:
    a = Image.open(captures / f"{first}_native.png").convert("RGB")
    b = Image.open(captures / f"{second}_native.png").convert("RGB")
    difference = ImageChops.difference(a, b).crop((0, 65, 640, 330))
    return sum(max(pixel) > 5 for pixel in difference.getdata())


front = changed_pixels("front_actor", "front_empty")
behind = changed_pixels("behind_actor", "behind_empty")
roof = changed_pixels("roof_actor", "roof_empty")
lamp = changed_pixels("lamp_on", "lamp_off")
lighting = changed_pixels("night", "day")
shadow = changed_pixels("shadow_on", "shadow_off")
print(f"Visible actor pixels: front={front}, behind truck={behind}, under roof={roof}")
print(f"Changed background pixels: flashlight={lamp}, day/night={lighting}")
print(f"Character shadow pixels: {shadow}")
assert front > 200, "Sprite is not visible in front of scenery"
assert behind < front * 0.55, "Truck does not occlude the sprite"
assert roof < 10, "Roof depth does not hide the sprite"
assert lamp > 250, "Flashlight does not illuminate the flat background"
assert lighting > 10000, "Lighting presets do not change the scene"
assert shadow > 20, "Sprite does not cast a shadow into the background pass"
normal = Image.open(root / "experiments/hybrid_3d/baked/normal.png").convert("RGBA")
assert Counter(normal.getdata())[(128, 255, 128, 255)] > 100000, "Ground normals are not world-space up"
print("HYBRID_RENDER: 7 checks, 0 failures")
