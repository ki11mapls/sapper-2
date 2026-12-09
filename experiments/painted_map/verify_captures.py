"""Verify real windowed captures, projection and immutable 2D artwork."""
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageChops

root = Path(__file__).resolve().parents[2]
base = root / "build/painted_map"
art_directory = root / "experiments/painted_map/art"
active = json.loads((art_directory / "active.json").read_text("utf8"))
art = art_directory / active["asset"]
record = json.loads((art_directory / active["provenance"]).read_text("utf-8"))
assert hashlib.sha256(art.read_bytes()).hexdigest() == record["sha256"]
assert list(Image.open(art).size) == record["size"]
assert not (root / "experiments/painted_map/passes/albedo.png").exists()


def changed(first, second):
    a = Image.open(base / f"{first}.png").convert("RGB")
    b = Image.open(base / f"{second}.png").convert("RGB")
    assert a.size == b.size == (1280, 720)
    difference = ImageChops.difference(a, b).crop((0, 65, 1280, 680))
    return sum(max(pixel) > 5 for pixel in difference.getdata())


front = changed("front_actor", "front_empty")
truck = changed("truck_actor", "truck_empty")
shelter = changed("shelter_actor", "shelter_empty")
lamp = changed("lamp_on", "lamp_off")
shadow = changed("shadow_on", "shadow_off")
time_of_day = changed("day", "night")
print(f"Visible sprite pixels: front={front}, truck={truck}, shelter={shelter}")
print(f"Affected pixels: flashlight={lamp}, sprite shadow={shadow}, day/night={time_of_day}")
assert front > 1000
assert truck < front * 0.1
assert shelter < 10
assert lamp > 1000
assert shadow > 50
assert time_of_day > 100000
print("PAINTED_RENDER: 9 checks, 0 failures")
