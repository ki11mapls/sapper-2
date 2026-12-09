"""Read the final Blender blockout and export runtime landmarks without editing it."""
from pathlib import Path
import bpy,json,hashlib,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
P=Path(__file__).resolve().parents[1]/'experiments/reference_layout'
bpy.ops.wm.open_mainfile(filepath=str(P/'cleared_blockout.blend'))
scene=bpy.context.scene;cam=scene.camera
terrain=bpy.data.objects['Low resolution ground']
bvh=BVHTree.FromPolygons([terrain.matrix_world@v.co for v in terrain.data.vertices],[tuple(p.vertices) for p in terrain.data.polygons])
def convert(p):return [p.x,p.z,-p.y]
def floor(p):
    hit,*_=bvh.ray_cast(Vector((p.x,p.y,30)),Vector((0,0,-1)))
    return hit.z if hit else 0
def screen(u,v):
    aspect=1920/1080;w=cam.data.sensor_width/cam.data.lens
    ray=(cam.matrix_world.to_3x3()@Vector(((u-.5)*w,(.5-v)*w/aspect,-1))).normalized()
    hit,*_=bvh.ray_cast(cam.location,ray)
    return hit if hit else cam.location+ray*(-cam.location.z/ray.z)
points={}
spawn=screen(.48,.68);spawn.z=floor(spawn)+.15;points['spawn']=convert(spawn)
def local(name,root,p,snap=False):
    point=bpy.data.objects[root].matrix_world@Vector(p)
    if snap:point.z=floor(point)+.05
    points[name]=convert(point)
local('porch','02_Pump_station',(.8,-2.12,2.4))
for name,p in [('wall_start',(-1.3,-3.0,0)),('wall_end',(-1.3,-1.0,0)),('door_start',(.8,-3.0,0)),('door_end',(.8,-.6,0))]:local(name,'02_Pump_station',p,True)
for name,p in [('door_clear_start',(.8,-2.6,0)),('door_clear_end',(.8,-1.7,0))]:local(name,'02_Pump_station',p,True)
for name,p in [('bench_start',(0,-1.25,0)),('bench_end',(0,.5,0))]:local(name,'04_Bench',p,True)
for name,p in [('truck_start',(0,-4.5,0)),('truck_end',(0,-2.8,0))]:local(name,'03_Truck',p,True)
# A reproducible lighting probe aimed at the large crate beside the shed.
crate=bpy.data.objects['Crate body 1'];centre=crate.matrix_world@Vector((0,0,0));box=[crate.matrix_world@Vector(v) for v in crate.bound_box]
target=Vector((centre.x,centre.y,(max(v.z for v in box)+min(v.z for v in box))/2))
station=bpy.data.objects['02_Pump_station'];outward=station.matrix_world.to_3x3()@Vector((0,-1,0));outward.normalize()
probe=target+outward*1.8;probe.z=floor(probe)+.05;points['torch_probe']=convert(probe);points['torch_target']=convert(target)
shore=[convert(screen(u,v)) for u,v in [(0,.50),(.055,.60),(.095,.68),(.11,.76),(.16,.84),(.20,.93),(.21,1.03)]]
meshes=[o for o in scene.objects if o.type=='MESH' and o.name!='Marsh water']
triangles=0
for ob in meshes:
    if ob.get('collision_only'):continue
    ob.data.calc_loop_triangles();triangles+=len(ob.data.loop_triangles)
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
config={'points':points,'shoreline':shore,'model':'cleared_environment.glb','camera':'cleared_camera.json','artwork':'art/6vcr_v01.png','collision_meshes':sum(bool(o.get('collision')) for o in meshes),'primitive_collisions':sum(o.get('collision_shape')=='box' for o in meshes),'terrain_collisions':1,'visual_triangles':triangles,'mesh_count':len(meshes),'artwork_sha256':sha(P/'art/6vcr_v01.png'),'geometry_sha256':sha(P/'cleared_environment.glb'),'camera_sha256':sha(P/'cleared_camera.json')}
(P/'runtime_layout.json').write_text(json.dumps(config,indent=2))
print('REFERENCE_RUNTIME_EXPORTED '+json.dumps({'points':points,'visual_triangles':triangles,'collision_meshes':config['collision_meshes']}))
