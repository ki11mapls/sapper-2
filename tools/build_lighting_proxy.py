"""Low-polygon lighting/depth volumes for a fixed-camera painted level.
The drawing carries detail. No texture regeneration, bevels or ornamental geometry.
"""
from pathlib import Path
import bpy,sys,math,json,shutil,hashlib
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
from blender_mesh_utils import box,cylinder,mesh_obj
SRC=ROOT/'experiments/metric_marsh_v03';OUT=ROOT/'experiments/lighting_proxy'
OUT.mkdir(exist_ok=True);(OUT/'.gdignore').touch()
bpy.ops.wm.open_mainfile(filepath=str(SRC/'marsh_metric.blend'))
bpy.context.preferences.filepaths.file_preview_type='NONE';scene=bpy.context.scene
def triangles():
    total=0
    for ob in scene.objects:
        if ob.type=='MESH':ob.data.calc_loop_triangles();total+=len(ob.data.loop_triangles)
    return total
before=triangles();before_meshes=sum(o.type=='MESH' for o in scene.objects)
M=bpy.data.materials
truck=bpy.data.objects['03_Truck'];forest=bpy.data.objects['10_Forest']
terrain=bpy.data.objects['Continuous sculpted terrain']
water=bpy.data.objects['Marsh water']
# Keep only broad physical surfaces and the glazing that closes their light volume.
for ob in list(scene.objects):
    if ob.type!='MESH':continue
    retain=(bool(ob.get('collision')) or ob.name.startswith(('Sloping windscreen','Window','Cab side glass','Marker cloth','Marker stake','Marking cord')) or ob==water)
    if ob.parent==truck or ob.parent==forest or ob==terrain or ob.name.startswith('Parallel corrugated roof'):retain=False
    if not retain:bpy.data.objects.remove(ob,do_unlink=True);continue
    for modifier in list(ob.modifiers):ob.modifiers.remove(modifier)
    if len(ob.data.polygons)>24:
        modifier=ob.modifiers.new('Broad surface simplification','DECIMATE');modifier.ratio=.26
        bpy.context.view_layer.objects.active=ob;bpy.ops.object.modifier_apply(modifier=modifier.name)
    if ob.get('collision'):ob['collision_shape']='box'
def B(n,p,d,m,parent=None,collision=False):
    ob=box(n,p,d,M[m],parent,0,collision)
    if collision:ob['collision_shape']='box'
    return ob
def C(n,a,b,r,m,parent=None,sides=8,tip=None,collision=False):
    ob=cylinder(n,a,b,r,M[m],parent,sides,tip,collision)
    if collision:ob['collision_shape']='box'
    return ob
def ground(x,y):
    bank=x-(-7.1+.7*math.sin(y*.23)+.035*y)
    if bank<-.55:return -.35
    if bank<.35:return -.35+(bank+.55)/.90*.35
    return .015*math.sin(x*2.7)*math.sin(y*3.1)+.012*math.sin(y*.9)
# Terrain needs a modest surface mesh; all other collisions are primitive boxes.
n=24;v=[];f=[]
for j in range(n+1):
    for i in range(n+1):
        x=-20+i*40/n;y=-20+j*40/n;v.append((x,y,ground(x,y)))
for j in range(n):
    for i in range(n):
        a=j*(n+1)+i;f.append((a,a+1,a+n+2,a+n+1))
terrain=mesh_obj('Low resolution ground',v,f,M['Earth'],collision=True)
terrain['collision_shape']='terrain'
# One sloping slab, not seven corrugated metal meshes.
s=json.loads((SRC/'scene_spec.json').read_text());station=bpy.data.objects['02_Pump_station']
w=(s['station']['width']+.44)/2;d=(s['station']['depth']+.44)/2
v=[(x,y,3.22+.045*y+dz) for dz in [0,-.04] for x,y in [(-w,-d),(w,-d),(w,d),(-w,d)]]
roof=mesh_obj('Roof light volume',v,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],M['RoofSteel'],station)
# Truck: broad hulls and six low-sided wheels; about 300 triangles in total.
B('Truck chassis',(0,.0,.80),(1.2,6.6,.24),'Iron',truck)
B('Truck cab volume',(0,-1.05,1.73),(2.18,1.50,1.50),'Olive',truck)
v=[(-.74,-3.15,1.12),(.74,-3.15,1.12),(.84,-1.8,1.12),(-.84,-1.8,1.12),(-.74,-3.15,1.66),(.74,-3.15,1.66),(.84,-1.8,1.80),(-.84,-1.8,1.80)]
mesh_obj('Truck bonnet volume',v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],M['Olive'],truck)
B('Truck bed floor',(0,1.67,1.30),(2.5,3.6,.22),'DarkOlive',truck)
for sign in [-1,1]:
    B('Truck bed side',(sign*1.22,1.67,1.83),(.07,3.6,.88),'Olive',truck)
    B('Truck front wing',(sign*1.02,-2.94,1.15),(.47,.46,.39),'Olive',truck)
    for y in [-2.28,1.07,2.32]:C('Truck wheel volume',(sign*.91-.20,y,.56),(sign*.91+.20,y,.56),.56,'Rubber',truck,10)
for y in [-.13,3.47]:B('Truck bed end',(0,y,1.83),(2.5,.07,.88),'Olive',truck)
B('Truck bumper',(0,-3.42,.70),(2.5,.2,.18),'Iron',truck)
collider=B('Truck collision hull',(0,0,1.15),(2.5,7.04,1.9),'Iron',truck,True)
collider['collision_only']=True
truck_tris=0
for ob in truck.children:
    if ob.type=='MESH' and not ob.get('collision_only'):
        ob.data.calc_loop_triangles();truck_tris+=len(ob.data.loop_triangles)
# Forest shadows are coarse crown volumes. No leaves, roots, needles or tiny twigs.
trees=[(-7.2,-4.5,8.2),(-6.5,.1,8.8),(-5.8,8.2,8.5),(-.2,9.8,7.6),(7.2,8,8),(10,-4,9),(-11,9,8),(-9,11,10),(-6,12,9),(-2,12,10),(3,12,9),(8,11,10),(11,7,10),(12,2,9),(11,-5,10),(10,-10,10)]
for i,(x,y,h) in enumerate(trees):
    z=ground(x,y)
    C('Trunk light volume',(x,y,z),(x,y,z+h),.14 if i<6 else .20,'Bark' if i<6 else 'Timber',forest,6,.035,True)
    if i>=6:
        for j in range(4):
            low=z+h*(.18+j*.17);length=h*.30;radius=(1.8-j*.35)
            C('Conifer crown volume',(x,y,low),(x,y,low+length),radius,'Pine',forest,7,.06)
    else:
        for j in range(3):
            a=i+j*2.4;px=x+math.cos(a)*.5;py=y+math.sin(a)*.5
            C('Sparse crown light volume',(px,py,z+h*(.46+j*.14)),(px+.2,py,z+h*(.68+j*.14)),.70,'Leaf',forest,6,.25)
# Keep the actual picture, camera and placement; changing detail does not require image generation.
for name in ['camera.json','scene_spec.json']:shutil.copy2(SRC/name,OUT/name)
shutil.copytree(SRC/'art',OUT/'art',dirs_exist_ok=True)
art=json.loads((OUT/'art/provenance.json').read_text());art['lighting_geometry']='../environment.glb';art['original_geometry_source']='../../metric_marsh_v03/marsh_metric.blend'
art['original_geometry_sha256']=art.pop('geometry_sha256')
(OUT/'art/provenance.json').write_text(json.dumps(art,indent=2))
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
after=triangles()
report={'purpose':'low-poly lighting, depth and collision proxy; visual detail lives in the unchanged painting','source_triangles':before,'proxy_triangles':after,'truck_triangles':truck_tris,'source_meshes':before_meshes,'proxy_meshes':sum(o.type=='MESH' for o in scene.objects),'collision_meshes':sum(bool(o.get('collision')) for o in scene.objects if o.type=='MESH'),'primitive_collisions':sum(o.get('collision_shape')=='box' for o in scene.objects),'terrain_collisions':1,'unchanged_art_sha256':hashlib.sha256((OUT/'art/map_v01.png').read_bytes()).hexdigest()}
assert after<6000 and truck_tris<500,report
(OUT/'build_report.json').write_text(json.dumps(report,indent=2))
print('LIGHTING_PROXY_READY '+json.dumps(report))
