import sys,json,pathlib,bpy
root=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(root/'generators'))
import terrain,architecture,environment,rocks
from core import *
c=json.loads((root/'config/level_config.json').read_text('utf-8-sig'))
random.seed(c['seed'])
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.unit_settings.system='METRIC'
terrain.build(c,mesh)
architecture.build(c)
rocks.build()
environment.build()
for name,(x,y) in c['markers'].items():
    o=link('Markers',bpy.data.objects.new('MARKER_'+name,None))
    o.location=x,y,ground(x,y)+(.2 if name in ['PUMP_HALL','OPERATOR_ROOM'] else .03)
    o.empty_display_type='ARROWS'
for name,x,y,z,w,a,b in c['views']:
    cam=link('Views',bpy.data.objects.new(name,bpy.data.cameras.new(name)))
    cam.data.type='ORTHO'
    cam.data.ortho_scale=w
    cam.data.clip_end=600
    cam.rotation_euler=(radians(90-b),0,radians(a))
    cam.location=Vector((x,y,z))+cam.rotation_euler.to_matrix()@Vector((0,0,300))
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active
        space.region_3d.view_location=(100,70,12)
        space.region_3d.view_distance=180
        space.shading.color_type='VERTEX'
s.camera=bpy.data.objects['02_relief']
sun=link('Views',bpy.data.objects.new('Afternoon',bpy.data.lights.new('Afternoon','SUN')))
sun.data.energy=3.4
sun.data.angle=.13
sun.rotation_euler=Vector((.85,.54,-1)).to_track_quat('-Z','Y').to_euler()
s.world=bpy.data.worlds.new('Sky')
s.world.use_nodes=True
s.world.node_tree.nodes.get('Background').inputs[0].default_value=(.53,.62,.75,1)
s.render.engine='CYCLES'
s.cycles.samples=8
s.cycles.max_bounces=1
s.cycles.use_denoising=True
s.render.resolution_x=1280
s.render.resolution_y=960
s.render.resolution_percentage=100
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'output/old_pumping_station_blockout.blend'))



