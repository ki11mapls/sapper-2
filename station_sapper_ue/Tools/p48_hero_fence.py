"""Run as an editor script in the open Station / Valley session after the Fab High import."""
import unreal as u
from pathlib import Path
w=u.get_editor_subsystem(u.UnrealEditorSubsystem).get_editor_world()
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assets=u.EditorAssetLibrary
assert (root/'Saved/Parallel48/HeroAfterC/Valley.umap').is_file()
assert w.get_path_name()=='/Game/Station/Valley.Valley' and not level.is_in_play_in_editor()
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
src='/Game/Fab/Megascans/3D/Modular_Wooden_Fence_xfrobaziy/High/xfrobaziy_tier_1/StaticMeshes/xfrobaziy_LOD0_TIER1_00'
section=assets.load_asset(src+'0')
post=assets.load_asset(src+'1')
assert section and post
V=u.Vector
def fab(label,mesh,at,orientation,scale):
    label='P48_High_'+label
    a=old.get(label)
    if a:assert a.actor_has_tag('Parallel48Fence')
    else:
        a=actors.spawn_actor_from_class(u.StaticMeshActor,at,orientation)
        a.set_actor_label(label)
    a.modify()
    a.set_folder_path('Environment/Parallel48/Hero/Route')
    a.set_editor_property('tags',['Parallel48Fence'])
    a.set_actor_location_and_rotation(at,orientation,False,True)
    a.set_actor_scale3d(V(*scale))
    c=a.static_mesh_component
    c.modify()
    c.set_static_mesh(mesh)
    c.set_collision_profile_name('NoCollision')
    a.set_actor_enable_collision(False)
    assert c.static_mesh==mesh and not a.get_actor_enable_collision()
for i,side in enumerate(('GateL0','GateL1','GateR0','GateR1')):
    gate=old['P48_'+side]
    assert gate.get_actor_enable_collision() and not gate.static_mesh_component.is_visible()
    skin=old['P48_Hero_'+side].static_mesh_component
    assert skin.static_mesh.get_name()=='Paling'+str(i)
    skin.modify();skin.set_visibility(False)
    p=gate.get_actor_location()
    rot=gate.get_actor_rotation()
    axis=gate.get_actor_forward_vector()
    for j in range(2):
        at=p+axis*(-164.5+j*164.5)+V(0,0,1.3)
        fab(side+'_'+str(j),section,at,rot,(1.026,1.0,[.96,1,.985,.94][(i+j)%4]))
    # Posts are separate pieces in the Megascans set.
    for j in ([0,1,2] if i in (0,2) else [0,1] if i==1 else [1,2]):
        fab(side+'_Post'+str(j),post,p+axis*(164.5*(j-1)),rot,(1.04,1.04,1.085))
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('P48 high fence staged and saved')
