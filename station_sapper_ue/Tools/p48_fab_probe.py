"""Read-only mesh and anchor survey. Uses only UE editor APIs. Must run before density pass."""
import unreal as u
import json
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assert (root/'Station.uproject').is_file() and level.load_level('/Game/Station/Valley')
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
ifa=old['InstancedFoliageActor0']
lib=u.MaterialEditingLibrary
assets=u.EditorAssetLibrary
dest=root/'Saved/Parallel48/BeforeFab/Grove.json'
rec={}
def vec(t):return [round(float(c),4) for c in (t.x,t.y,t.z)]
for comp in ifa.get_components_by_class(u.InstancedStaticMeshComponent):
    mesh=comp.static_mesh
    if not mesh:continue
    name=mesh.get_name()
    if name not in ('Batch17','Batch16','Alder','Brush','Birch','Grass','Weeds'):continue
    rows=[]
    for i in range(comp.get_instance_count()):
        t=comp.get_instance_transform(i,True)
        v=t.rotation.rotator()
        rows.append(vec(t.translation)+[v.pitch,v.yaw,v.roll]+vec(t.scale3d))
    rec[name]=rows
    u.log('P48 Fab source '+name+' '+str(len(rows))+' '+str(rows[0]))
assert len(rec['Batch17'])==8994 and len(rec['Alder'])==100 and len(rec['Grass'])==4613
if not dest.exists():dest.write_text(json.dumps(rec,separators=(',',':')),encoding='utf-8')
u.log('P48 Fab anchors stored')
for key in ('/Game/Environment/Foliage/FT_Meadow_17','/Game/Environment/ValleyArt/Foliage/FT_P48_Alder'):
    ft=assets.load_asset(key)
    u.log('P48 Fab type '+str(ft.get_editor_property('mesh'))+' mats='+str(ft.get_editor_property('override_materials')))
for s in ('/Game/MSPresets/MS_Foliage_Material/GlobalFoliageActor/BP_GlobalFoliageActor_UE5',):
    if not assets.does_asset_exist(s):continue
    obj=u.get_default_object(assets.load_blueprint_class(s))
    u.log('P48 Fab fields '+str([k for k in dir(obj) if any(v in k.lower() for v in ['health','wind','season','variation','autumn'])]))
    for key in ('Wind Strength','Season Strength','Health','Season Saturation','Season Brightness','Season','Wind Speed','Season Color','Season Colour','Seasonal Strength'):
        try:u.log('P48 Fab BP '+key+' '+str(obj.get_editor_property(key)))
        except Exception:pass
for d in (root/'Content').glob('*Alder*'):
    for path in sorted(d.rglob('SM_*.uasset')):
        if 'SimpleWind' not in str(path):continue
        if not path.stem.endswith(('_01','_03','_05')):continue
        mesh=assets.load_asset('/Game/'+path.relative_to(root/'Content').with_suffix('').as_posix())
        bb=mesh.get_bounding_box()
        mats=[m.material_interface.get_name() for m in mesh.get_editor_property('static_materials')]
        u.log('P48 Fab tree '+mesh.get_name()+' '+str(vec(bb.min)+vec(bb.max))+' lod '+str(mesh.get_num_lods())+' '+str(mats))
        if mesh.get_name().endswith('Sapling_01'):
            m=mesh.get_material(0)
            u.log('P48 Fab tree vectors '+str([(str(n),str(lib.get_material_instance_vector_parameter_value(m,n))) for n in lib.get_vector_parameter_names(m)]))
            u.log('P48 Fab tree switches '+str([str(k) for k in lib.get_static_switch_parameter_names(m)]))
u.log('P48 Fab survey done')
