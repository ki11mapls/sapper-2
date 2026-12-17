from pathlib import Path
import json
import unreal as u

root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
data = root/"Content/Data"
scene = json.loads((data/"world.json").read_text())
files = json.loads((data/"assets.json").read_text())
level = u.get_editor_subsystem(u.LevelEditorSubsystem)
actors = u.get_editor_subsystem(u.EditorActorSubsystem)
assets = u.EditorAssetLibrary
dest = "/Game/Station/Valley"
if assets.does_asset_exist(dest):
    assert level.load_level(dest)
    if any(a.get_actor_label()=="Terrain" or isinstance(a,u.Landscape) for a in actors.get_all_level_actors()):
        raise RuntimeError("Valley exists. Preserve manual edits before regenerating.")
else:
    assert level.new_level(dest)
if not assets.does_asset_exist("/Game/Station/BP_Walker"):
    factory=u.BlueprintFactory()
    factory.set_editor_property("parent_class",u.StationWalker)
    bp=u.AssetToolsHelpers.get_asset_tools().create_asset("BP_Walker","/Game/Station",u.Blueprint,factory)
    assets.save_loaded_asset(bp)

def spawn(cls, name, pos=(0,0,0), yaw=0, pitch=0):
    a = actors.spawn_actor_from_class(cls, u.Vector(*pos), u.Rotator(roll=0,pitch=pitch,yaw=yaw))
    a.set_actor_label(name)
    a.set_editor_property("tags",[name])
    return a

for key in scene["groups"]:
    if key.startswith(("Batch","Kit","Sapper")) or key=="CollisionOutcrops":
        continue
    model=files[key]["StaticMesh"][0]
    decor={"Background0":"WoodWest","Background1":"WoodEast","Background2":"WoodFar","Terraces":"TankBase","Ruins":"Brickworks"}
    if key in decor:
        model=json.loads((data/"slice_assets.json").read_text())[decor[key]]
    mesh = assets.load_asset(model)
    actor = spawn(u.StaticMeshActor,key,yaw=90)
    comp = actor.static_mesh_component
    comp.set_static_mesh(mesh)
    if key.startswith("Collision"):
        body = mesh.get_editor_property("body_setup")
        body.set_editor_property("collision_trace_flag",u.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
        assets.save_loaded_asset(mesh,False)
        comp.set_collision_profile_name("BlockAll")
        comp.set_visibility(False)
        comp.set_hidden_in_game(True)
        comp.set_cast_shadow(False)
        actor.set_folder_path("Physics")
    else:
        actor.set_actor_enable_collision(False)
        comp.set_collision_profile_name("NoCollision")
        actor.set_folder_path("Landscape" if key!="Station" else "Station")
    u.log("PLACED "+key)
pos = scene["markers"]["MARKER_PLAYER_SPAWN"]
spawn(u.PlayerStart,"Arrival",(pos[0],pos[1],pos[2]+100),55)
sun = spawn(u.DirectionalLight,"Cloudbreak",(2000,3100,3800),125,-42)
light = sun.get_component_by_class(u.DirectionalLightComponent)
light.set_mobility(u.ComponentMobility.MOVABLE)
light.set_intensity(3.2)
light.set_editor_property("atmosphere_sun_light",True)
light.set_editor_property("light_source_angle",5)
light.set_editor_property("contact_shadow_length",0.08)
spawn(u.SkyAtmosphere,"Atmosphere")
sky = spawn(u.SkyLight,"Skylight",(2200,3200,3500)).get_component_by_class(u.SkyLightComponent)
sky.set_mobility(u.ComponentMobility.MOVABLE)
sky.set_editor_property("real_time_capture",True)
sky.set_intensity(1.3)
fog = spawn(u.ExponentialHeightFog,"Mist",(2000,3000,1200)).get_component_by_class(u.ExponentialHeightFogComponent)
fog.set_editor_property("enable_volumetric_fog",True)
fog.set_editor_property("fog_density",0.018)
pp = spawn(u.PostProcessVolume,"Grading")
pp.set_editor_property("unbound",True)
settings=pp.get_editor_property("settings")
for key,value in dict(bloom_intensity=0.1,motion_blur_amount=0.0,color_saturation=u.Vector4(1,1,1,.84),auto_exposure_bias=0.0).items():
    settings.set_editor_property("override_"+key,True)
    settings.set_editor_property(key,value)
pp.set_editor_property("settings",settings)
assert level.save_current_level()
u.log("LEVEL_COMPLETE")
