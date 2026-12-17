"""Valley cast dressing and editor-only previews. Original actors, collision and anchors remain intact."""
import unreal as u,json
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
src=root/'Art/Parallel48/Cast'
assert (root/'Saved/Parallel48/BeforeLeha/Content/Station/Valley.umap').is_file()
db=json.loads((src/'Assets.json').read_text())
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
ed=u.get_editor_subsystem(u.UnrealEditorSubsystem)
assert not level.is_in_play_in_editor()
assert level.load_level('/Game/Station/Valley')
world=ed.get_editor_world()
assert world.get_path_name()=='/Game/Station/Valley.Valley'
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
assert u.StationMode.check_valley(False)
def load(k,t):
 obj=u.EditorAssetLibrary.load_asset(db[k][t][0]);assert obj;return obj
van=old['P48_Hero_MotorPool']
assert van.actor_has_tag('Parallel48Hero') and not van.get_actor_enable_collision()
v=van.static_mesh_component
v.modify();van.modify()
v.set_editor_property('override_materials',[])
v.set_static_mesh(load('Bukhanka','StaticMesh'))
van.set_actor_location_and_rotation(u.Vector(1700,2300,100),u.Rotator(yaw=-90),False,True)
body=old['Vehicles'].static_mesh_component
body.modify();body.set_visibility(False)
u.log('CAST old vehicles bounds '+str(body.get_owner().get_actor_bounds(False)))
for name,k in [('krest','Alexey_Medic'),('bato','Bato')]:
 a=old.get(name+' preview')
 if not a:continue
 assert a.get_editor_property('is_editor_only_actor')
 comp=a.get_editor_property('skeletal_mesh_component')
 comp.modify();comp.set_skeletal_mesh_asset(load(k,'SkeletalMesh'))
 comp.set_animation_mode(u.AnimationMode.ANIMATION_SINGLE_NODE)
 data=comp.get_editor_property('animation_data')
 data.set_editor_property('anim_to_play',load(k,'AnimSequence'))
 comp.set_editor_property('animation_data',data)
 comp.play_animation(load(k,'AnimSequence'),True)
 u.log('CAST preview '+name+' '+str(a.get_actor_location()))
u.log('CAST preview names '+str([k for k in old if 'preview' in k.lower()]))
assert u.StationMode.retire_valley_rocks(False)==0
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('CAST level saved')
