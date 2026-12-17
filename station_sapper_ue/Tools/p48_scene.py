from pathlib import Path
import unreal as u
import json, random, math
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assets=u.EditorAssetLibrary
V=u.Vector
R=u.Rotator
path='/Game/Station/Valley'
assert (root/'Station.uproject').is_file() and level.load_level(path)
world=editor.get_editor_world()
assert world.get_path_name()==path+'.Valley' and not level.is_in_play_in_editor()
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
land=old['Valley Landscape']
cmd=u.SystemLibrary.get_command_line()
rocks=u.StationMode.retire_valley_rocks(False)
assert rocks in (679,0)
ignore=[a for a in old.values() if a.actor_has_tag('P48Set')]
def ground(x,y):
    trace=u.SystemLibrary.line_trace_single(world,V(x,y,6500),V(x,y,-1500),u.TraceTypeQuery.ECC_VISIBILITY,False,ignore,u.DrawDebugTrace.NONE,True)
    if trace:
        t=trace.to_tuple()
        return round(t[4].z,2),t[9].get_actor_label() if t[9] else ''
    return None
goal=old['Goal_02'].get_actor_location()
u.log('P48 station='+str(land.get_editor_property('landscape_material'))+' goal2='+str(goal))
for name in ['Terraces','Background0','Background1','Background2','Station','Vehicles','CollisionOutcrops','Mist','Goal_02']:
    if name not in old:continue
    a=old[name]
    u.log('P48 '+name+' '+str(a.get_actor_bounds(False)[1])+' collision='+str(a.get_actor_enable_collision()))
u.log('P48 trace '+str([ground(5400,y) for y in range(8960,9841,110)]))

u.log('P48 ground resources '+str([(key,[a.get_name() if a else '-' for a in old[key].static_mesh_component.get_materials()][:14]) for key in ['Terraces','Background0','Background1','Background2','Ruins','Station'] if key in old]))
if '-Ground48' in cmd:
    instance=assets.load_asset('/Game/Environment/ValleyArt/Ground/MI_ValleyNovember')
    assert instance
    land.modify()
    land.set_editor_property('landscape_material',instance)
    assert u.StationMode.check_valley(False)
    assert level.save_current_level()
    u.log('P48 ground applied')
if '-P48Trial' in cmd or '-P48Final' in cmd:
    final='-P48Final' in cmd
    manifest=json.loads((root/'Content/Data/slice_assets.json').read_text())
    def mesh(name):
        m=assets.load_asset(manifest[name])
        assert isinstance(m,u.StaticMesh)
        return m
    # The scene manifest and instance audit identify these as the shale blockers.
    if rocks:
        assert 'CollisionOutcrops' in old and old['CollisionOutcrops'].actor_has_tag('CollisionOutcrops')
        assert u.StationMode.retire_valley_rocks(True)==679
        assert actors.destroy_actor(old['CollisionOutcrops'])
    if not rocks:assert u.StationMode.retire_valley_rocks(True)==0
    assert u.StationMode.retire_valley_rocks(False)==0
    assert not any(a.get_actor_label()=='CollisionOutcrops' for a in actors.get_all_level_actors())
    # Survey the opening from the lower road. Place the two sections along Y.
    def place(label,key,x,y,z,yaw,pitch=0,solid=False):
        a=old.get(label)
        if a: assert a.actor_has_tag('P48Set')
        else:
            a=actors.spawn_actor_from_class(u.StaticMeshActor,V(x,y,z),R(yaw=yaw,pitch=pitch))
            a.set_actor_label(label)
            a.set_editor_property('tags',['P48Set',label])
            a.set_folder_path('Environment/Parallel48')
        a.modify()
        a.set_actor_location_and_rotation(V(x,y,z),R(yaw=yaw,pitch=pitch),False,True)
        c=a.static_mesh_component
        c.modify()
        model=mesh(key)
        c.set_static_mesh(model)
        if solid:
            sub=u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
            if not sub.get_simple_collision_count(model):
                assert sub.add_simple_collisions(model,u.ScriptingCollisionShapeType.BOX)>=0
                assert assets.save_loaded_asset(model,False)
        c.set_collision_profile_name('BlockAll' if solid else 'NoCollision')
        a.set_actor_enable_collision(solid)
        return a
    for side,sign in [('GateL',-1),('GateR',1)]:
        for i in range(2):
            x=goal.x+59+sign*5+i*14
            y=goal.y+sign*(286+i*330)
            lo,hi=[ground(x,y+k)[0] for k in (-158,158)]
            u.log('P48 footing '+str((side,i,lo,hi)))
            place('P48_'+side+str(i),side,x,y,(lo+hi)*.5-6,90+i*sign*4,math.degrees(math.atan2(hi-lo,316)),True)
    if final:
        # Keep the original assets on disk. Decorative components do not carry the map's physics.
        decor={'Background0':'WoodWest','Background1':'WoodEast','Background2':'WoodFar','Terraces':'TankBase','Ruins':'Brickworks'}
        for label,key in decor.items():
            comp=old[label].static_mesh_component
            assert comp.static_mesh.get_name() in (label,'ForestBelt',key)
            assert not old[label].get_actor_enable_collision(),label
            comp.modify()
            comp.set_editor_property('override_materials',[])
            comp.set_static_mesh(mesh(key))
            comp.set_collision_profile_name('NoCollision')
            comp.set_cast_shadow(not key.startswith('Wood'))
            assert comp.static_mesh==mesh(key) and all(comp.get_material(i)==mesh(key).get_material(i) for i in range(len(comp.get_materials())))
            u.log('P48 perimeter '+label+' '+key)
        journal=place('P48_ShiftLog','ShiftLog',10509,14865,3120.30,83)
        journal.set_actor_scale3d(V(.99,.86,1))
        place('P48_Grid','WireSpans',0,0,0,90)
        place('P48_Gutter','RainLine',10394,15300,3007,90)
        place('P48_Pallet','Pallet',10301,14970,3006.8,84,solid=True)
        place('P48_Stores','Pallet',10307,15765,3006.8,92,solid=True)
    # Trees and tufts use their own foliage types. Only these batches are rebuilt.
    rng=random.Random(4809)
    rnd=rng.uniform
    paths=json.loads((root/'TerrainSource/routes.json').read_text())
    roads={}
    for pathpoints in paths.values():
        for a,b in zip(pathpoints,pathpoints[1:]):
            for i in range(6):
                x,y=[a[j]+(b[j]-a[j])*i/6 for j in [0,1]]
                for ix in range(int(x//500)-1,int(x//500)+2):
                    for iy in range(int(y//500)-1,int(y//500)+2):
                        roads.setdefault((ix,iy),[]).append((x,y,a[3]))
    batches={key:[] for key in ('Alder','Birch','Brush','Weeds','Grass','Snag','Litter')}
    def plant(key,x,y,size,manual=False):
        if not (50<x<13950 and 80<y<19900):return
        big=key in ('Alder','Birch','Brush')
        if not manual:
            if key=='Snag' and 1700<x<3400 and 1600<y<4100:return
            if 8700<x<12400 and 12900<y<17300:return
            if (x-5350)**2+(y-9400)**2<(560 if big else 139)**2:return
            if (x-1900)**2+(y-2700)**2<(710 if big else 310)**2:return
            if any((x-X)**2+(y-Y)**2 < (w+(196 if big else -42 if key=='Litter' else 49))**2 for X,Y,w in roads.get((int(x//500),int(y//500)),[])):return
        hit=ground(x,y)
        if not hit or hit[1]!='Valley Landscape':return
        z=hit[0]
        if z<12:return
        rot=R(yaw=rnd(0,360))
        if not big:
            left,right=ground(x-28,y),ground(x+28,y)
            up,down=ground(x,y+28),ground(x,y-28)
            if not all((left,right,up,down)):return
            dx=(right[0]-left[0])/56
            dy=(up[0]-down[0])/56
            if dx*dx+dy*dy>.61:return
            turn=math.radians(rot.yaw)
            rot.pitch=math.degrees(math.atan(dx*math.cos(turn)+dy*math.sin(turn)))
            rot.roll=math.degrees(math.atan(dx*math.sin(turn)-dy*math.cos(turn)))
        batches[key].append(u.Transform(location=V(x,y,z+(.45 if key=='Litter' else -1)),rotation=rot,scale=V(size,size,size)))
    for k,x,y,sz in [('Alder',5960,9920,.84),('Birch',5730,8730,.92),('Brush',5580,8970,.54),('Brush',5480,9840,.66),('Birch',11600,15980,1.15),('Birch',11500,16120,.85),('Alder',9950,12900,1.2),('Birch',9430,12820,1),('Alder',10150,17340,1.13),('Alder',2480,3420,.82),('Birch',2760,2450,.96)]:
        plant(k,x,y,sz,True)
    for i in range(88):
        x=rnd(5230,5590)
        y=9400+rng.choice([-1,1])*rnd(102,742)
        plant(rng.choice(['Litter','Weeds','Grass']),x,y,rnd(.5,1.1),True)
    for i in range(60):
        plant('Litter',rnd(1620,2390),rnd(2390,3310),rnd(.38,.93),True)
    # Representative lower road, including the dry verges.
    for i in range(260):
        x,y=rnd(900,4800),rnd(1560,5240)
        key=rng.choice(['Weeds','Litter','Grass','Grass'])
        for _ in range(rng.randrange(4,9)):
            plant(key,x+rnd(-150,150),y+rnd(-150,150),rnd(.5,1.08))
    if final:
        for i in range(204):
            x,y=rnd(250,13780),rnd(200,19750)
            for _ in range(rng.randrange(1,5)):
                plant(rng.choice(['Birch','Alder','Birch','Brush']),x+rnd(-315,315),y+rnd(-305,305),rnd(.58,1.19))
            if i%3==0:plant('Snag',x,y,rnd(.69,1.04))
        for i in range(1970):
            x,y=rnd(140,13870),rnd(130,19800)
            key=rng.choice(['Weeds','Litter','Grass','Grass'])
            for _ in range(rng.randrange(3,10)):
                plant(key,x+rnd(-154,154),y+rnd(-154,154),rnd(.59,1.32))
        # Loose leaves collect against the kerbs and around the storage area.
        for i in range(84):
            x=rnd(10278,10371)
            y=rng.choice([rnd(14712,15134),rnd(15489,15886)])
            size=rnd(.29,.72)
            batches['Litter'].append(u.Transform(location=V(x,y,3008.4),rotation=R(yaw=rnd(0,359)),scale=V(size,size,size)))
    ifa=old['InstancedFoliageActor0']
    ifa.modify()
    for key,items in batches.items():
        dest='/Game/Environment/ValleyArt/Foliage/FT_P48_'+key
        if not items:continue
        if not assets.does_asset_exist(dest):
            ft=assets.duplicate_asset('/Game/Environment/Foliage/FT_Meadow_17',dest)
            ft.set_editor_property('mesh',mesh(key))
            ft.set_editor_property('cull_distance',u.Int32Interval(min=6500,max=9500) if key in ['Alder','Birch','Brush'] else u.Int32Interval(min=3100,max=5800))
            ft.set_editor_property('cast_shadow',key in ['Alder','Birch','Brush','Snag'])
            assert assets.save_loaded_asset(ft,False)
        ft=assets.load_asset(dest)
        assert ft.get_editor_property('mesh')==mesh(key)
        u.InstancedFoliageActor.remove_all_instances(world,ft)
        u.InstancedFoliageActor.add_instances_and_wait(world,ft,items)
        u.log('P48 batch '+key+' '+str(len(items)))
    sun=old['Cloudbreak']
    sun.modify()
    sun.set_actor_rotation(R(pitch=-18,yaw=125),False)
    for actor,cls,intensity in [('Cloudbreak',u.DirectionalLightComponent,2.65),('Fill',u.DirectionalLightComponent,1.55),('Skylight',u.SkyLightComponent,2.65)]:
        comp=old[actor].get_component_by_class(cls)
        comp.modify()
        comp.set_intensity(intensity)
        if actor=='Cloudbreak':comp.set_light_color(u.LinearColor(1,.9,.77,1))
    mist=old['Mist'].get_component_by_class(u.ExponentialHeightFogComponent)
    mist.modify()
    for k,v in dict(fog_density=.225,fog_height_falloff=.034,start_distance=430,enable_volumetric_fog=True,volumetric_fog_distance=10500,volumetric_fog_start_distance=380,volumetric_fog_near_fade_in_distance=420,volumetric_fog_extinction_scale=1.35,volumetric_fog_scattering_distribution=.18).items():
        mist.set_editor_property(k,v)
    u.log('P48 materials '+str([str(m.get_material(0)) for m in (mesh('Litter'),mesh('GateL'),mesh('ChipB'))]))
    u.log('P48 instances '+str({c.static_mesh.get_name(): c.get_instance_count() for c in ifa.get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh}))
    assert u.StationMode.check_valley(False)
    assert level.save_current_level()
    u.log('P48 saved Valley final='+str(final))
