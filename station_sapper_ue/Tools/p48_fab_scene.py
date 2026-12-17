"""Environment dressing only. Run in Station via -ExecutePythonScript, after Fab imports."""
import unreal as u
from pathlib import Path
import math,sys,random,json
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
sys.path.insert(0,str(root/'Tools'))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
assets=u.EditorAssetLibrary
V=u.Vector
R=u.Rotator
path='/Game/Station/Valley'
cmd=u.SystemLibrary.get_command_line()
assert (root/'Station.uproject').is_file() and (root/'Saved/Parallel48/BeforeFab/Valley.umap').is_file()
assert not level.is_in_play_in_editor()
assert level.load_level(path)
world=editor.get_editor_world()
assert world.get_path_name()==path+'.Valley' and not level.is_in_play_in_editor()
old={a.get_actor_label():a for a in actors.get_all_level_actors()}
assert all(n in old for n in ('P48_Gutter','P48_Pallet','P48_Stores','Station','Valley Landscape'))
assert u.StationMode.retire_valley_rocks(False)==0
pipes=[
    "/Game/FreeIndustrialPipesSample/Meshes/Access/SM_UF_Access_Guardrail_100cm",
    "/Game/FreeIndustrialPipesSample/Meshes/Electrical/SM_UF_Electrical_Isolator_Rotary",
    "/Game/FreeIndustrialPipesSample/Meshes/Electrical/SM_UF_Electrical_JunctionBox_Medium",
    "/Game/FreeIndustrialPipesSample/Meshes/Fasteners/SM_UF_Fasteners_PipeClamp_DN100",
    "/Game/FreeIndustrialPipesSample/Meshes/Fasteners/SM_UF_Fasteners_StrutRail_100cm",
    "/Game/FreeIndustrialPipesSample/Meshes/Hatches/SM_UF_Hatches_AccessPanel_30x30",
    "/Game/FreeIndustrialPipesSample/Meshes/Pipes/SM_UF_Pipes_BlindFlange_DN100",
    "/Game/FreeIndustrialPipesSample/Meshes/Pipes/SM_UF_Pipes_Elbow90_DN100",
    "/Game/FreeIndustrialPipesSample/Meshes/Pipes/SM_UF_Pipes_Spool_DN100_100cm",
    "/Game/FreeIndustrialPipesSample/Meshes/Pipes/SM_UF_Pipes_Tee_DN100",
    "/Game/FreeIndustrialPipesSample/Meshes/Signals/SM_UF_Signals_Beacon_Amber",
    "/Game/FreeIndustrialPipesSample/Meshes/Valves/SM_UF_Valves_BallValve_DN50_Open",
    "/Game/FreeIndustrialPipesSample/Meshes/Valves/SM_UF_Valves_GateValve_DN100",
    "/Game/FreeIndustrialPipesSample/Meshes/Valves/SM_UF_Valves_PressureGauge_Back",
    "/Game/FreeIndustrialPipesSample/Meshes/Vents/SM_UF_Vents_FloorGrating_100x100"
]
base='/Game/FreeWastelandProps_Meshingun/Environment/Mesh/Prop/SM_'
def asset(key):
    return pipes[key] if isinstance(key,int) else base+key
parts={}
def add(tag,key,x,y,z,yaw=0,s=1,pitch=0,roll=0):
    label='P48Fab_'+tag
    assert label not in parts
    assert .49<s<1.24
    parts[label]=(asset(key),V(x,y,z),R(yaw=yaw,pitch=pitch,roll=roll),s)
def yard():
    # Pipe spools run along their X-axis. Return bend lifts a supply line off the ground.
    def bypass(tag,x,y,z,reverse=False):
        turn=-1 if reverse else 1
        yaw=turn*90
        add(tag+'Rise',8,x,y,z,-yaw,pitch=90)
        add(tag+'Bend',7,x,y,z+100,-yaw,pitch=90)
        h=z+120.2
        y+=turn*20.2
        for i,k in enumerate([8,12,8,8]):
            add(tag+'Line'+str(i),k,x,y,h,yaw)
            y+=turn*(30 if k==12 else 100)
        add(tag+'Return',7,x,y,h,yaw,roll=180)
        add(tag+'Out',8,x,y+turn*20.2,z+100,yaw,pitch=-90)
    bypass('Feed',10358,14757,3005.5)
    # A shorter service cabinet group clear of the door swing and sign.
    add('Fuse',2,10393,15631,3197,90)
    add('Isolator',1,10396,15842,3188,90)
    add('Cover',5,10398.5,15488,3121,90)
    add('Callout',10,10398,15841,3290,90)
    for i,y in enumerate([14762,14900,15065,15121,15631,15841]):
        add('Brace'+str(i),4,10398.5,y,3350,90,pitch=90 if i in (4,5) else 0)
    # Roof maintenance path along the west eave and a second run over the tank side.
    for i in range(5):add('HandrailL'+str(i),0,10428,14776+100*i,3461,90)
    for i in range(3):add('HandrailR'+str(i),0,10428,15622+100*i,3461,90)
    for i in range(3):add('HandrailSide'+str(i),0,10478+100*i,15872,3461)
    # Two distinct stations in the footprints of the old repetitive brick stacks.
    add('Parts','Chest_01a',10298,14970,3007,89,.91)
    add('Jug','Motol_Oil_Can_01a',10277,14878,3006,-11,.84)
    add('Wipe','Rag_01a',10292,14987,3070,94,.66)
    add('Pail','Metal_Bucket_01a',10289,15068,3006,17,.64)
    add('Drum','Barrel_Closed_01a',10304,15729,3006,20,.84)
    add('Drip','Barrel_Opened_01a',10305,15800,3006,114,.82)
    add('Oil','Motol_Oil_Can_01a',10306,15729,3102,68,.65)
    add('Step','Stepladder_Folded_01b',10339,15556,3006,-3,.89,pitch=-14)
    add('Bucket','Metal_Bucket_01b',10290,15636,3006,148,.59)
    add('Handle','Shovel_01a',10346,15462,3005,3,1.04,pitch=-21)
    # Kept off the middle of the apron.
    add('Bench','Bench_01a',10470,14612,3005,0,.94)
    add('BenchPail','Metal_Bucket_01b',10313,14595,3005,42,.61)
    add('Cart','Wheelbarrow_01a',10149,16006,3005,-39,1)
    add('Tools','Shovel_01a',10364,15869,3006,4,1,pitch=-11)
    add('Spares','Tires_01a',9802,16555,3006,36,.78)
    add('DrumBack','Barrel_Closed_01a',10114,16551,3006,57,.82)
    add('DrumBack2','Barrel_Opened_01a',10045,16526,3006,12,.84)
    add('PipeStock','Chest_01a',10106,14073,3006,86,.97)
    add('Wood','Firewood_Large_01a',9677,13987,3005,0,.92)
    add('Wood2','Firewood_Small_01b',9489,14012,3005,12,.82)
    add('Wood3','Firewood_Peices_01b',9553,14002,3005,65,.93)
    add('Locker','Barrel_Closed_01a',9343,13920,3005,30,.78)
    add('Rack','Ladder_01a',9826,13982,3007,-88,.96,pitch=-13)
    # Stock of capped spools next to the reservoir.
    for j in range(3):
        add('Stock'+str(j),8,10167,16296+j*24,3017,0)
        add('Ends'+str(j),6,10167,16296+j*24,3017,180)
    for i in range(2):
        add('StockTop'+str(i),8,10171,16308+i*24,3035,0)
    # Low barriers delineate the edge of the service road, outside the existing gates.
    add('SillL','Concrete_Barrier_01a',8730,13861,2998,88,.90)
    add('SillR','Concrete_Barrier_01c',8737,14877,2998,92,.94)
    add('Tyre','Tire_Empty_01a',8735,15053,2999,108,.78)
    add('PostBox',2,8839,14084,3127,90,.72)
    add('Mat',14,10166,15301,3008,0,.79)
    # Barrier footings are finally grounded by the landscape trace below.
def place():
    loaded={v[0]:assets.load_asset(v[0]) for v in parts.values()}
    assert all(isinstance(m,u.StaticMesh) for m in loaded.values())
    u.log('P48 Fab plan props=%d unique=%d'%(len(parts),len(loaded)))
    for label,(assetpath,at,orientation,scale) in parts.items():
        a=old.get(label)
        if a:assert a.actor_has_tag('P48FabSet')
        else:
            a=actors.spawn_actor_from_class(u.StaticMeshActor,at,orientation)
            a.set_actor_label(label)
            a.set_editor_property('tags',['P48FabSet',label])
            a.set_folder_path('Environment/Parallel48/Fab')
        a.modify()
        a.set_actor_location_and_rotation(at,orientation,False,True)
        a.set_actor_scale3d(V(scale,scale,scale))
        c=a.static_mesh_component
        c.modify()
        c.set_static_mesh(loaded[assetpath])
        c.set_collision_profile_name('NoCollision')
        a.set_actor_enable_collision(False)
        if label.startswith('P48Fab_Handrail'):
            finish=assets.load_asset('/Game/Environment/ValleyArt/FabPass/MI_Yard_Oxide') if assets.does_asset_exist('/Game/Environment/ValleyArt/FabPass/MI_Yard_Oxide') else None
            if finish:c.set_material(0,finish)
        c.set_cast_shadow(True)
        assert not a.get_actor_enable_collision() and c.static_mesh==loaded[assetpath]
    for label,a in old.items():
        if label.startswith('P48Fab_') and a.actor_has_tag('P48FabSet') and label not in parts:
            assert actors.destroy_actor(a)
    for label in ('P48_Pallet','P48_Stores'):
        c=old[label].static_mesh_component
        assert old[label].actor_has_tag('P48Set') and c.static_mesh.get_name()=='Pallet'
        c.modify()
        c.set_visibility(False)
    u.log('P48 Fab installed decor '+str(len(parts)))

if '-Yard' in cmd:
    yard()
    # Gate endpoints have their own ground height.
    for short in ('SillL','SillR','Tyre'):
        label='P48Fab_'+short
        mp,at,r,s=parts[label]
        t=u.SystemLibrary.line_trace_single(world,V(at.x,at.y,3700),V(at.x,at.y,2000),u.TraceTypeQuery.ECC_VISIBILITY,False,[],u.DrawDebugTrace.NONE,True)
        assert t
        at.z=t.to_tuple()[4].z-2
        u.log('P48 Fab gate '+short+' '+str(at))
    place()
if '-Surfaces' in cmd:
    import p48_yard_finish
    p48_yard_finish.finish(root,old)
if '-Grove' in cmd or '-Stripe' in cmd:
    import p48_grove
    p48_grove.dress(root,world,old,'-Grove' in cmd)
assert u.StationMode.check_valley(False)
assert level.save_current_level()
u.log('P48 Fab saved Valley')
