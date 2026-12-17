import bpy,json,math,sys
from pathlib import Path
from mathutils import Vector
import numpy as np
root=Path(__file__).resolve().parents[1]
base=root/'Saved/Parallel48/Leha'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root/'Saved/Scene/Sapper.glb'))
for o in bpy.context.scene.objects:
 if o.type=='ARMATURE':
  print('SAPPER',o.matrix_world,[a.name for a in bpy.data.actions],[(a.name,list(a.frame_range)) for a in bpy.data.actions],[(b.name,list(o.matrix_world@b.head_local)) for b in o.data.bones if b.name.endswith(('Hips','LeftFoot','LeftUpLeg','LeftToeBase'))])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=str(next((base/'van').glob('**/*.fbx'))),use_image_search=False)
o=next(o for o in bpy.context.scene.objects if o.type=='MESH')
p=np.empty(len(o.data.vertices)*3,dtype=np.float32)
o.data.vertices.foreach_get("co",p)
p=p.reshape((-1,3))@np.array(o.matrix_world)[:3,:3].T+np.array(o.matrix_world)[:3,3]
print('VAN',o.matrix_world,p.min(0),p.max(0))
for j in range(3):
 n=(p[:,j]-p[:,j].min())/np.ptp(p[:,j]);print(j,'MIN/MAX',*[([round(float(b),3) for b in f.min(0)],[round(float(b),3) for b in f.max(0)],len(f)) for f in (p[n<.015],p[n>.985])])
print('uv',len(o.data.uv_layers))
