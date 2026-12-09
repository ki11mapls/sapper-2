"""Reopen the delivered native scene and GLB, inspect geometry and a reversible edit."""
from pathlib import Path
import json, math
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]/'experiments/modelled_map/blender'

def bounds(objects):
    points=[o.matrix_world@Vector(v) for o in objects for v in o.bound_box]
    return [min(p[i] for p in points) for i in range(3)]+[max(p[i] for p in points) for i in range(3)]

bpy.ops.wm.open_mainfile(filepath=str(ROOT/'marsh_environment.blend'))
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
assert len(meshes)>1000
native=bounds(meshes)
assert bpy.context.scene.camera.name=='Camera_MATCH_REFERENCE'
assert bpy.context.scene.camera.data.type=='ORTHO'
assert bpy.context.scene.camera.data.background_images[0].image.packed_file is not None
tyres=[o for o in meshes if o.name.startswith('Tyre')]
assert len(tyres)==4
for tyre in tyres:
    assert abs(min((tyre.matrix_world@Vector(v)).z for v in tyre.bound_box))<.002
bench=next(o for o in meshes if o.name.startswith('Bench seat plank'))
original=bench.location.copy()
bench.location.z+=.01
bpy.context.view_layer.update()
assert abs(bench.location.z-original.z-.01)<1e-5
bench.location=original
bpy.context.view_layer.update()
assert (bench.location-original).length<1e-6
for obj in meshes:
    assert len(obj.data.vertices)>0 and len(obj.data.polygons)>0,obj.name
    assert all(math.isfinite(c) for v in obj.data.vertices for c in v.co),obj.name
native_count=len(meshes)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'environment.glb'))
exported=[o for o in bpy.context.scene.objects if o.type=='MESH']
assert len(exported)>=native_count
actual=bounds(exported)
assert max(abs(a-b) for a,b in zip(native,actual))<.08,(native,actual)
assert len(bpy.data.materials)>=20
report={'native_scene_reopened':True,'glb_reimported':True,'native_mesh_objects':native_count,'exported_mesh_objects':len(exported),'four_tyres_touch_ground':True,'reference_image_packed':True,'representative_edit_restored':True,'bounds_difference':max(abs(a-b) for a,b in zip(native,actual)),'materials':len(bpy.data.materials)}
(ROOT/'audit.json').write_text(json.dumps(report,indent=2)+'\n')
print('BLENDER_AUDIT_OK '+json.dumps(report))
