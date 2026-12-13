import sys,json,pathlib,bpy
root=pathlib.Path(__file__).resolve().parent
sys.path.insert(0,str(root/'generators'))
import terrain,architecture,environment,rocks
from core import *
c=json.loads((root/'config/level_config.json').read_text('utf-8-sig'))
random.seed(c['seed'])
base=root/'output/baseline/old_pumping_station_blockout.blend'
if base.exists():
    bpy.ops.wm.open_mainfile(filepath=str(base))
    for group in ('Terrain','Ruins','Grove','Outcrops','Scale'):
        for obj in list(bpy.data.collections[group].objects):
            bpy.data.objects.remove(obj,do_unlink=True)
    collections.update({g.name:g for g in bpy.data.collections})
    bpy.data.objects['05_station'].name='06_station'
    bpy.data.orphans_purge(do_recursive=True)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.unit_settings.system='METRIC'
terrain.build(c,mesh)
if not base.exists(): architecture.build(c)
rocks.build()
environment.build()
architecture.zones(c)
for name,(x,y) in c['markers'].items():
    key=name if name=='MAIN_DANGER_ASCENT' else 'MARKER_'+name
    o=bpy.data.objects.get(key) or link('Markers',bpy.data.objects.new(key,None))
    offsets={'PUMP_HALL':.2,'OPERATOR_ROOM':.2,'INTERACTION_B':.08,
             'OPTIONAL_INTERACTION':.05,'STATION_ENTRANCE':.05,
             'YARD_INTERACTION_A':.045,'YARD_INTERACTION_B':.045,'NPC_OPERATOR':.045}
    o.location=x,y,ground(x,y)+offsets.get(name,0)+.015
    o.empty_display_type='ARROWS'
for name,x,y,z,w,a,b in c['views']:
    cam=bpy.data.objects.get(name) or link('Views',bpy.data.objects.new(name,bpy.data.cameras.new(name)))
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
sun=bpy.data.objects.get('Afternoon') or link('Views',bpy.data.objects.new('Afternoon',bpy.data.lights.new('Afternoon','SUN')))
sun.data.energy=3.4
sun.data.angle=.13
sun.rotation_euler=Vector((.85,.54,-1)).to_track_quat('-Z','Y').to_euler()
s.world=s.world or bpy.data.worlds.new('Sky')
s.world.use_nodes=True
s.world.node_tree.nodes.get('Background').inputs[0].default_value=(.53,.62,.75,1)
s.render.engine='CYCLES'
s.cycles.samples=5
s.cycles.max_bounces=1
s.cycles.use_denoising=True
s.render.resolution_x=1280
s.render.resolution_y=960
s.render.resolution_percentage=100
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'output/old_pumping_station_blockout.blend'))





