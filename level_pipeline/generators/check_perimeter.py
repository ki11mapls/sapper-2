"""Compare accepted scene and expanded file without saving either."""
import bpy, hashlib, json
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[1]
c=json.loads((root/'config/perimeter.json').read_text('utf-8-sig'))
def read(key):
    bpy.ops.wm.open_mainfile(filepath=str(root/'output'/c[key]))
    return {o.name:tuple(map(tuple,o.matrix_world)) for o in bpy.context.scene.objects
        if not (o.name.startswith('Section') and o.name in bpy.data.collections['Terrain'].objects)}
def arrays(name):
    m=bpy.data.objects[name].data
    v=np.empty((len(m.vertices),3),'f')
    a=np.empty((len(m.vertices),4),'f')
    m.vertices.foreach_get('co',v.ravel())
    m.color_attributes['Ground'].data.foreach_get('color',a.ravel())
    return np.hstack([v,a])
old=read('source')
v=arrays('Watershed')
new=read('result')
assert all(new[k]==mat for k,mat in old.items())
assert np.array_equal(v,arrays('Watershed'))
m=v.reshape(449,641,7)
edge=np.concatenate((m[0,:-1],m[:-1,-1],m[-1,:0:-1],m[:0:-1,0]))
b=arrays('Valley BUFFER_ZONE')
f=arrays('Valley BACKGROUND_ZONE')
assert np.array_equal(edge,b[:2176])
assert np.array_equal(b[-544:],f[:544])
print('Verified',len(old),'unchanged transforms and',len(v),'unchanged terrain points and colors. Both seams exact.')
for name in ['PLAYABLE_ZONE','BUFFER_ZONE','BACKGROUND_ZONE']:
    g=bpy.data.collections[name]
    print(name,len(g.all_objects),'objects',sum(len(o.data.vertices) for o in g.all_objects if o.type=='MESH'),'vertices')

