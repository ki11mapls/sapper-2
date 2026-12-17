"""Station only. Run after the Blender exports. Without -P48Import, one small trial."""
from pathlib import Path
import unreal as u
import json,struct
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
assert (root/'Station.uproject').is_file()
dest='/Game/Environment/ValleyArt'
a=u.EditorAssetLibrary
registry=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
def finish(label,wind):
    path=dest+'/Finishes/'+label
    if a.does_asset_exist(path):return a.load_asset(path)
    m=a.duplicate_asset('/Game/Station/Finale/M_Workshop',path)
    m.set_editor_property('used_with_instanced_static_meshes',True)
    if wind:
        node=lib.create_material_expression(m,u.MaterialExpressionCustom,-380,1080)
        pins=[]
        for i,(name,cls) in enumerate([('P',u.MaterialExpressionWorldPosition),('Clock',u.MaterialExpressionTime)]):
            p=u.CustomInput();p.set_editor_property('input_name',name);pins.append(p)
        node.set_editor_property('inputs',pins)
        node.set_editor_property('code','float w=sin(P.x*.007+P.y*.003+Clock*1.72)+.42*sin(P.y*.012-Clock*2.35);return float3(.82,.43,.06)*w;')
        node.set_editor_property('output_type',u.CustomMaterialOutputType.CMOT_FLOAT3)
        for i,(name,cls) in enumerate([('P',u.MaterialExpressionWorldPosition),('Clock',u.MaterialExpressionTime)]):
            assert lib.connect_material_expressions(lib.create_material_expression(m,cls,-810,1080+i*210),'',node,name)
        assert lib.connect_material_property(node,'',u.MaterialProperty.MP_WORLD_POSITION_OFFSET)
    lib.recompile_material(m)
    assert a.save_loaded_asset(m,False)
    return m
master=finish('M_Weathered',False)
wind=finish('M_Breeze',True)
data=root/'Content/Data/slice_assets.json'
index=json.loads(data.read_text())
sources=sorted((root/'Art/Parallel48/Props').glob('*.glb'))
if '-P48Perimeter' in u.SystemLibrary.get_command_line(): sources=[p for p in sources if p.stem in ('WoodWest','WoodEast','WoodFar','TankBase','Brickworks','ShiftLog')]
elif '-P48Facade' in u.SystemLibrary.get_command_line(): sources=[p for p in sources if p.stem in ('RainLine','Pallet')]
elif '-P48Fringe' in u.SystemLibrary.get_command_line(): sources=[p for p in sources if p.stem in ('ForestBelt','Gutter','WireSpans')]
elif '-P48Import' not in u.SystemLibrary.get_command_line(): sources=[next(p for p in sources if p.stem=='ChipA')]
for p in sources:
    folder=dest+'/Models/'+p.stem
    if not a.does_directory_exist(folder):
        task=u.AssetImportTask()
        task.filename=str(p)
        task.destination_path=folder
        task.automated=True
        task.save=True
        registry.import_asset_tasks([task])
    mesh,=[m for m in (a.load_asset(k) for k in a.list_assets(folder,True,False)) if isinstance(m,u.StaticMesh)]
    with p.open('rb') as f:
        n=struct.unpack('<4s4I',f.read(20))[3]
        config=json.loads(f.read(n))
    palette={m['name']:m['pbrMetallicRoughness'] for m in config['materials']}
    slots=mesh.get_editor_property('static_materials')
    for i,s in enumerate(slots):
        key=str(s.get_editor_property('material_slot_name'))
        values=palette[key]
        name='MI_'+key
        path=dest+'/Finishes/'+name
        if not a.does_asset_exist(path):
            mi=registry.create_asset(name,dest+'/Finishes',u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew())
            lib.set_material_instance_parent(mi,master)
            lib.set_material_instance_vector_parameter_value(mi,'Enamel',u.LinearColor(*values['baseColorFactor']))
            for k,v in dict(Age=.32 if 'Fence' in key else .04,Finish=values.get('roughnessFactor',1),Metal=values.get('metallicFactor',1)).items():
                lib.set_material_instance_scalar_parameter_value(mi,k,v)
            lib.update_material_instance(mi)
            assert a.save_loaded_asset(mi,False)
        mi=a.load_asset(path)
        lib.set_material_instance_parent(mi,wind if key in ['P48_Straw','P48_Stem','P48_Sedge'] else master)
        lib.update_material_instance(mi)
        assert a.save_loaded_asset(mi,False)
        mesh.set_material(i,mi)
        assert mesh.get_material(i)==mi
    opts=mesh.get_editor_property('nanite_settings')
    opts.set_editor_property('enabled',False)
    mesh.set_editor_property('nanite_settings',opts)
    mesh.modify()
    assert a.save_loaded_asset(mesh,False)
    index[p.stem]=mesh.get_path_name()
    u.log('P48 mesh '+p.stem+' '+str(mesh.get_bounds().box_extent)+' slots='+str(len(slots)))
assert all(a.does_asset_exist(p) for p in index.values())
data.write_text(json.dumps(index,indent=2,sort_keys=True)+'\n')
u.log('P48 imported '+str(len(sources)))
