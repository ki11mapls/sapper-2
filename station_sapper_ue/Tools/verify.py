"""Check source parity without starting either editor."""
import collections
import json
from pathlib import Path

root=Path(__file__).resolve().parents[1]
src=root.parent/"station_sapper"
content=root/"Content"
read=lambda name:json.loads((content/"Data"/name).read_text(encoding="utf-8"))
scene=read("world.json")
assets=read("assets.json")
story=read("station.json")
config=read("free.json")
assert config==json.loads((src/"free.json").read_text(encoding="utf8"))
assert story==json.loads((src/"dialogue/station.json").read_text(encoding="utf8"))
assert len(scene["markers"])==14 and len(scene["nodes"])==2676
assert len(scene["boxes"])+len([s for s in scene["groups"] if s.startswith("Collision")])==248
assert len(scene["props"])==7 and len(scene["targets"])==36
assert len(scene["goals"])==len(config["stages"])==7
assert all(k in assets for k in scene["groups"])
assert all(a[0] in scene["groups"] for a in scene["nodes"].values())
assert len(scene["instances"])==19
assert sum(map(len,scene["instances"].values()))==14127
for key,values in scene["instances"].items():
    assert not any(t[0]==[0,0,0] for t in values),key
for key,group in assets.items():
    for paths in group.values():
        for path in paths:
            file=content/(path.removeprefix("/Game/").split(".")[0]+".uasset")
            assert file.is_file(),file
for key in ["Valley.umap","BP_Walker.uasset","ABP_Sapper.uasset","Ground/M_Watershed.uasset","Ground/MI_Valley.uasset","Surfaces/M_Patina.uasset"]:
    assert (content/"Station"/key).is_file()
for name,entry in story["dialogues"].items():
    lines=entry["lines"]
    def visit(i,seen):
        if i in (-1,len(lines)):return
        assert 0<=i<len(lines) and i not in seen,(name,i)
        for option in lines[i].get("choices",[lines[i]]):
            visit(option.get("next",i+1),seen|{i})
    visit(0,set())
print("Verified",len(story["dialogues"]),"dialogues,",sum(len(v["lines"]) for v in story["dialogues"].values()),"lines")
print(collections.Counter(kind for entry in assets.values() for kind,paths in entry.items() for _ in paths))

