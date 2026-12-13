"""Run in Blender with the saved blockout open."""
import bpy, json, pathlib, numpy as np
from mathutils import Vector
s=bpy.context.scene
c=json.loads((pathlib.Path(__file__).resolve().parents[1]/'config/level_config.json').read_text('utf-8-sig'))
deps=bpy.context.evaluated_depsgraph_get()
assert len([o for o in s.objects if o.type=='CAMERA'])==6
for key,(x,y) in c['markers'].items():
    o=s.objects[key if key=='MAIN_DANGER_ASCENT' else 'MARKER_'+key]
    assert o.type=='EMPTY' and tuple(o.location[:2])==(x,y)
    hit,p,_,_,obj,_=s.ray_cast(deps,o.location+Vector((0,0,1)),Vector((0,0,-1)),distance=2)
    print(key,obj.name if hit else 'MISS',round(o.location.z-p.z,3))
step=c['step']
v=s.objects['Watershed'].data.vertices
xyz=np.empty(3*len(v),'f')
v.foreach_get('co',xyz)
x,y,z=xyz.reshape(-1,round(c['size'][0]/step)+1,3).transpose(2,0,1)
for key,r in [('INTERACTION_A',3),('INTERACTION_B',5),('TUTORIAL',3),('MAIN_DANGER_ASCENT',2),('OPTIONAL_INTERACTION',2),('STATION_APPROACH',2)]:
    a,b=c['markers'][key]
    print(key,'radius',r,'terrain dz',np.ptp(z[(x-a)**2+(y-b)**2<=r*r]))

