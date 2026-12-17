"""Remove only the former van from a copy of the large StationArt mesh. Keep all other triangles."""
import struct, numpy as np
from pathlib import Path
import json
f=Path('Saved/Scene/StationArt.glb').open('rb');f.seek(12)
doc=json.loads(f.read(struct.unpack('<II',f.read(8))[0]));f.read(8);raw=f.read()
def data(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
 dt=np.dtype({5121:'u1',5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']])
 cols={'VEC3':3,'SCALAR':1}[a['type']]
 return np.ndarray((a['count'],cols),dt,buffer=raw,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',cols*dt.itemsize),dt.itemsize))
new=bytearray(raw)
keep=[]
removed={}
for i,sub in enumerate(doc['meshes'][0]['primitives']):
 p=data(sub['attributes']['POSITION']);inds=data(sub['indices']).reshape(-1,3)
 a=p[inds].mean(1)
 mask=(abs(a[:,0]-23)<2.7)&(abs(a[:,2]+17)<1.38)&(abs(a[:,1]-2.15)<1.5)
 if mask.any():
  part=p[inds[mask].ravel()]
  assert np.all(part.min(0)>[20.65,.85,-18.34]) and np.all(part.max(0)<[25.31,3.28,-15.65])
  removed[i]=int(mask.sum())
  if mask.all():continue
  trimmed=inds[~mask].reshape(-1)
  acc=doc['accessors'][sub['indices']]
  dataPart=trimmed.tobytes()
  acc.update(bufferView=len(doc['bufferViews']),byteOffset=0,count=len(trimmed),min=[int(trimmed.min())],max=[int(trimmed.max())])
  doc['bufferViews'].append(dict(buffer=0,byteOffset=len(new),byteLength=len(dataPart),target=34963))
  new.extend(dataPart);new.extend(b'\0'*(-len(new)%4))
 keep.append(sub)
assert removed=={3:6400,4:1296,7:8768,8:10400,15:672,16:2656,17:472,18:712}
print('Removed',sum(removed.values()),'sections left',len(keep))
mapping={}
for i,mat in enumerate(doc['materials']):
 slot='Keep_'+str(i)
 mapping[slot]=mat.get('name','StationArt_material_'+str(i))
 mat.clear();mat['name']=slot
doc['meshes'][0]['primitives']=keep
doc['buffers'][0]['byteLength']=len(new)
header=json.dumps(doc,separators=(',',':')).encode();header+=b' '*(-len(header)%4)
out=Path('Art/Parallel48/Cast')
(out/'Slots.json').write_text(json.dumps(mapping,indent=2))
with (out/'ArtKeep.glb').open('wb') as f:
 f.write(struct.pack('<III',0x46546C67,2,len(header)+len(new)+28))
 f.write(struct.pack('<II',len(header),0x4E4F534A));f.write(header)
 f.write(struct.pack('<II',len(new),0x004E4942));f.write(new)
