"""Validate previous motor pool retirement and keep its collision. Only update Bukhanka's own material."""
import unreal as u,json
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
ed=u.get_editor_subsystem(u.UnrealEditorSubsystem)
assets=u.EditorAssetLibrary
assert (root/'Saved/Parallel48/BeforeLeha/Content/Station/Valley.umap').is_file()
assert not level.is_in_play_in_editor()
assert level.load_level('/Game/Station/Valley')
world=ed.get_editor_world()
assert world.get_path_name()=='/Game/Station/Valley.Valley'
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
src=root/'Art/Parallel48/Cast'
d='/Game/Station/Cast/ArtKeep'
if not assets.does_directory_exist(d):
 t=u.AssetImportTask();t.filename=str(src/'ArtKeep.glb')
 t.destination_path=d;t.automated=True;t.save=True
 u.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
mesh,=[assets.load_asset(k) for k in assets.list_assets(d,True,False) if 'StaticMeshes' in k]
mapped=json.loads((src/'Slots.json').read_text())
a=old['StationArt'];c=a.static_mesh_component
slot='material_slot_name'
ref={str(s.get_editor_property(slot)):c.get_material(j) for j,s in enumerate(c.static_mesh.get_editor_property('static_materials'))}
items=list(mesh.get_editor_property('static_materials'))
u.log('CAST before '+str(list(ref)))
u.log('CAST keep '+str([str(s.get_editor_property(slot)) for s in items]))
assert len(items)==17
for j,s in enumerate(items):
 key=mapped[str(s.get_editor_property(slot))]
 assert ref[key]
 s.set_editor_property('material_interface',ref[key])
opts=mesh.get_editor_property('nanite_settings')
opts.set_editor_property('enabled',False)
mesh.set_editor_property('nanite_settings',opts)
mesh.set_editor_property('static_materials',items)
assert assets.save_loaded_asset(mesh,False)
label='P48_Cast_Retained'
b=old.get(label)
if not b:
 b=actors.spawn_actor_from_class(u.StaticMeshActor,a.get_actor_location(),a.get_actor_rotation())
 b.set_actor_label(label);b.set_folder_path('Environment/Parallel48/Hero/Start')
b.modify()
b.set_actor_transform(a.get_actor_transform(),False,True)
b.static_mesh_component.modify();b.static_mesh_component.set_static_mesh(mesh)
b.static_mesh_component.set_collision_profile_name('NoCollision')
b.set_actor_enable_collision(False)
a.modify();c.modify()
a.set_actor_hidden_in_game(True);c.set_visibility(False)
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('CAST shell saved '+str(mesh.get_num_triangles(0)))
