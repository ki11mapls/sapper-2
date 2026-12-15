import unreal as u
from pathlib import Path
import json
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
files=json.loads((root/"Content/Data/assets.json").read_text())
assets=u.EditorAssetLibrary
lib=u.MaterialEditingLibrary
for key,group in files.items():
    if not key.startswith("Batch"): continue
    for path in group.get("MaterialInstanceConstant",[]):
        mi=assets.load_asset(path)
        parent=mi.get_editor_property("parent")
        chain=[]
        while isinstance(parent,u.MaterialInstanceConstant):
            chain.append(parent)
            parent=parent.get_editor_property("parent")
        dest="/Game/Station/Surfaces/"+parent.get_name()
        master=assets.load_asset(dest) if assets.does_asset_exist(dest) else assets.duplicate_asset(parent.get_path_name(),dest)
        master.set_editor_property("used_with_instanced_static_meshes",True)
        assets.save_loaded_asset(master,False)
        for link in reversed(chain):
            dest="/Game/Station/Surfaces/"+link.get_name()
            copy=assets.load_asset(dest) if assets.does_asset_exist(dest) else assets.duplicate_asset(link.get_path_name(),dest)
            lib.set_material_instance_parent(copy,master)
            assets.save_loaded_asset(copy,False)
            master=copy
        lib.set_material_instance_parent(mi,master)
        assets.save_loaded_asset(mi,False)
        u.log("INSTANCE "+mi.get_name())
u.log("INSTANCES_COMPLETE")
