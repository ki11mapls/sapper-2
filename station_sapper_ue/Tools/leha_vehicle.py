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
m=assets.load_asset('/Game/Station/Cast/Bukhanka/M_Bukhanka')
m.set_editor_property('used_with_nanite',True)
u.MaterialEditingLibrary.recompile_material(m)
assert assets.save_loaded_asset(m,False)
for label,a in old.items():
 if not isinstance(a,u.StaticMeshActor):continue
 c=a.static_mesh_component
 if not c.static_mesh:continue
 p,b=a.get_actor_bounds(False)
 if abs(p.x-1700)>b.x+170 or abs(p.y-2300)>b.y+260 or abs(p.z-190)>b.z+140:continue
 u.log('CAST near '+str((label,c.static_mesh.get_name(),c.is_visible(),round(p.x),round(p.y),round(p.z),round(b.x),round(b.y),round(b.z))))
for a in actors.get_all_level_actors():
 for m0 in a.get_components_by_class(u.StaticMeshComponent):
  if not m0.static_mesh:continue
  if m0.static_mesh.get_name() in ('Vehicles','DepotVan','Bukhanka'):
   u.log('CAST component '+str((a.get_actor_label(),m0.static_mesh.get_name(),m0.is_visible(),m0.get_path_name())))
body=old['Vehicles']
c=body.static_mesh_component
assert c.static_mesh.get_name()=='Vehicles'
body.modify();c.modify()
body.set_actor_hidden_in_game(True)
c.set_visibility(False)
zero=assets.load_asset('/Game/Environment/ValleyArt/Hero/M_RetiredSection')
assert zero
for i in range(c.get_num_materials()):c.set_material(i,zero)
van=old['P48_Hero_MotorPool']
assert van.static_mesh_component.static_mesh.get_name()=='Bukhanka'
assert not van.get_actor_enable_collision()
van.static_mesh_component.modify()
van.static_mesh_component.set_material(0,m)
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('CAST motor saved')
