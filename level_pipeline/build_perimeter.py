import pathlib,sys,json,bpy
root=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(root/'generators'))
from perimeter import *
c=json.loads((root/'config/perimeter.json').read_text('utf-8-sig'))
bpy.ops.wm.open_mainfile(filepath=str(root/'output'/c['source']))
s=bpy.context.scene
random.seed(c['seed'])
organise(s)
land(c)
forest(c)
closure()
for n,x,y,z,w,a,b in c['views']:
    cam=link(PLAY,bpy.data.objects.new('V3_'+n,bpy.data.cameras.new(n)))
    cam.data.type='ORTHO'
    cam.data.ortho_scale=w
    cam.data.clip_end=1300
    cam.rotation_euler=(radians(90-b),0,radians(a))
    cam.location=Vector((x,y,z))+cam.rotation_euler.to_matrix()@Vector((0,0,600))
parent_zones()
s.camera=s.objects['V3_02_world']
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        sp=area.spaces.active
        sp.region_3d.view_location=(100,70,12)
        sp.region_3d.view_distance=215
        sp.clip_end=2000
s.cycles.samples=4
s.cycles.max_bounces=1
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'output'/c['result']))

