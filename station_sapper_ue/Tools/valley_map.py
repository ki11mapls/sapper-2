"""Offline conversion, never called at game or editor startup."""
from pathlib import Path
import sys, json
import unreal as u
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
sys.path.insert(0,str(root/"Tools"))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
assets=u.EditorAssetLibrary
path="/Game/Station/Valley"
backup="/Game/Archive/Valley_Static"
assert level.load_level(path)
scene=json.loads((root/"Content/Data/world.json").read_text())
files=json.loads((root/"Content/Data/assets.json").read_text())
def all_actors():return actors.get_all_level_actors()
assert not any(isinstance(a,u.Landscape) for a in all_actors()),"Preserving native Valley"
assert any(a.get_actor_label()=="Terrain" for a in all_actors())
if not assets.does_asset_exist(backup):
    assert u.EditorLoadingAndSavingUtils.save_map(editor.get_editor_world(),backup)
    assert level.load_level(path)
assert editor.get_editor_world().get_path_name().startswith(path+".")
import valley_material
for a in all_actors():
    name=a.get_actor_label()
    if name in ("Terrain","CollisionWatershed") or name.startswith("Vegetation"):
        assert actors.destroy_actor(a)
        continue
    a.modify()
    if name in ("Station","Cutaway","StationArt","Ruins"):folder="Environment/Buildings"
    elif name.startswith("Collision"):folder="Gameplay/Collision"
    elif name=="River":folder="Environment/Water"
    elif name=="Arrival":folder="Gameplay"
    elif name in ("Mist","Cloudbreak","Atmosphere","Grading","Skylight"):folder="Lighting"
    elif name.startswith(("Background","Terraces")):folder="Environment/Landscape"
    elif name=="Vehicles":folder="Environment/Props"
    else:continue
    a.set_folder_path(folder)
def prop(key):
    a=actors.spawn_actor_from_class(u.StaticMeshActor,u.Vector(),u.Rotator(yaw=90))
    a.static_mesh_component.set_static_mesh(assets.load_asset(files[key]["StaticMesh"][0]))
    a.set_actor_enable_collision(False)
    a.set_actor_label(key)
    a.set_editor_property("tags",[key])
    a.set_folder_path("Environment/Props")
for key in ["Boards","Roadster"]:prop(key)
u.log("VALLEY start import")
assert u.StationMode.build_valley()
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log("VALLEY saved native level")
