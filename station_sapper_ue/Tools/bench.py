from pathlib import Path
import sys, json
import unreal as u
root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
sys.path.insert(0,str(root/"Tools"))
import import_assets as bridge
bridge.manifest.update(json.loads((root/"Content/Data/assets.json").read_text()))
for name in ["BenchLegs","BenchCoat","BenchHead","BenchSleeve","BenchArm"]:
    bridge.bring(bridge.src/(name+".glb"),name)
    mesh=bridge.assets.load_asset(bridge.manifest[name]["StaticMesh"][0])
    options=mesh.get_editor_property("nanite_settings")
    options.set_editor_property("enabled",False)
    mesh.set_editor_property("nanite_settings",options)
    bridge.assets.save_loaded_asset(mesh,False)
u.log("BENCH_READY")
