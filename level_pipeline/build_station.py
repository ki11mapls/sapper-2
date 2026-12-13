import pathlib,sys,json,bpy
root=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(root/'generators'))
from station_parts import *
from station_shell import shell
from station_machines import pumps,rooms
from station_yard import yard,network,fence
c=json.loads((root/'config/station.json').read_text('utf-8-sig'))
bpy.ops.wm.open_mainfile(filepath=str(root/'output'/c['source']))
s=bpy.context.scene
markers={o.name:tuple(o.location) for o in s.objects if o.type=='EMPTY'}
for key in ['Station','Roof','Pipework','Yard','Interior']:
    group=bpy.data.collections[key]
    for o in list(group.objects):bpy.data.objects.remove(o,do_unlink=True)
    bpy.data.collections.remove(group)
bpy.data.orphans_purge(do_recursive=True)
setup(c)
shell()
pumps(c)
rooms()
network(c)
fence()
yard()
for obj in list(bpy.data.collections['Scale'].objects):
    if obj.name.split('.')[0] in ('Leg','Arm','Jacket','Head'):
        copy=obj.copy()
        copy.location+=Vector((148.3,100,30.05))-Vector((27,19,1))
        link('Scale reference',copy)
for name,x,y,z,w,a,b in c['views']:
    cam=link('Station cameras',bpy.data.objects.new('V2_'+name,bpy.data.cameras.new(name)))
    cam.data.type='ORTHO'
    cam.data.ortho_scale=w
    cam.data.clip_end=500
    cam.rotation_euler=(radians(90-b),0,radians(a))
    cam.location=Vector(c['origin'])+Vector((x,y,z))+cam.rotation_euler.to_matrix()@Vector((0,0,120))
s.camera=bpy.data.objects['V2_04_entry']
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active
        space.region_3d.view_location=(151,106,32)
        space.region_3d.view_distance=28
        space.shading.color_type='MATERIAL'
s.cycles.samples=c['samples']
s.cycles.max_bounces=2
s.render.resolution_x=1280
s.render.resolution_y=960
assert markers=={o.name:tuple(o.location) for o in s.objects if o.type=='EMPTY'}
bpy.context.view_layer.update()
for key in ('NPC_OPERATOR','OPERATOR_ROOM','PUMP_HALL','STATION_ENTRANCE','YARD_INTERACTION_A','YARD_INTERACTION_B'):
    o=s.objects['MARKER_'+key]
    ok,p,_,_,obj,_=s.ray_cast(bpy.context.evaluated_depsgraph_get(),o.location+Vector((0,0,1.6)),Vector((0,0,-1)),distance=2)
    assert ok and abs(p.z-o.location.z)<.2,(key,obj.name,p)
    o.location.z=p.z+.015
    print(key,obj.name,p.z)
print('Station collections',[(g.name,len(g.objects)) for g in collections.values()])
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'output'/c['result']))


