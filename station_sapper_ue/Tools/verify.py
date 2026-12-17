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
# Keep parity for the original branches, except the four revised lines leading into the hall.
baseline=json.loads((src/"dialogue/station.json").read_text(encoding="utf8"))
for key,originals in {
    "operator":{"Да хрен его знает. Вчера всё закрыл, сегодня прихожу — дверь открыта.", "И давно дверь открыта?"},
    "report":{"Дозор, я на месте. С оператором поговорил. Кто-то открывал станцию. Он внутрь не заходил.",
              "Принял. Жди дальнейших указаний."}
}.items():
    for i,line in enumerate(baseline["dialogues"][key]["lines"]):
        if line.get("text") in originals:
            text=story["dialogues"][key]["lines"][i]["text"]
            assert text and text!=line["text"]
            line["text"]=text
hall=story["dialogues"]["hall_report"]
assert hall["event"]=="hall_reported" and hall["lines"]
baseline["dialogues"]["hall_report"]=hall
assert story==baseline
finale=read("finale_assets.json")
for key,path in finale.items():
    assert (content/(path.removeprefix("/Game/").split(".")[0]+".uasset")).is_file(),key
assert set("Leaf Surround InnerPull LooseFibre Mirror Silver Padlock HallShell SewingKit SnipL SnipR Yarn Marker Rushes Handset HallSigns Impressions Puff Flake Snip Inhale Resonance After".split()) == set(finale)
views=read("inspections.json")["views"]
ids={v["id"] for v in views}
assert len(ids)==len(views) and {"Door","Lock","Mirror","Open","Kit","Hands","Face"}<=ids
points=[s["id"] for v in views for s in v.get("spots",[])]
assert len(points)==len(set(points))
for view in views:
    assert len(view["eye"])==len(view["aim"])==3 and 0<view["fov"]<150 and view["seconds"]>0
    assert set(view.get("required",[])) <= set(points)
    if view.get("interior"):
        assert view["reach"]>0 and view["required"] and len(view["center"])==3
print("Verified",len(finale),"finale assets and",len(views),"inspection views")
slice_assets=read("slice_assets.json")
import wave
from array import array
assert {"GateL","GateR","Patch","Token","ChipA","ChipB","ChipC","ShiftLog","Glove","Brickworks",
        "WoodWest","WoodEast","WoodFar","TankBase","RainLine","Pallet","WireSpans"}<=slice_assets.keys()
assert {"FX_Carrier","FX_Hinge","FX_Soil","FX_Grain","FX_Match","FX_Leaf"}|{"FX_Note"+str(i) for i in range(8)}<=slice_assets.keys()
for name,path in slice_assets.items():
    assert path.startswith("/Game/Environment/ValleyArt/")
    assert (content/(path.removeprefix("/Game/").split(".")[0]+".uasset")).is_file(),name
    src48=root/"Art/Parallel48"
    if name.startswith("FX_"):
        with wave.open(str(src48/"Sound"/(name+".wav"))) as clip:
            assert (clip.getnchannels(),clip.getsampwidth(),clip.getframerate())==(1,2,48000)
            samples=array("h",clip.readframes(clip.getnframes()))
            assert 0<max(map(abs,samples))<32767,name
    else:
        with (src48/"Props"/(name+".glb")).open("rb") as model:
            assert model.read(4)==b"glTF",name
for pack in ["Finishes/M_ClearView","Finishes/M_Weathered","Finishes/M_Breeze","Ground/MI_ValleyNovember","Ground/T_RoadChannels","Ground/M_November"]:
    assert (content/"Environment/ValleyArt"/(pack+".uasset")).is_file(),pack
assert all((content/"Environment/ValleyArt/Foliage"/("FT_P48_"+k+".uasset")).is_file()
           for k in ("Alder","Birch","Brush","Weeds","Grass","Litter","Snag"))
print("Verified",len(slice_assets),"slice assets including source GLBs, sound levels, foliage and the November material")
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
environment=content/"Environment"
assert (content/"Archive/Valley_Static.umap").is_file()
for material in ("M_Landscape_Master","MI_Valley_Landscape"):
    assert (environment/(material+".uasset")).is_file()
assert len(list((environment/"Foliage").glob("FT_*.uasset")))>=18
terrain=root/"TerrainSource"
samples=883*1261
assert (terrain/"Valley.r16").stat().st_size==samples*2
weights=[]
for name in "Grass Dirt Mud Gravel Moss Concrete".split():
    assert (environment/"Layers"/("LI_"+name+".uasset")).is_file()
    assert (environment/"Surfaces"/("PM_"+name+".uasset")).is_file()
    data=(terrain/(name+".r8")).read_bytes()
    assert len(data)==samples and max(data)>10
    weights.append(data)
assert all(sum(values)==255 for values in zip(*weights))
roads=json.loads((terrain/"routes.json").read_text())
assert len(roads)==7 and sum(len(r)-1 for r in roads.values())==215
print("Verified landscape sources, materials, foliage and splines")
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

