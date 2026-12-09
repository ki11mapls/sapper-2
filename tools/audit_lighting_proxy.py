"""Check the actual exported light proxy, not the detailed art source."""
from pathlib import Path
import bpy,json,hashlib,math
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'experiments/lighting_proxy'
report=json.loads((P/'build_report.json').read_text());checks=[]
def check(ok,label):
    assert ok,label
    checks.append(label)
def meshes():return [o for o in bpy.context.scene.objects if o.type=='MESH']
def triangles():
    total=0
    for ob in meshes():ob.data.calc_loop_triangles();total+=len(ob.data.loop_triangles)
    return total
bpy.ops.wm.open_mainfile(filepath=str(P/'marsh_metric.blend'))
check(triangles()==report['proxy_triangles']<6000,'saved source meets the polygon budget')
check(report['truck_triangles']<500,'truck meets the lighting-only polygon budget')
check(not any(o.modifiers for o in meshes()),'no bevel/subdivision modifiers in the light proxy')
check(all(math.isfinite(x) for o in meshes() for v in o.data.vertices for x in v.co),'finite geometry')
check(bpy.context.scene.camera.data.type=='PERSP','original perspective camera is preserved')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(P/'environment.glb'))
check(triangles()==report['proxy_triangles'],'GLB retains the same low polygon count')
check(sum(bool(o.get('collision')) for o in meshes())==report['collision_meshes'],'GLB retains physical-shape tags')
check(sum(o.get('collision_shape')=='box' for o in meshes())==report['primitive_collisions'],'primitive collision tags are exported')
check(sum(bool(o.get('collision_only')) for o in meshes())==1,'truck collision hull stays separate from visual volumes')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
check(sha(P/'art/map_v01.png')==sha(ROOT/'experiments/metric_marsh_v03/art/map_v01.png'),'painting is unchanged')
check((P/'camera.json').read_bytes()==(ROOT/'experiments/metric_marsh_v03/camera.json').read_bytes(),'camera metadata is unchanged')
(P/'audit.json').write_text(json.dumps({'checks':len(checks),'failures':0,'results':checks},indent=2))
print('LIGHTING_PROXY_AUDIT: %d checks, 0 failures'%len(checks))
