import unreal as u
from pathlib import Path
import json
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
files=json.loads((root/"Content/Data/assets.json").read_text())
editor=u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
assets=u.EditorAssetLibrary
for key,group in files.items():
    if "StaticMesh" not in group: continue
    mesh=assets.load_asset(group["StaticMesh"][0])
    settings=mesh.get_editor_property("nanite_settings")
    if settings.get_editor_property("enabled"):
        settings.set_editor_property("enabled",False)
        mesh.set_editor_property("nanite_settings",settings)
        assets.save_loaded_asset(mesh,False)
        u.log("CLASSIC "+key)
    u.SystemLibrary.collect_garbage()
u.log("MESH_COMPLETE")
