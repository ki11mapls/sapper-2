import json
from pathlib import Path
import unreal as u

root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
src = root / "Saved/Scene"
data = json.loads((src/"world.json").read_text(encoding="utf8"))
base = "/Game/Station/"
assets = u.EditorAssetLibrary
registry = u.AssetToolsHelpers.get_asset_tools()
manifest = {}

def bring(file, key):
    dest = base + key
    existing = assets.list_assets(dest, True, False) if assets.does_directory_exist(dest) else []
    if not existing:
        task = u.AssetImportTask()
        task.filename = str(file)
        task.destination_path = dest
        task.automated = True
        task.save = True
        registry.import_asset_tasks([task])
        existing = assets.list_assets(dest, True, False)
    paths = {}
    for path in existing:
        obj = assets.load_asset(path)
        if obj:
            kind = obj.get_class().get_name()
            paths.setdefault(kind, []).append(path)
            if kind == "StaticMesh":
                b = obj.get_bounds()
                u.log(f"EXTENT {key} {b.origin} {b.box_extent}")
    u.log(f"BRIDGE {key} {list(paths)}")
    if not paths:
        raise RuntimeError(f"No import for {file}")
    manifest[key] = paths
    (root/"Content/Data/assets.json").write_text(json.dumps(manifest, indent=2))
    u.SystemLibrary.collect_garbage()

if __name__=="__main__":
    for key in dict.fromkeys(["Terrain","Sapper"] + data["groups"]):
        bring(src/(key+".glb"), key)
    original = root.parent/"station_sapper"
    for wav in sorted((original/"audio/clips").glob("*.wav")):
        bring(wav,"Audio/"+wav.stem)
    for name in ["grass_BaseColor.jpg","path_BaseColor.jpg","slate_BaseColor.jpg","floor_BaseColor.jpg","road_Albedo.png"]:
        bring(original/"megascans"/name,"Ground/"+Path(name).stem)
    u.log("IMPORT_COMPLETE")
