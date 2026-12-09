"""Pull the current blockout camera back 5 metres without changing its angle."""
from pathlib import Path
import bpy,json,hashlib,struct,shutil
from mathutils import Matrix
P=Path(__file__).resolve().parents[1]/'experiments/reference_layout'
source=P/'cleared_blockout.blend'
backup=P/'cleared_blockout_before_camera.blend'
if not backup.exists():shutil.copy2(source,backup)
bpy.ops.wm.open_mainfile(filepath=str(source))
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene;cam=scene.camera
def signature():
    h=hashlib.sha256()
    for ob in sorted((o for o in scene.objects if o!=cam),key=lambda o:o.name):
        h.update(ob.name.encode())
        for row in ob.matrix_world:
            for x in row:h.update(struct.pack('<f',x))
        if ob.type=='MESH':
            for v in ob.data.vertices:
                for x in v.co:h.update(struct.pack('<f',x))
            for p in ob.data.polygons:h.update(str(tuple(p.vertices)).encode())
    return h.hexdigest()
before=signature();position=cam.location.copy();rotation=cam.matrix_world.to_3x3().copy();lens=cam.data.lens
cam.location+=cam.matrix_world.to_3x3().col[2]*5.0
bpy.context.view_layer.update()
assert abs((cam.location-position).length-5)<1e-4
assert cam.matrix_world.to_3x3()==rotation and cam.data.lens==lens
assert signature()==before
new_position=cam.location.copy()
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.wm.open_mainfile(filepath=str(source));scene=bpy.context.scene;cam=scene.camera
assert signature()==before and (cam.location-new_position).length<1e-5
assert cam.matrix_world.to_3x3()==rotation and cam.data.lens==lens
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
metadata=json.loads((P/'camera.json').read_text())
metadata.update(blender_camera_world=[list(row) for row in cam.matrix_world],godot_camera_world_rows=[list(row) for row in conversion@cam.matrix_world])
(P/'cleared_camera.json').write_text(json.dumps(metadata,indent=2))
report={'distance_m':5,'camera_before':list(position),'camera_after':list(cam.location),'angle_unchanged':True,'lens_unchanged':True,'all_other_objects_and_meshes_unchanged':True,'scene_hash_before':before,'scene_hash_after':signature()}
(P/'camera_pullback_audit.json').write_text(json.dumps(report,indent=2))
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for d in prefs.devices:d.use=d.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.cycles.samples=24;scene.render.resolution_percentage=100
scene.render.filepath=str(P/'renders/cleared_view_wider.png');bpy.ops.render.render(write_still=True)
print('CAMERA_PULLED_BACK '+json.dumps(report))
