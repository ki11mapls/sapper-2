"""Move only the camera; assert all scene objects and mesh data are unchanged."""
from pathlib import Path
import bpy,json,hashlib,math,shutil,struct,sys
from mathutils import Vector,Matrix
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'experiments/lighting_proxy'
bpy.ops.wm.open_mainfile(filepath=str(P/'marsh_metric.blend'))
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene;cam=scene.camera
backup=P/'camera_before.json'
if not backup.exists():shutil.copy2(P/'camera.json',backup)
# This is the unchanged old drawing's projection, not the new camera projection.
if not (P/'art/camera.json').exists():shutil.copy2(backup,P/'art/camera.json')
def signature():
    h=hashlib.sha256()
    for ob in sorted((o for o in scene.objects if o!=cam),key=lambda o:o.name):
        h.update(ob.name.encode());h.update(str(ob.type).encode())
        for row in ob.matrix_world:
            for x in row:h.update(struct.pack('<f',x))
        h.update(str(list(ob.items())).encode())
        if ob.type=='MESH':
            for v in ob.data.vertices:
                for x in v.co:h.update(struct.pack('<f',x))
            for p in ob.data.polygons:h.update(str(tuple(p.vertices)).encode())
            h.update(str([m.name if m else None for m in ob.data.materials]).encode())
    return h.hexdigest()
before=signature();protected={f:hashlib.sha256((P/f).read_bytes()).hexdigest() for f in ['environment.glb','art/map_v01.png','scene_spec.json']}
# Front-facing reference comparison. Camera-only changes cannot repair differing
# relative object headings in the original scene assembly.
cam.location=(-8,-28,23);target=Vector((-.3,1.3,.7))
if '--' in sys.argv:
    values=sys.argv[sys.argv.index('--')+1:]
    if len(values)==6:cam.location=tuple(map(float,values[:3]));target=Vector(tuple(map(float,values[3:])))
cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
bpy.context.view_layer.update();assert signature()==before
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
metadata=json.loads(backup.read_text())
metadata.update(blender_camera_world=[list(row) for row in cam.matrix_world],godot_camera_world_rows=[list(row) for row in conversion@cam.matrix_world],target=list(target),art_reference_camera='art/camera.json')
(P/'camera_angle.json').write_text(json.dumps(metadata,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(P/'marsh_metric.blend'))
assert signature()==before
assert all(hashlib.sha256((P/f).read_bytes()).hexdigest()==sha for f,sha in protected.items())
(P/'camera_change.json').write_text(json.dumps({'only_camera_changed':True,'non_camera_scene_hash_before':before,'non_camera_scene_hash_after':signature(),'unchanged_files':protected,'camera_position':list(cam.location),'target':list(target),'lens_mm':cam.data.lens},indent=2))
# Render settings are temporary and are deliberately not saved to the native scene.
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for d in prefs.devices:d.use=d.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.cycles.samples=24;scene.render.resolution_percentage=80
for ob in scene.objects:
    if ob.get('collision_only'):ob.hide_render=True
preview=P/'renders';preview.mkdir(exist_ok=True)
scene.render.filepath=str(preview/'camera_angle.png');bpy.ops.render.render(write_still=True)
print('CAMERA_ONLY_READY '+str(scene.render.filepath))
