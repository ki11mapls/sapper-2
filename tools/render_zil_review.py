from pathlib import Path
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'experiments/metric_marsh_v03';RENDERS=OUT/'renders'
bpy.ops.wm.open_mainfile(filepath=str(OUT/'marsh_metric.blend'))
scene=bpy.context.scene;truck=bpy.data.objects['03_Truck'];cam=scene.camera
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for d in prefs.devices:d.use=d.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.cycles.samples=32
target=truck.matrix_world@Vector((0,-.1,1.3))
hidden=[]
for ob in scene.objects:
    if ob.type=='MESH' and ob not in truck.children_recursive and not ob.name.startswith('Continuous sculpted terrain'):
        hidden.append((ob,ob.hide_render));ob.hide_render=True
for name,local in [('02_truck_front',(7,-10,5.5)),('03_truck_rear',(7,10,5.5))]:
    cam.location=truck.matrix_world@Vector(local);cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.lens=62
    scene.render.resolution_percentage=80;scene.render.filepath=str(RENDERS/(name+'.png'));bpy.ops.render.render(write_still=True)
