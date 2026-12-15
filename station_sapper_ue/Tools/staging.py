from pathlib import Path
import sys
import unreal as u
import json
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
sys.path.insert(0,str(root/"Tools"))
import import_assets as bridge
bridge.manifest.update(json.loads((root/"Content/Data/assets.json").read_text()))
for key in ["OperatorSeat","Boards","Roadster"]:
    bridge.bring(bridge.src/(key+".glb"),key)
    mesh=bridge.assets.load_asset(bridge.manifest[key]["StaticMesh"][0])
    options=mesh.get_editor_property("nanite_settings")
    options.set_editor_property("enabled",False)
    mesh.set_editor_property("nanite_settings",options)
    bridge.assets.save_loaded_asset(mesh,False)
for key in ["wind","reeds","river","drone","metal","laughter","cough"]:
    bridge.bring(bridge.src/(key+".wav"),"Audio/"+key)
    wave=bridge.assets.load_asset(bridge.manifest["Audio/"+key]["SoundWave"][0])
    wave.set_editor_property("looping",key in ("wind","reeds","river","drone"))
    bridge.assets.save_loaded_asset(wave,False)
u.log("STAGING_COMPLETE")
