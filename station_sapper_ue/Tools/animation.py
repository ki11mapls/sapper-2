import unreal as u
from pathlib import Path
import json
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
files=json.loads((root/"Content/Data/assets.json").read_text())
assets=u.EditorAssetLibrary
dest="/Game/Station/ABP_Sapper"
if not assets.does_asset_exist(dest):
    factory=u.AnimBlueprintFactory()
    factory.set_editor_property("target_skeleton",assets.load_asset(files["Sapper"]["Skeleton"][0]))
    graph=u.AssetToolsHelpers.get_asset_tools().create_asset("ABP_Sapper","/Game/Station",u.AnimBlueprint,factory)
else:
    graph=assets.load_asset(dest)
assert u.StationMode.setup_locomotion(graph)
assert assets.save_loaded_asset(graph,False)
u.log("ANIMATION_COMPLETE")
