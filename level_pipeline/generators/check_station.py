"""Check the two saved files, without changing either of them."""
from pathlib import Path
import bpy, hashlib, json
from mathutils import Vector
import numpy as np
root=Path(__file__).resolve().parents[1]
c=json.loads((root/'config/station.json').read_text('utf-8-sig'))
def read(key):
    bpy.ops.wm.open_mainfile(filepath=str(root/'output'/c[key]))
    scene=bpy.context.scene
    points=scene.objects['Watershed'].data.vertices
    xyz=np.empty(len(points)*3,'f')
    points.foreach_get('co',xyz)
    return hashlib.sha256(xyz.tobytes()).hexdigest(),{o.name:tuple(o.location[:2]) for o in scene.objects if o.type=='EMPTY'}
a=read('source')
b=read('result')
assert a==b
s=bpy.context.scene
print('Terrain and marker XY unchanged',a[0],len(a[1]))
assert len([g for g in bpy.data.collections if g.name.startswith('STATION_')])==11
assert len([o for o in s.objects if o.type=='CAMERA' and o.name.startswith('V2_')])==6
deps=bpy.context.evaluated_depsgraph_get()
for key in ('NPC_OPERATOR','OPERATOR_ROOM','PUMP_HALL','STATION_ENTRANCE','YARD_INTERACTION_A','YARD_INTERACTION_B'):
    loc=s.objects['MARKER_'+key].location
    contacts=set()
    radius=1.35 if 'YARD' in key or 'NPC' in key else .28
    for i in range(-4,5):
        for j in range(-4,5):
            if i*i+j*j>16:continue
            hit,p,_,_,o,_=s.ray_cast(deps,loc+Vector((i*radius/4,j*radius/4,1.75)),Vector((0,0,-1)),distance=2.2)
            if not hit or p.z-loc.z>.16:contacts.add(o.name if hit else 'missing floor')
    print(key,'radius',radius,'obstructions',contacts)

