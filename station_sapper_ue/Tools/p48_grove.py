"""Layer of instanced Fab scans for Valley. The trial is a narrow verge & fence camera sample."""
import unreal as u
import math,json,random
V=u.Vector
R=u.Rotator
assets=u.EditorAssetLibrary
lib=u.MaterialEditingLibrary
folder='/Game/Environment/ValleyArt/FabPass/'
def copy_asset(src,dest):
    if assets.does_asset_exist(dest):return assets.load_asset(dest)
    return assets.duplicate_asset(src,dest)

def grass_mi(mesh,key):
    src=mesh.get_material(0)
    mi=copy_asset(src.get_path_name(),folder+'MI_Graminea_'+key)
    parent=src.get_editor_property('parent')
    assert isinstance(parent,u.Material),parent
    dst=folder+'M_Graminea_Instanced'
    master=copy_asset(parent.get_path_name(),dst)
    if not master.get_editor_property('used_with_instanced_static_meshes'):
        master.set_editor_property('used_with_instanced_static_meshes',True)
        master.set_editor_property('two_sided',True)
        lib.recompile_material(master)
        assert assets.save_loaded_asset(master,False)
    lib.set_material_instance_parent(mi,master)
    dry=key=='Flax'
    for k,v in [('base_color_saturation',.36 if dry else .50),('base_color_brightness',.72 if dry else .52),('translucent_intensity',.22),('random_brightness',.14),('specular_intensity',.23)]:
        assert lib.set_material_instance_scalar_parameter_value(mi,k,v)
    for k,col in [('base_color_tint',(1.13,.77,.45) if dry else (.87,.82,.59)),('translucent_tint',(.86,.67,.40))]:
        assert lib.set_material_instance_vector_parameter_value(mi,k,u.LinearColor(*col,1))
    lib.update_material_instance(mi)
    assert assets.save_loaded_asset(mi,False)
    return mi

def dress(root,world,old,final):
    ifa=old['InstancedFoliageActor0']
    src=json.loads((root/'Saved/Parallel48/BeforeFab/Grove.json').read_text())
    rng=random.Random(486173)
    rnd=rng.uniform
    specs={}
    batches={}
    def species(key,path,cull,shade):
        mesh=assets.load_asset(path)
        assert isinstance(mesh,u.StaticMesh),path
        specs[key]=(mesh,cull,shade)
        batches[key]=[]
    for key in ('Flax','Sedge'):species(key,'/Game/NeonGrid/Graminea01/Meshes/LOD/SM_Graminea01_01_L',4650,False)
    # Use the level instance of the vegetation controller. Leave shared collection defaults intact.
    ctrl=old.get('P48_Season')
    if not ctrl:
        cls=assets.load_blueprint_class('/Game/MSPresets/MS_Foliage_Material/GlobalFoliageActor/BP_GlobalFoliageActor_UE5')
        ctrl=u.get_editor_subsystem(u.EditorActorSubsystem).spawn_actor_from_class(cls,V(9100,16910,3008))
        ctrl.set_actor_label('P48_Season')
        ctrl.set_folder_path('Environment/Parallel48/Fab')
        ctrl.set_editor_property('tags',['P48Season'])
    assert ctrl.actor_has_tag('P48Season')
    ctrl.modify()
    for name,value in [('Wind Strength',.38),('Wind Speed',.27),('Health',3.3),('Season Strength',8.4),('Season Saturation',.42),('Season Brightness',.39)]:
        ctrl.set_editor_property(name,value)
    for k,id,cull in [('AlderA','Forest_05',10800),('AlderB','Field_05',10500),('Young','Sapling_03',8200),('Seed','Seedling_01',5600)]:
        species(k,'/Game/BlackAlder/Geometry/SimpleWind/SM_BlackAlder_'+id,cull,k!='Seed')
    def add(key,x,y,z,yaw,s,pitch=0,roll=0):
        batches[key].append(u.Transform(location=V(x,y,z),rotation=R(yaw=yaw,pitch=pitch,roll=roll),scale=V(s,s,s)))
    roads={}
    for curve in json.loads((root/'TerrainSource/routes.json').read_text()).values():
        for a,b in zip(curve,curve[1:]):
            for i in range(8):
                x,y=[a[j]+(b[j]-a[j])*i/8 for j in (0,1)]
                for k in range(int(x//500)-1,int(x//500)+2):
                    for t in range(int(y//500)-1,int(y//500)+2):
                        roads.setdefault((k,t),[]).append((x,y,a[3]))
    def on_path(x,y,margin):
        return any((X-x)**2+(Y-y)**2 < (w+margin)**2 for X,Y,w in roads.get((int(x//500),int(y//500)),[]))
    def playable(x,y,big):
        if not (70<x<13900 and 100<y<19850):return False
        if 8780<x<12400 and 12930<y<17300:return False
        if (x-5350)**2+(y-9400)**2 < (550 if big else 153)**2:return False
        if (x-1900)**2+(y-2700)**2 < (690 if big else 365)**2:return False
        return not on_path(x,y,195 if big else 49)
    def ground(x,y):
        t=u.SystemLibrary.line_trace_single(world,V(x,y,5900),V(x,y,-1500),u.TraceTypeQuery.ECC_VISIBILITY,False,[],u.DrawDebugTrace.NONE,True)
        if not t:return None
        h=t.to_tuple()
        if not h[9] or h[9].get_actor_label()!='Valley Landscape' or h[4].z<10 or h[7].z<.74:return None
        return h[4].z
    def trial(x,y):
        return final or (2650<x<3910 and 4260<y<5400) or (4920<x<7050 and 8340<y<10300)
    def clump(x,y,z,sz,choice=None):
        if (x-3000)**2+(y-4610)**2 < 85**2:return
        angle=rnd(0,120)
        kind=choice or ('Sedge' if rng.random()<.30 else 'Flax')
        for i in range(3):
            add(kind,x+rnd(-6,6),y+rnd(-6,6),z-1.6,angle+i*61+rnd(-9,9),sz*rnd(.76,1.12),rnd(-6,6),rnd(-8,8))
    # Transfer coarse tuft anchors, avoiding the road and slab surfaces.
    for i,(x,y,z,*_) in enumerate(src['Batch17']):
        if not trial(x,y) or not playable(x,y,False) or z<10:continue
        rootz=ground(x,y)
        if rootz is not None:clump(x,y,rootz,rnd(.67,1.39))
    # Distinct pockets of seed heads instead of a uniform lawn.
    def patch(x,y,r,count,sz,manual=False):
        if not trial(x,y):return
        tint=rng.choice(['Flax','Sedge','Flax','Flax'])
        for _ in range(count):
            angle=rnd(0,math.tau)
            d=r*rng.random()**.59
            px,py=x+math.cos(angle)*d,y+math.sin(angle)*d
            if not manual and not playable(px,py,False):continue
            if on_path(px,py,19):continue
            z=ground(px,py)
            if z is None:continue
            clump(px,py,z,sz*rnd(.64,1.18)*(1.08-.35*d/r),tint)
    for i in range(710):
        x,y=rnd(980,11400),rnd(1600,16400)
        if not on_path(x,y,1200):continue
        patch(x,y,rnd(58,208),rng.randrange(10,25),rnd(.87,1.46))
    for x,y,r,n in [(3100,4665,125,21),(3490,4900,230,25),(5950,9010,250,42),(6410,9220,255,48),(6680,9540,220,35),(6390,8940,200,30),(6580,9200,225,32),(6350,9600,243,37),(7160,8840,247,26),(6510,8790,185,26),(5820,9840,160,29),(5570,8835,119,23),(5080,8940,140,21),(5160,9710,178,25),(5670,8060,175,27),(8250,13710,210,48),(8540,14960,203,42),(8530,15423,250,48),(8470,13370,211,38),(8735,15923,150,22),(2300,3570,220,29),(2560,2280,220,26)]:
        patch(x,y,r,n,1.42)
    if final:
        for x,y in [(8975,13834),(8987,14967),(8850,15282),(8874,15672),(8920,16111),(9142,13943),(10327,14789),(10336,15064),(10334,15477),(10361,15861),(8877,13817),(8851,14761),(9670,13917),(10200,16048),(10117,16512)]:
            for i in range(9):clump(x+rnd(-14,14),y+rnd(-37,37),3004,rnd(.42,.89))
    # Translucent saplings flank openings. Larger crowns are set back and separated.
    roots=[]
    for x,y,z,*_ in src['Birch']:
        roots.append((x,y,107))
    def tree(key,x,y,s=1,manual=False):
        if not trial(x,y):return
        large=key.startswith('Alder')
        radius=229 if large else 83
        if not manual and not playable(x,y,True):return
        if on_path(x,y,120 if large else 55):return
        if any((x-X)**2+(y-Y)**2 < (.74*(radius+r))**2 for X,Y,r in roots):return
        z=ground(x,y)
        if z is None:return
        roots.append((x,y,radius))
        add(key,x,y,z-(9 if large else 4),rnd(0,360),s)
    # Anchor groups from the matched screenshots.
    for index,(x,y) in enumerate([(6460,9370),(6850,9560),(6150,9680),(6620,8880),(6870,8660),(5910,8800),
        (3470,5170),(3770,5100),(3640,4930),(3010,5160),(2280,3640),(2730,4010),
        (8090,13580),(8470,13130),(8480,15710),(8500,16120),(8540,16470),(8440,16920),
        (9070,17450),(9380,17580),(9780,17640),(10570,17730),(12000,17600),
        (11670,12700),(11010,12640),(10010,12770),(9460,12550),(8780,12450),
        (12530,15280),(12840,15660),(12770,16610),(11890,18840)]):
        tree('AlderA' if index%3==0 else 'AlderB' if index%3==1 else 'Young',x,y,rnd(.76,1.05),True)
        for t in range(3):tree(rng.choice(['Young','Seed']),x+rnd(-315,315),y+rnd(-290,290),rnd(.75,1.2))
    for k in ('Alder','Brush'):
        for i,(x,y,z,*_) in enumerate(src[k]):
            tree(('AlderB' if i%2 else 'AlderA') if k=='Alder' else 'Young',x,y,rnd(.76,1.06))
            if i%2:
                for t in range(3):tree(rng.choice(['Seed','Young']),x+rnd(-258,258),y+rnd(-298,298),rnd(.72,1.15))
    for i in range(163):
        x,y=rnd(1380,9270),rnd(1680,14120)
        if not on_path(x,y,1250):continue
        tree(rng.choice(['Young','AlderA','AlderB']),x,y,rnd(.74,1.08))
        for t in range(5):tree(rng.choice(['Seed','Young','Seed']),x+rnd(-240,240),y+rnd(-250,250),rnd(.67,1.16))
    if final:
        assert len(batches['AlderA'])+len(batches['AlderB'])>48
        assert len(batches['Flax'])+len(batches['Sedge'])>12000
        for key in ('Alder','Brush'):
            u.InstancedFoliageActor.remove_all_instances(world,assets.load_asset('/Game/Environment/ValleyArt/Foliage/FT_P48_'+key))
    ifa.modify()
    if final:
        u.InstancedFoliageActor.remove_all_instances(world,assets.load_asset('/Game/Environment/Foliage/FT_Meadow_17'))
    for key,(mesh,cull,shade) in specs.items():
        items=batches[key]
        dest=folder+'FT_Fab_'+key
        ft=copy_asset('/Game/Environment/Foliage/FT_Meadow_17',dest)
        assert ft
        if ft.get_editor_property('mesh')!=mesh:
            ft.set_editor_property('mesh',mesh)
        ft.set_editor_property('cast_shadow',shade)
        ft.set_editor_property('cull_distance',u.Int32Interval(min=int(cull*.74),max=cull))
        if key in ['Flax','Sedge']:
            ft.set_editor_property('override_materials',[grass_mi(mesh,key)])
        assert assets.save_loaded_asset(ft,False)
        u.InstancedFoliageActor.remove_all_instances(world,ft)
        if items:u.InstancedFoliageActor.add_instances_and_wait(world,ft,items)
        u.log('P48 Fab foliage '+key+' '+str(len(items)))
    u.log('P48 Fab instances '+str([(c.static_mesh.get_name(),c.get_instance_count()) for c in ifa.get_components_by_class(u.InstancedStaticMeshComponent) if c.static_mesh]))
