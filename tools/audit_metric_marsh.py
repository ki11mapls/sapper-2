"""Validate the saved metric scene and the actual GLB export in Blender."""
from pathlib import Path
import bpy, json, math, sys
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]/'experiments/metric_marsh'
if '--nature-v02' in sys.argv:
    ROOT=ROOT.with_name('metric_marsh_v02')
if '--zil-v03' in sys.argv:
    ROOT=ROOT.with_name('metric_marsh_v03')
SPEC=json.loads((ROOT/'scene_spec.json').read_text())
bpy.ops.wm.open_mainfile(filepath=str(ROOT/'marsh_metric.blend'))
scene=bpy.context.scene
checks=[]
def check(value,label):
    if not value:raise AssertionError(label)
    checks.append(label)
def bbox(objects):
    points=[o.matrix_world@Vector(p) for o in objects for p in o.bound_box]
    return [min(p[i] for p in points) for i in range(3)]+[max(p[i] for p in points) for i in range(3)]
meshes=[o for o in scene.objects if o.type=='MESH']
check(scene.unit_settings.system=='METRIC' and scene.unit_settings.scale_length==1,'metre-based scene')
check(scene.camera.data.type=='PERSP','one genuine perspective camera')
check(abs(scene.camera.data.lens-SPEC['camera']['lens_mm'])<.001,'camera uses the specified physical lens')
check(all((o.scale-Vector((1,1,1))).length<1e-6 for o in scene.objects),'no nonuniform object scaling')
tyres=[o for o in meshes if o.name.startswith('Tyre')]
expected_axles=SPEC['truck'].get('axle_positions')
check(len(tyres)==(6 if expected_axles else 4),'physical tyres agree with the vehicle specification')
for obj in tyres:check(abs(min((obj.matrix_world@Vector(p)).z for p in obj.bound_box))<.002,obj.name+' reaches ground level')
truck=bpy.data.objects['03_Truck']
local_y=sorted({round((truck.matrix_world.inverted()@o.matrix_world@(sum((v.co for v in o.data.vertices),Vector())/len(o.data.vertices))).y,4) for o in tyres})
if expected_axles:
    check(len(local_y)==3 and max(abs(a-b) for a,b in zip(local_y,expected_axles))<.001,'three axle positions agree with the ZIL wheelbase')
    check(abs(local_y[2]-local_y[1]-1.25)<.001,'ZIL rear tandem has a 1.25 metre spacing')
else:
    check(len(local_y)==2 and abs(local_y[1]-local_y[0]-SPEC['truck']['wheelbase'])<.001,'wheelbase agrees with vehicle dimensions')
for obj in [o for o in meshes if o.name.startswith('Parallel corrugated roof sheet')]:
    verts=obj.data.vertices;n=len(verts)//2
    spans=[verts[i+n].co-verts[i].co for i in range(n)]
    check(all((p-spans[0]).length<1e-5 for p in spans),'parallel roof generatrices: '+obj.name)
side=[o for o in meshes if o.name.startswith('Side wall')]
check(len(side)==2 and all(sum(v*v for v in o.rotation_euler)<1e-12 for o in side),'station walls have perpendicular local axes')
check(abs((side[1].location.x-side[0].location.x))+.18-SPEC['station']['width']<.001,'station width comes from metric specification')
check(SPEC['station']['door_width']-.075>.60 and SPEC['station']['door_height']-.075>1.8,'door has human-scale clearance')
check(all(all(math.isfinite(c) for v in o.data.vertices for c in v.co) for o in meshes),'all mesh coordinates are finite')
bench=bpy.data.objects['04_Bench'];plank=next(o for o in meshes if o.parent==bench and o.name.startswith('Bench seat slat'))
origin=bench.location.copy();before=plank.matrix_world.translation.copy()
bench.location.x+=.10;bpy.context.view_layer.update()
check(abs(plank.matrix_world.translation.x-before.x-.10)<1e-5,'hierarchy responds to a real edit')
bench.location=origin;bpy.context.view_layer.update()
check((plank.matrix_world.translation-before).length<1e-5,'representative edit is restored')
native_bounds=bbox(meshes);native_count=len(meshes);collision_count=sum(bool(o.get('collision')) for o in meshes)
camera=json.loads((ROOT/'camera.json').read_text())
check(camera['projection']=='perspective' and camera['units']=='metres','engine camera metadata describes the same projection')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'environment.glb'))
exported=[o for o in bpy.context.scene.objects if o.type=='MESH'];export_bounds=bbox(exported)
check(len(exported)>=native_count,'GLB reimport retains mesh components')
check(max(abs(a-b) for a,b in zip(native_bounds,export_bounds))<.06,'GLB reimport preserves dimensions')
check(sum(bool(o.get('collision')) for o in exported)==collision_count,'GLB retains physical-geometry tags')
report={'checks':len(checks),'failures':0,'results':checks,'source_meshes':native_count,'exported_meshes':len(exported),'collision_meshes':collision_count,'bounds_error':max(abs(a-b) for a,b in zip(native_bounds,export_bounds))}
(ROOT/'audit.json').write_text(json.dumps(report,indent=2)+'\n')
print('METRIC_AUDIT_OK '+json.dumps({k:v for k,v in report.items() if k!='results'}))
