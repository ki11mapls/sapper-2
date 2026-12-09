"""Match reference composition with rigid object poses. Never edit mesh coordinates."""
from pathlib import Path
import bpy,json,math,hashlib,struct,sys
import numpy as np
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[1];SRC=ROOT/'experiments/lighting_proxy';OUT=ROOT/'experiments/reference_layout'
OUT.mkdir(exist_ok=True);(OUT/'.gdignore').touch()
bpy.ops.wm.open_mainfile(filepath=str(SRC/'marsh_metric.blend'))
scene=bpy.context.scene;bpy.context.preferences.filepaths.file_preview_type='NONE'
def mesh_hash(ob):
    h=hashlib.sha256()
    for v in ob.data.vertices:
        for x in v.co:h.update(struct.pack('<f',x))
    for p in ob.data.polygons:h.update(str(tuple(p.vertices)).encode())
    return h.hexdigest()
source={o.name:{'hash':mesh_hash(o),'scale':list(o.scale),'basis_scale':list(o.matrix_world.to_scale())} for o in scene.objects if o.type=='MESH'}
W,H=1672,941;LENS=85;f=W*LENS/36
yaw=math.radians(25)
# A calmer long-lens perspective keeps real dimensions and avoids wide-angle stretching.
def camera_basis(pitch,dist):
    p=math.radians(pitch);back=np.array([math.sin(yaw)*math.cos(p),-math.cos(yaw)*math.cos(p),math.sin(p)])
    right=np.array([math.cos(yaw),math.sin(yaw),0]);up=np.cross(back,right);aim=np.array([0,1.3,.7]);eye=aim+back*dist
    return eye,right,up,back
pitch=38.;dist=47.;eye,right,up,back=camera_basis(pitch,dist)
def project(points):
    q=np.array(points)-eye;z=-q@back
    return np.column_stack((W/2+f*(q@right)/z,H/2-f*(q@up)/z))
def unproject(x,y,z=0):
    direction=right*((x-W/2)/f)+up*((H/2-y)/f)-back
    return eye+direction*((z-eye[2])/direction[2])
def transform(points,p):
    a=math.radians(p[2]);R=np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
    return np.array(points)@R.T+np.array([p[0],p[1],0])
def fit(points,pixels,start,bounds=None,weights=None):
    points=np.array(points);pixels=np.array(pixels);weights=np.ones(len(points)) if weights is None else np.array(weights)
    def residual(p):return ((project(transform(points,p))-pixels)*np.sqrt(weights[:,None])).ravel()
    p=np.array(start,dtype=float);damp=.1
    for k in range(120):
        r=residual(p);J=np.column_stack([(residual(p+np.eye(3)[i]*.002)-r)/.002 for i in range(3)])
        step=-np.linalg.solve(J.T@J+np.eye(3)*damp,J.T@r);q=p+step
        if bounds:q[2]=np.clip(q[2],*bounds)
        if np.linalg.norm(residual(q))<np.linalg.norm(r):p=q;damp=max(1e-5,damp*.6)
        else:damp*=4
        if np.linalg.norm(step)<1e-6:break
    return p,float(np.sqrt(np.mean(residual(p)**2)))
terrain=bpy.data.objects['Low resolution ground']
bvh=BVHTree.FromPolygons([terrain.matrix_world@v.co for v in terrain.data.vertices],[tuple(p.vertices) for p in terrain.data.polygons])
def ground(x,y):
    point,*_=bvh.ray_cast(Vector((x,y,30)),Vector((0,0,-1)))
    return point.z if point else 0
placements=[]
def pose(name,p,error=0):
    ob=bpy.data.objects[name];old=ob.matrix_world.copy()
    ob.matrix_world=Matrix.Translation(Vector((p[0],p[1],ground(p[0],p[1]))))@Matrix.Rotation(math.radians(p[2]),4,'Z')
    placements.append({'name':name,'position':list(ob.location),'yaw_degrees':float(p[2]),'landmark_error_pixels':error})
    return ob.matrix_world@old.inverted()
station_points=[[-2.6,-1.9,.12],[2.6,-1.9,.12],[-2.82,-2.12,3.125],[2.82,-2.12,3.125],[-2.82,2.12,3.51],[2.82,2.12,3.51]]
p,err=fit(station_points,[[282,354],[698,286],[279,163],[716,89],[215,94],[649,15]],[-4.5,4.5,40],(25,65),[1,1,1,1,.15,.15])
station_delta=pose('02_Pump_station',p,err)
# Props close to the shed initially follow the same rigid assembly transform.
for name in ['06_Leaning_pallet']:
    ob=bpy.data.objects[name];ob.matrix_world=station_delta@ob.matrix_world
p,err=fit([[0,-3.15,1.2],[0,3.47,1.83],[0,-1.05,2.48]],[[1490,248],[1255,112],[1370,118]],[4.1,5,65],(50,90))
pose('03_Truck',p,err)
p,err=fit([[-.95,0,.46],[.95,0,.46],[0,.28,.98]],[[1168,790],[1338,746],[1265,711]],[4.4,-3.7,45],(30,65))
pose('04_Bench',p,err)
p,err=fit([[-.625,-.06,1.25],[.625,-.06,1.25]],[[1402,664],[1505,632]],[6.5,-4.3,50],(30,75))
pose('08_Warning_sign',p,err)
# The existing fence and marker cord remain intact assemblies, without stretching rails.
fence_points=[[6.8,-6,0],[8.8,1.5,0],[6.8,-6,1.6],[8.8,1.5,1.6]]
p,err=fit(fence_points,[[1190,755],[1630,515],[1190,630],[1630,390]],[0,0,-5],(-35,35))
pose('07_Fence_and_warning_board',p,err)
flag_points=[[1.3,-8,0],[1.3,-5.4,0],[1.9,-2.9,0],[2.6,-.5,0],[3.2,1.6,0]]
p,err=fit(flag_points,[[890,785],[1055,680],[1200,595],[1360,515],[1475,445]],[0,0,0],(-35,35))
pose('09_Route_markers',p,err)
def place_foot(objects,pixel):
    bpy.context.view_layer.update()
    corners=[o.matrix_world@Vector(v) for o in objects for v in o.bound_box]
    foot=Vector(((min(p.x for p in corners)+max(p.x for p in corners))/2,(min(p.y for p in corners)+max(p.y for p in corners))/2,min(p.z for p in corners)))
    dest=unproject(*pixel);dest[2]=ground(dest[0],dest[1]);D=Matrix.Translation(Vector(dest)-foot)
    for ob in objects:ob.matrix_world=D@ob.matrix_world
for name,pixel in [('Crate body 0',(487,325)),('Crate body 1',(690,298)),('Crate body 2',(1145,310)),('Crate body 3',(1207,334)),('Oil drum 0',(445,358)),('Oil drum 1',(750,282))]:
    place_foot([bpy.data.objects[name]],pixel)
# Each tree's trunk and all of its crown volumes move together, with original sizes.
def indexed(prefix):
    return sorted([o for o in scene.objects if o.name==prefix or o.name.startswith(prefix+'.')],key=lambda o:0 if o.name==prefix else int(o.name.rsplit('.',1)[1]))
trunks=indexed('Trunk light volume');sparse=indexed('Sparse crown light volume');conifers=indexed('Conifer crown volume')
tree_pixels=[(142,920),(215,420),(780,320),(1090,310),(1570,380),(1640,925),(25,420),(150,320),(420,240),(845,265),(1030,245),(1515,315),(1690,500),(1730,700),(1700,940),(1810,1100)]
for i,(trunk,pixel) in enumerate(zip(trunks,tree_pixels)):
    members=[trunk]+(sparse[i*3:i*3+3] if i<6 else conifers[(i-6)*4:(i-6)*4+4])
    # Use trunk base as anchor, so crowns never independently move or deform.
    verts=[trunk.matrix_world@v.co for v in trunk.data.vertices];low=min(v.z for v in verts)
    foot=Vector((sum(v.x for v in verts)/len(verts),sum(v.y for v in verts)/len(verts),low))
    dest=unproject(*pixel);dest[2]=ground(dest[0],dest[1]);D=Matrix.Translation(Vector(dest)-foot)
    for ob in members:ob.matrix_world=D@ob.matrix_world
cam=scene.camera;cam.location=Vector(eye);cam.rotation_euler=(Vector((0,1.3,.7))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.lens=LENS
bpy.context.view_layer.update()
def validate():
    assert len(source)==sum(o.type=='MESH' for o in scene.objects)
    for name,old in source.items():
        ob=bpy.data.objects[name]
        assert mesh_hash(ob)==old['hash'],name+' vertices changed'
        assert max(abs(a-b) for a,b in zip(ob.scale,old['scale']))<2e-5,name+' scale changed'
        assert max(abs(a-b) for a,b in zip(ob.matrix_world.to_scale(),old['basis_scale']))<2e-5,name+' world proportions changed'
validate()
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
metadata=json.loads((SRC/'camera.json').read_text());metadata.update(lens_mm=LENS,vertical_fov_degrees=math.degrees(2*math.atan(36*(1080/1920)/(2*LENS))),blender_camera_world=[list(row) for row in cam.matrix_world],godot_camera_world_rows=[list(row) for row in conversion@cam.matrix_world])
(OUT/'camera.json').write_text(json.dumps(metadata,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'reference_layout.blend'))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
# Reopen the actual native deliverable before validating the no-distortion invariant.
bpy.ops.wm.open_mainfile(filepath=str(OUT/'reference_layout.blend'));scene=bpy.context.scene;cam=scene.camera;validate()
report={'mesh_count':len(source),'all_mesh_hashes_unchanged':True,'all_scales_unchanged':True,'all_world_proportions_unchanged':True,'allowed_operations':'rigid translations and rotations only','placements':placements,'painting_generated':False}
(OUT/'rigid_layout_audit.json').write_text(json.dumps(report,indent=2))
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for device in prefs.devices:device.use=device.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU';scene.cycles.samples=24;scene.render.resolution_percentage=100
for ob in scene.objects:
    if ob.get('collision_only'):ob.hide_render=True
renders=OUT/'renders';renders.mkdir(exist_ok=True)
scene.render.filepath=str(renders/'reference_view.png');bpy.ops.render.render(write_still=True)
print('RIGID_REFERENCE_LAYOUT_READY '+str(OUT))
