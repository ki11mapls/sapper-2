import bpy,json,math,sys
from pathlib import Path
from mathutils import Vector
base=Path(__file__).resolve().parents[1]/'Saved/Parallel48/Leha'
def v(p):return [round(float(x),5) for x in p]
rows={}
for p in sorted(base.glob('**/*.fbx')):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.fbx(filepath=str(p), use_image_search=False,ignore_leaf_bones=False,automatic_bone_orientation=False)
 sc=bpy.context.scene
 x={'fps':sc.render.fps/sc.render.fps_base,'tex':[(i.name,list(i.size),bool(i.packed_file),i.filepath[:110]) for i in bpy.data.images],'meshes':[],'rigs':[]}
 for o in sc.objects:
  if o.type=='MESH':x['meshes'].append((o.name,len(o.data.vertices),len(o.data.polygons),v(o.dimensions),[m.name for m in o.data.materials],len(o.vertex_groups)))
  if o.type!='ARMATURE':continue
  ac=o.animation_data.action if o.animation_data else None
  obj={'name':o.name,'scale':v(o.scale),'rot':v(o.rotation_euler),'bones':[b.name for b in o.data.bones],'action':ac.name if ac else None,'range':v(ac.frame_range) if ac else [],'rest':{},'frames':[]}
  for b in o.data.bones:obj['rest'][b.name]=[v(o.matrix_world@b.head_local),v((o.matrix_world@b.matrix_local).to_quaternion())]
  if ac:
   for frame in range(round(ac.frame_range.x),round(ac.frame_range.y)+1):
    sc.frame_set(frame)
    obj['frames'].append({b.name:v(o.matrix_world@b.head) for b in o.pose.bones if any(b.name.endswith(n) for n in ('ToeBase','Hips','Foot','Head','Hand','UpLeg','Spine','LeftArm','RightArm'))})
  x['rigs'].append(obj)
 rows[p.stem]=x
 print('SCAN',p.stem,x['meshes'][:3],[(r['name'],len(r['bones']),r['bones'][:2],r['range'],r['scale']) for r in x['rigs']],x['fps'],len(x['tex']),flush=True)
 (base/'scan.json').write_text(json.dumps(rows,ensure_ascii=False),encoding='utf8')
