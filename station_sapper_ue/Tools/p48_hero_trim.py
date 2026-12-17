"""Valley-only second skin and forest cleanup, executed from p48_hero after the main staging pass."""
from pathlib import Path
import unreal as u,json,math
def trim(root,world,old,dest,save,get):
    a=u.EditorAssetLibrary
    lib=u.MaterialEditingLibrary
    shell=old['Station'].static_mesh_component
    shell.modify()
    # Mask the old tank skin, cage and roof within the joint yard model only.
    mpath=dest+'/M_ReplacedShell'
    if not a.does_asset_exist(mpath):
        mat=a.duplicate_asset('/Game/Environment/ValleyArt/FabPass/M_ServiceYard',mpath)
        mat.set_editor_property('blend_mode',u.BlendMode.BLEND_MASKED)
        node=lib.create_material_expression(mat,u.MaterialExpressionCustom,-420,820)
        w=u.CustomInput();w.set_editor_property('input_name','World')
        node.set_editor_property('inputs',[w])
        node.set_editor_property('output_type',u.CustomMaterialOutputType.CMOT_FLOAT1)
        node.set_editor_property('code','float d=min(distance(World.xy,float2(10700,16500)),distance(World.xy,float2(11300,14000)));return d<255.0 && World.z>3024. ? 0. : 1.;')
        pos=lib.create_material_expression(mat,u.MaterialExpressionWorldPosition,-920,830)
        assert lib.connect_material_expressions(pos,'',node,'World')
        assert lib.connect_material_property(node,'',u.MaterialProperty.MP_OPACITY_MASK)
        lib.recompile_material(mat);save(mat)
    mat=get(mpath)
    for i,base in [(8,'Tank'),(9,'Steel'),(13,'Oxide'),(14,'Tank')]:
        path=dest+'/MI_Extract_'+base
        mi=get(path) if a.does_asset_exist(path) else a.duplicate_asset('/Game/Environment/ValleyArt/FabPass/MI_Yard_'+base,path)
        lib.set_material_instance_parent(mi,mat)
        lib.update_material_instance(mi)
        save(mi)
        shell.set_material(i,mi)
    # Keep mature conifers in the distance. Replace foreground proxies by alders at the same roots.
    ifa=old['InstancedFoliageActor0']
    ft=get('/Game/Environment/Foliage/FT_Fir_16')
    pine,=[c for c in ifa.get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh and c.static_mesh.get_name()=='Batch16']
    groups={'Fir':[],'Alder':[]}
    repl=dest+'/FT_H_Glade'
    if pine.get_instance_count()>=1674:
        alder=get(repl) if a.does_asset_exist(repl) else a.duplicate_asset('/Game/Environment/ValleyArt/FabPass/FT_Fab_AlderB',repl)
        save(alder)
        paths=json.loads((root/'TerrainSource/routes.json').read_text())
        lut=[p for k,v in paths.items() if k in ('ascent','old','rim','drive') for p in v]
        for j in range(pine.get_instance_count()):
            t=pine.get_instance_transform(j,True)
            pos=t.translation
            if (1500<pos.x<11150 and 1800<pos.y<14800 and any((pos.x-x)**2+(pos.y-y)**2 < (w+430)**2 for x,y,z,w in lut)):
                groups['Alder'].append(t)
            else:groups['Fir'].append(t)
        assert len(groups['Fir'])>=1300
        ifa.modify()
        u.InstancedFoliageActor.remove_all_instances(world,ft)
        u.InstancedFoliageActor.add_instances_and_wait(world,ft,groups['Fir'])
        if groups['Alder']:u.InstancedFoliageActor.add_instances_and_wait(world,alder,groups['Alder'])
        u.log('P48 swapped close fir '+str(len(groups['Alder'])))
    u.log('P48 replaced old steel under new tanks')
