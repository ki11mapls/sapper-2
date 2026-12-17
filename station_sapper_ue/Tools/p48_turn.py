"""Reopen the normal orthographic view of the bend. Retain all other transforms in Valley."""
import unreal as u
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
ed=u.get_editor_subsystem(u.UnrealEditorSubsystem)
aa=u.EditorAssetLibrary
assert (root/'Saved/Parallel48/BeforeTurn.umap').is_file()
assert not level.is_in_play_in_editor()
assert level.load_level('/Game/Station/Valley')
world=ed.get_editor_world()
assert world.get_path_name()=='/Game/Station/Valley.Valley'
ifa,=[a for a in actors.get_all_level_actors() if a.get_actor_label()=='InstancedFoliageActor0']
ft=aa.load_asset('/Game/Environment/ValleyArt/Foliage/FT_P48_Birch')
young=aa.load_asset('/Game/Environment/ValleyArt/Hero/FT_H_Young')
tree,=[c for c in ifa.get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh==ft.get_editor_property('mesh')]
keep=[];repl=[]
for j in range(tree.get_instance_count()):
 t=tree.get_instance_transform(j,True)
 p=t.translation
 small=next((sc for x,y,sc in [(3435,4750,.76),(3188,5105,.93)] if abs(p.x-x)<2 and abs(p.y-y)<2),None)
 if small:
  repl.append(u.Transform(location=p-u.Vector(0,0,3),rotation=t.rotation.rotator(),scale=u.Vector(small,small,small)))
 else:keep.append(t)
assert len(repl)==2 and len(keep)>150,(len(keep),len(repl))
ifa.modify()
u.InstancedFoliageActor.remove_all_instances(world,ft)
u.InstancedFoliageActor.add_instances_and_wait(world,ft,keep)
u.InstancedFoliageActor.add_instances_and_wait(world,young,repl)
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
bike=old['Roadster']
assert not bike.get_actor_enable_collision() and bike.static_mesh_component.static_mesh.get_name()=='Roadster'
u.log('CAST bicycle '+str(bike.get_actor_bounds(False)))
bike.modify()
bike.add_actor_world_offset(u.Vector(-37,0,0),False,True)
preview=old.get('Operator preview')
if preview and preview.get_editor_property('is_editor_only_actor'):
 parent=preview.get_attach_parent_actor()
 pos=parent.get_actor_location() if parent else u.Vector(9593,14414,3057)
 assert abs(pos.x-9593)<60
 if 'P48 Watchman preview' not in old:
  npc=actors.spawn_actor_from_class(u.SkeletalMeshActor,pos-u.Vector(5,0,0),u.Rotator(yaw=-90))
  npc.set_actor_label('P48 Watchman preview')
  npc.set_actor_enable_collision(False)
  npc.set_editor_property('is_editor_only_actor',True)
  npc.set_actor_hidden_in_game(True)
  npc.set_folder_path('Environment/Parallel48/Hero/Station')
  comp=npc.get_editor_property('skeletal_mesh_component')
  path='/Game/Station/Cast/Watchman/Watchman/SkeletalMeshes/Watchman'
  comp.set_skeletal_mesh_asset(aa.load_asset(path))
  comp.set_animation_mode(u.AnimationMode.ANIMATION_SINGLE_NODE)
  data=comp.get_editor_property('animation_data')
  data.set_editor_property('anim_to_play',aa.load_asset(path+'_Anim'))
  comp.set_editor_property('animation_data',data)
  comp.play_animation(aa.load_asset(path+'_Anim'),True)
  if parent:
   rule=u.AttachmentRule.KEEP_WORLD
   npc.attach_to_actor(parent,'',rule,rule,rule,False)
  preview.static_mesh_component.modify();preview.static_mesh_component.set_visibility(False)
assert u.StationMode.retire_valley_rocks(False)==0
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('CAST birch saved '+str((len(keep),len(repl))))
