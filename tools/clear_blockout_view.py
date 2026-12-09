"""Clear the truck by translating whole trees; hide water without changing meshes."""
from pathlib import Path
import bpy,json,math,hashlib,struct
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
from bpy_extras.object_utils import world_to_camera_view
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'experiments/reference_layout'
bpy.ops.wm.open_mainfile(filepath=str(P/'reference_layout.blend'))
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene;cam=scene.camera
def mesh_hash(ob):
    h=hashlib.sha256()
    for v in ob.data.vertices:
        for x in v.co:h.update(struct.pack('<f',x))
    for p in ob.data.polygons:h.update(str(tuple(p.vertices)).encode())
    return h.hexdigest()
source={o.name:{'hash':mesh_hash(o),'scale':o.scale.copy(),'matrix':o.matrix_world.copy()} for o in scene.objects if o.type=='MESH'}
camera_before=cam.matrix_world.copy();lens_before=cam.data.lens
def indexed(prefix):
    return sorted([o for o in scene.objects if o.name==prefix or o.name.startswith(prefix+'.')],key=lambda o:0 if o.name==prefix else int(o.name.rsplit('.',1)[1]))
trunks=indexed('Trunk light volume');sparse=indexed('Sparse crown light volume');conifers=indexed('Conifer crown volume')
trees=[[t]+(sparse[i*3:i*3+3] if i<6 else conifers[(i-6)*4:(i-6)*4+4]) for i,t in enumerate(trunks)]
tree_names={o.name for tree in trees for o in tree}
def bvh(objects,delta=None):
    v=[];f=[]
    for ob in objects:
        start=len(v);v.extend(ob.matrix_world@p.co+(delta if delta is not None else Vector()) for p in ob.data.vertices)
        f.extend(tuple(start+i for i in p.vertices) for p in ob.data.polygons)
    return BVHTree.FromPolygons(v,f)
truck=[o for o in bpy.data.objects['03_Truck'].children if o.type=='MESH' and not o.get('collision_only')]
truck_tree=bvh(truck)
projected=[world_to_camera_view(scene,cam,o.matrix_world@v.co) for o in truck for v in o.data.vertices]
x0=max(0,min(p.x for p in projected));x1=min(1,max(p.x for p in projected));y0=max(0,min(p.y for p in projected));y1=min(1,max(p.y for p in projected))
eye=cam.matrix_world.translation;rot=cam.matrix_world.to_3x3();width=cam.data.sensor_width/cam.data.lens;aspect=scene.render.resolution_x/scene.render.resolution_y
rays=[]
for j in range(70):
    y=y0+(y1-y0)*(j+.5)/70
    for i in range(100):
        x=x0+(x1-x0)*(i+.5)/100
        direction=(rot@Vector(((x-.5)*width,(y-.5)*width/aspect,-1))).normalized()
        hit,normal,idx,distance=truck_tree.ray_cast(eye,direction)
        if hit is not None:rays.append((direction,distance))
def occlusion(objects,delta=None):
    tree=bvh(objects,delta);count=0
    for direction,truck_distance in rays:
        hit,normal,idx,distance=tree.ray_cast(eye,direction,truck_distance-.02)
        if hit is not None:count+=1
    return count
ground_tree=bvh([bpy.data.objects['Low resolution ground']])
right=cam.matrix_world.to_3x3().col[0].copy();right.z=0;right.normalize()
forward=-cam.matrix_world.to_3x3().col[2].copy();forward.z=0;forward.normalize()
changes=[]
for tree in trees:
    before=occlusion(tree)
    if not before:continue
    trunk=tree[0];corners=[trunk.matrix_world@v.co for v in trunk.data.vertices]
    foot=Vector((sum(p.x for p in corners)/len(corners),sum(p.y for p in corners)/len(corners),min(p.z for p in corners)))
    candidates=[]
    for side in [0,2,3,4,5,6,8,10,-3,-5]:
        for back in [0,2,4,6,8,12]:
            if side==0 and back==0:continue
            delta=right*side+forward*back
            newfoot=foot+delta;ground,*_=ground_tree.ray_cast(Vector((newfoot.x,newfoot.y,30)),Vector((0,0,-1)))
            if ground is None:continue
            delta.z=ground.z-foot.z
            # Keep trunks clear of the truck footprint and the shed walls.
            valid=True
            for root_name,w,d in [('03_Truck',1.8,4.0),('02_Pump_station',3.1,2.4)]:
                local=bpy.data.objects[root_name].matrix_world.inverted()@(foot+delta)
                if abs(local.x)<w and abs(local.y)<d:valid=False
            if not valid:continue
            cost=delta.length+.6*(side<0)
            candidates.append((cost,delta))
    chosen=None
    for cost,delta in sorted(candidates,key=lambda x:x[0]):
        if occlusion(tree,delta)==0:chosen=delta;break
    assert chosen is not None,'No unobstructed location for '+trunk.name
    for ob in tree:ob.matrix_world=Matrix.Translation(chosen)@ob.matrix_world
    bpy.context.view_layer.update()
    changes.append({'tree':trunk.name,'delta':list(chosen),'occluded_truck_samples_before':before,'after':occlusion(tree)})
water=bpy.data.objects['Marsh water'];water.location.x-=60;water.hide_render=True;water.hide_set(True)
for ob in scene.objects:
    if ob.get('collision_only'):
        ob.hide_render=True
        ob.display_type='WIRE'
allowed=tree_names|{water.name}
def validate():
    assert len(source)==sum(o.type=='MESH' for o in scene.objects)
    for name,old in source.items():
        ob=bpy.data.objects[name];assert mesh_hash(ob)==old['hash'],name+' mesh changed'
        assert (ob.scale-old['scale']).length<2e-5,name+' scale changed'
        if name not in allowed:assert all(abs(a-b)<2e-5 for ra,rb in zip(ob.matrix_world,old['matrix']) for a,b in zip(ra,rb)),name+' moved'
    assert all(abs(a-b)<1e-6 for ra,rb in zip(cam.matrix_world,camera_before) for a,b in zip(ra,rb))
    assert cam.data.lens==lens_before
validate()
assert sum(occlusion(tree) for tree in trees)==0
output=P/'cleared_blockout.blend'
bpy.ops.wm.save_as_mainfile(filepath=str(output))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'} and ob!=water:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(P/'cleared_environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
# Verify the actual delivered native file as well as the in-memory edit.
bpy.ops.wm.open_mainfile(filepath=str(output));scene=bpy.context.scene;cam=scene.camera;validate()
report={'source':'reference_layout.blend','output':output.name,'trees_moved':changes,'truck_ray_samples':len(rays),'tree_occlusion_after':0,'water_hidden':bpy.data.objects['Marsh water'].hide_render,'all_meshes_unchanged':True,'all_scales_unchanged':True,'camera_shed_truck_other_objects_unchanged':True,'painting_generated':False}
(P/'cleared_blockout_audit.json').write_text(json.dumps(report,indent=2))
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for d in prefs.devices:d.use=d.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU';scene.cycles.samples=24;scene.render.resolution_percentage=100
for ob in scene.objects:
    if ob.get('collision_only'):ob.hide_render=True
scene.render.filepath=str(P/'renders/cleared_view.png');bpy.ops.render.render(write_still=True)
print('CLEARED_BLOCKOUT_READY '+json.dumps(report))
