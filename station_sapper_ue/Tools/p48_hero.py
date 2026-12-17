"""Run in the project editor with -ExecutePythonScript. Only own imports or explicit Valley overrides."""
from pathlib import Path
import unreal as u,json,sys,math,random
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
sys.path.insert(0,str(root/'Tools'))
assert (root/'Station.uproject').is_file() and (root/'Saved/Parallel48/BeforeHero/Content/Station/Valley.umap').is_file()
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assets=u.EditorAssetLibrary
tools=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
V=u.Vector
R=u.Rotator
path='/Game/Station/Valley'
cmd=u.SystemLibrary.get_command_line()
assert not level.is_in_play_in_editor()
dest='/Game/Environment/ValleyArt/Hero'
src=root/'Art/Parallel48/Hero'
def task(p,to):
    t=u.AssetImportTask()
    t.filename=str(p)
    t.destination_path=to
    t.automated=True
    t.save=True
    tools.import_asset_tasks([t])
    return list(t.imported_object_paths)
def get(k):
    x=assets.load_asset(k)
    assert x,k
    return x
def save(o):
    assert assets.save_loaded_asset(o,False),o.get_path_name()
def media():
    f=dest+'/Interface'
    p=root/'References/01_key_art.png'
    for file in (p,src/'Steam.wav'):
        if not assets.does_asset_exist(f+'/'+file.stem):
            u.log('P48 imported '+str(task(file,f)))
    art=get(f+'/01_key_art')
    art.set_editor_property('srgb',True)
    art.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_EDITOR_ICON)
    art.set_editor_property('mip_gen_settings',u.TextureMipGenSettings.TMGS_NO_MIPMAPS)
    art.set_editor_property('never_stream',True)
    art.set_editor_property('lod_group',u.TextureGroup.TEXTUREGROUP_UI)
    save(art)
    u.log('P48 assets '+art.get_path_name()+' '+get(f+'/Steam').get_path_name())
if '-HeroPolish' in cmd:
    import p48_hero_finish
    palette=p48_hero_finish.finish(root)
    for path0 in (dest+'/M_Works','/Game/Environment/ValleyArt/FabPass/M_ServiceYard'):
        m=get(path0)
        m.set_editor_property('used_with_nanite',True)
        lib.recompile_material(m);save(m)
    manifest=json.loads((src/'Parts.json').read_text())
    d=dest+'/Parts/Feeder'
    if not assets.does_directory_exist(d):task(src/'Feeder.glb',d)
    mesh,=[x for x in map(get,[p for p in assets.list_assets(d,True,False) if 'StaticMeshes' in p]) if isinstance(x,u.StaticMesh)]
    slots=list(mesh.get_editor_property('static_materials'))
    for s in slots:
        s.set_editor_property('material_interface',palette[str(s.get_editor_property('material_slot_name'))])
    mesh.set_editor_property('static_materials',slots)
    save(mesh)
    manifest['Feeder']=mesh.get_path_name()
    (src/'Parts.json').write_text(json.dumps(manifest,indent=2))
if '-HeroImport' in cmd:
    import p48_hero_finish
    palette=p48_hero_finish.finish(root)
    manifest={}
    for file in sorted(src.glob('*.glb')):
        d=dest+'/Parts/'+file.stem
        if not assets.does_directory_exist(d):task(file,d)
        candidates=[k for k in assets.list_assets(d,True,False) if 'StaticMeshes' in k]
        mesh,=[x for x in map(get,candidates) if isinstance(x,u.StaticMesh)]
        for i,s in enumerate(mesh.get_editor_property('static_materials')):
            key=str(s.get_editor_property('material_slot_name'))
            mesh.set_material(i,palette[key])
        mesh.modify()
        save(mesh)
        manifest[file.stem]=mesh.get_path_name()
        u.log('P48 hero '+file.stem+' '+str(mesh.get_num_triangles(0))+' '+str(mesh.get_bounds().box_extent))
    (src/'Parts.json').write_text(json.dumps(manifest,indent=2))
if '-HeroMedia' in cmd:media()
if '-HeroStage' in cmd or '-HeroProbe' in cmd or '-HeroTrim' in cmd or '-HeroBoards' in cmd:
    assert level.load_level(path)
    world=editor.get_editor_world()
    assert world.get_path_name()==path+'.Valley' and not level.is_in_play_in_editor()
    old={a.get_actor_label():a for a in actors.get_all_level_actors()}
    assert u.StationMode.retire_valley_rocks(False)==0
    assert u.StationMode.check_valley(False)
    def ground(x,y):
        t=u.SystemLibrary.line_trace_single(world,V(x,y,5900),V(x,y,-1500),u.TraceTypeQuery.ECC_VISIBILITY,False,[],u.DrawDebugTrace.NONE,True)
        if not t:return None
        h=t.to_tuple()
        if not h[9] or h[9].get_actor_label()!='Valley Landscape' or h[4].z<10 or h[7].z<.64:return None
        return h[4].z
    if '-HeroProbe' in cmd:
        u.log('P48 poles '+str([(k,a.get_actor_rotation().yaw) for k,a in old.items() if a.actor_has_tag('Pole')]))
        u.log('P48 isms '+str([(c.static_mesh.get_name(),c.get_instance_count()) for c in old['InstancedFoliageActor0'].get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh]))
        u.log('P48 grid '+str([(x,y,round(ground(x,y) or 0)) for x in (8600,9750,10800,12500,13100) for y in (11900,14000,16000,17700,18300,19000)]))
        u.log('P48 ruins '+str([x.get_name() for x in old['Ruins'].static_mesh_component.get_materials()]))
        u.log('P48 land '+str(old['Valley Landscape'].get_editor_property('landscape_material')))
        u.log('P48 backgrounds '+str([(k,a.static_mesh_component.static_mesh.get_name()) for k,a in old.items() if k.startswith('Background')]))
        u.log('P48 probe ok')
if '-HeroStage' in cmd:
    parts=json.loads((src/'Parts.json').read_text())
    def place(label,key,p,rot=90,scale=1,group='Station',shell=False,tag=None):
        label='P48_Hero_'+label
        obj=old.get(label)
        model=get(parts.get(key,key))
        ori=R(yaw=rot) if isinstance(rot,(int,float)) else rot
        if not obj:
            obj=actors.spawn_actor_from_class(u.StaticMeshActor,V(*p),ori)
            obj.set_actor_label(label)
        else:assert obj.actor_has_tag('Parallel48Hero')
        obj.modify()
        obj.set_folder_path('Environment/Parallel48/Hero/'+group)
        obj.set_editor_property('tags',['Parallel48Hero']+(['HallLayer'] if shell else [])+([tag] if tag else []))
        obj.set_actor_location_and_rotation(V(*p),ori,False,True)
        obj.set_actor_scale3d(V(scale,scale,scale) if isinstance(scale,(float,int)) else V(*scale))
        c=obj.static_mesh_component
        c.modify()
        c.set_static_mesh(model)
        c.set_collision_profile_name('NoCollision')
        obj.set_actor_enable_collision(False)
        assert not obj.get_actor_enable_collision()
        return obj
    def retire(a):
        c=a.static_mesh_component
        c.modify()
        c.set_visibility(False)
    place('WestElevation','HallRevetment',(10400,15300,3006),shell=True)
    for k,a in old.items():
        if k.startswith('P48Fab_Handrail') or k=='P48_Gutter':
            a.modify()
            a.set_editor_property('tags',list(a.get_editor_property('tags'))+([] if a.actor_has_tag('HallLayer') else ['HallLayer']))
            if k.startswith('P48Fab_Handrail'):retire(a)
    for i,(x,y) in enumerate([(10700,16500),(11300,14000)],1):
        place('Reservoir'+str(i),'Filter'+str(i),(x,y,3006))
    # Fab maintenance workshop placed beyond the locked rear perimeter. Leave the existing playable hall intact.
    place('Workshop','/Game/IBuilding_49/Mesh/M_IBuilding49',(13284,15395,2970),90,.81)
    place('MotorPool','DepotVan',(1700,2300,100),group='Start')
    for j,key in enumerate(['GateL0','GateL1','GateR0','GateR1']):
        a=old['P48_'+key]
        assert a.get_actor_enable_collision()
        retire(a)
        pos=a.get_actor_location()
        place(key,'Paling'+str(j),(pos.x,pos.y,pos.z),a.get_actor_rotation(),group='Route')
        assert a.get_actor_enable_collision()
    poles=[a for a in old.values() if a.actor_has_tag('Pole') and not a.actor_has_tag('Parallel48Hero')]
    assert len(poles)==7
    for a in poles:
        a.modify()
        assert not a.get_actor_enable_collision()
        a.set_actor_rotation(R(yaw=0),False)
        a.set_actor_scale3d(V(1,1,1))
        c=a.static_mesh_component
        c.modify()
        c.set_editor_property('override_materials',[])
        c.set_static_mesh(get('/Game/PoleTowe_single/StaticMeshes/PowerPole_single'))
    grid=old['P48_Grid'].static_mesh_component
    grid.modify()
    grid.set_editor_property('override_materials',[])
    grid.set_static_mesh(get(parts['Feeder']))
    for i,xyz in enumerate([(9250,18350,2890),(13460,18350,2965)]):
        place('Tower'+str(i),'Truss',xyz)
    place('Span','HighVoltage',(9250,18350,2890))
    # Slim surroundings of the abandoned works, including render, brick bonds and exposed ties.
    wall=old['Ruins'].static_mesh_component
    wall.modify()
    for i,m in enumerate(wall.static_mesh.get_editor_property('static_materials')):
        key=str(m.get_editor_property('material_slot_name'))
        if 'Marl' in key:wall.set_material(i,get(dest+'/MI_H_Render'))
        elif 'Kiln' in key:wall.set_material(i,get(dest+'/MI_H_Brick'))
        elif 'Cement' in key:wall.set_material(i,get(dest+'/MI_H_Foundation'))
    g=get('/Game/Environment/ValleyArt/Ground/MI_ValleyNovember')
    assert old['Valley Landscape'].get_editor_property('landscape_material')==g
    for k,v in [('Wetness',1.14),('Chroma',.83),('Brightness',1.08),('Relief',1.06)]:
        lib.set_material_instance_scalar_parameter_value(g,k,v)
    lib.update_material_instance(g)
    save(g)
    # Retire only purely decorative cone meshes. Mixed watershed pieces are left alone.
    for i in range(3,8):
        if 'Background'+str(i) in old:retire(old['Background'+str(i)])
    # Second art pass. All mask assignments are local to the individual actor in Valley.
    vehicle=old['Vehicles'].static_mesh_component
    vehicle.modify()
    names=[str(s.get_editor_property('material_slot_name')) for s in vehicle.static_mesh.get_editor_property('static_materials')]
    u.log('P48 Vehicles slot order '+str(names))
    assert len(names)==7 and names[1].lower()=='van' and names[6].lower()=='glass'
    def masked():
        name='M_RetiredSection'
        if assets.does_asset_exist(dest+'/'+name):return get(dest+'/'+name)
        m=tools.create_asset(name,dest,u.Material,u.MaterialFactoryNew())
        m.set_editor_property('blend_mode',u.BlendMode.BLEND_MASKED)
        value=lib.create_material_expression(m,u.MaterialExpressionConstant,-320,0)
        value.set_editor_property('r',0.)
        assert lib.connect_material_property(value,'',u.MaterialProperty.MP_OPACITY_MASK)
        lib.recompile_material(m);save(m)
        return m
    zero=masked()
    for i in [2,3,4]:vehicle.set_material(i,zero)
    for i in range(3):
        c=old['Background'+str(i)].static_mesh_component
        c.modify()
        for j,s in enumerate(c.static_mesh.get_editor_property('static_materials')):
            if 'TreeLine' in str(s.get_editor_property('material_slot_name')) or 'Root' in str(s.get_editor_property('material_slot_name')):c.set_material(j,zero)
    for k in ('Flax','Sedge'):
        ft=get('/Game/Environment/ValleyArt/FabPass/FT_Fab_'+k)
        ft.set_editor_property('cull_distance',u.Int32Interval(min=5500,max=6800))
        save(ft)
    base='/Game/FreeWastelandProps_Meshingun/Environment/Mesh/Prop/SM_'
    for label,model,x,y,yaw,scale,grp in [
        ('Crate','Chest_01a',1506,2245,89,1,'Start'),('Spare','Tire_with_disk_01a',1503,2116,-25,.95,'Start'),
        ('Kit','Bag_01b',1505,2365,82,.89,'Start'),('Case','Bag_01a',1872,2472,-32,.85,'Start'),
        ('Fuel','Gas_Canister_Plastic_01c',1544,2161,24,.82,'Start'),
        ('Log','Firewood_Small_01b',5396,8795,94,.85,'Route'),('Stack','Firewood_Peices_01b',5348,8860,120,.89,'Route'),
        ('Rim','Tire_Empty_01b',5410,10077,28,1,'Route'),('Pail','Metal_Bucket_01a',5400,9830,55,.89,'Route')]:
        z=ground(x,y)
        if z:place(label,base+model,(x,y,z-2),yaw,scale,grp)
    old['Batch185'].set_actor_location(V(1324,3606,98),False,True)
    for i,p in enumerate([(5796,8615,1058),(5731,10248,1088)]):
        place('VergePole'+str(i),'/Game/PoleTowe_single/StaticMeshes/PowerPole_single',p,0,1,'Route',tag='Pole')
    if '-HeroPlant' in cmd:
        import p48_hero_cover
        p48_hero_cover.dress(root,world,old,ground)
    # Camera bookmarks are editor-only. Gameplay captures are requested directly from the live player.
    for area,views in {
        'Start':[('Yard',(1110,2860,430),-14,-13),('Road',(3000,4610,582),-9,21)],
        'Route':[('Gap',(4920,9130,1120),-10,26),('Path',(4950,8180,1000),-8,83)],
        'Station':[('Gate',(8390,13970,3550),-6,29),('Hall',(9000,15850,3570),-9,-22),('Tanks',(9290,17120,3890),-16,-29)]}.items():
        for key,p,pitch,yaw in views:
            name='P48_Hero_'+area+'_'+key
            cam=old.get(name)
            rot=R(pitch=pitch,yaw=yaw)
            if not cam:
                cam=actors.spawn_actor_from_class(u.CameraActor,V(*p),rot)
                cam.set_actor_label(name)
            cam.modify()
            cam.set_folder_path('Cameras/P48_Hero_'+area)
            cam.set_editor_property('is_editor_only_actor',True)
            cam.set_actor_location_and_rotation(V(*p),rot,False,True)
            cam.get_component_by_class(u.CameraComponent).set_field_of_view(75)
    assert u.StationMode.check_valley(False)
    assert level.save_current_level()
    u.log('P48 Hero saved Valley')

if '-HeroTrim' in cmd:
    import p48_hero_trim
    p48_hero_trim.trim(root,world,old,dest,save,get)
    assert u.StationMode.check_valley(False)
    assert level.save_current_level()
    u.log('P48 trim saved')

if '-HeroBoards' in cmd:
    high=[k for k in old if k.startswith('P48_High_')]
    assert len(high)==18,high
    for i,side in enumerate(('GateL0','GateL1','GateR0','GateR1')):
        gate=old['P48_'+side]
        assert gate.get_actor_enable_collision()
        vision=old['P48_Hero_'+side]
        c=vision.static_mesh_component
        name='Battens'+str(i)
        d=dest+'/Parts/'+name
        if not assets.does_directory_exist(d):task(src/(name+'.glb'),d)
        model,=[x for x in map(get,[p for p in assets.list_assets(d,True,False) if 'StaticMeshes' in p]) if isinstance(x,u.StaticMesh)]
        slots=list(model.get_editor_property('static_materials'))
        for s in slots:
            k=str(s.get_editor_property('material_slot_name'))
            key='/Game/Environment/ValleyArt/FabPass/MI_Yard_Oxide' if k=='Oxide' else dest+'/MI_H_'+k
            s.set_editor_property('material_interface',get(key))
        model.set_editor_property('static_materials',slots)
        save(model)
        c.modify()
        c.set_static_mesh(model)
        c.set_visibility(True)
        assert not vision.get_actor_enable_collision()
    ifa=old['InstancedFoliageActor0']
    ft=get('/Game/Environment/Foliage/FT_Fir_16')
    pine,=[c for c in ifa.get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh and c.static_mesh.get_name()=='Batch16']
    groups={'Fir':[],'Alder':[]}
    repl=dest+'/FT_H_Woodlots'
    if not assets.does_asset_exist(repl):
        alder=assets.duplicate_asset('/Game/Environment/ValleyArt/FabPass/FT_Fab_AlderA',repl)
        save(alder)
        for j in range(pine.get_instance_count()):
            t=pine.get_instance_transform(j,True)
            pos=t.translation
            if (1900<pos.x<3900 and 1860<pos.y<5100) or (5300<pos.x<6500 and 8200<pos.y<10200):
                u.log('P48 nearby fir '+str(pos))
                groups['Alder'].append(t)
            else:groups['Fir'].append(t)
        if groups['Alder']:
            assert len(groups['Fir'])>=1300
            ifa.modify()
            u.InstancedFoliageActor.remove_all_instances(world,ft)
            u.InstancedFoliageActor.add_instances_and_wait(world,ft,groups['Fir'])
            u.InstancedFoliageActor.add_instances_and_wait(world,alder,groups['Alder'])
    u.log('P48 fir changed '+str(len(groups['Alder'])))
    assert u.StationMode.check_valley(False)
    assert level.save_current_level()
    u.log('P48 finished High with battens')
