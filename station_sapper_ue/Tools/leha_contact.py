"""Evaluate the exported skin, not just ankle targets, and estimate physical sole contact slip in cm."""
import json,struct
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[1]
src=root/'Art/Parallel48/Cast'
def measure(role):
 f=(src/role/(role+'.glb')).open('rb');f.seek(12)
 doc=json.loads(f.read(struct.unpack('<II',f.read(8))[0]));f.read(8);raw=f.read()
 def arr(i):
  a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
  return np.frombuffer(raw,{5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],offset=v['byteOffset'],count=v['byteLength']//(2 if a['componentType']==5123 else 4)).reshape(a['count'],-1)
 attrs=doc['meshes'][0]['primitives'][0]['attributes']
 pos,ids,w=[arr(attrs[k]) for k in ['POSITION','JOINTS_0','WEIGHTS_0']]
 sk=doc['skins'][0]
 ibm=arr(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 nodes=doc['nodes'];bones=sk['joints']
 pa={j:i for i,node in enumerate(nodes) for j in node.get('children',[])}
 count=len(bones)
 rates=json.loads((src/'Stride.json').read_text())
 low=pos[:,1]<.074
 signs=pos[low,0]>0
 sel=ids[low];weights=w[low]
 points=np.column_stack([pos[low],np.ones(low.sum())])
 for clip in doc['animations']:
  act=clip['name']
  c={ (ch['target']['node'],ch['target']['path']):arr(clip['samplers'][ch['sampler']]['output']) for ch in clip['channels'] }
  frames=len(c[1,'translation'])
  t=np.broadcast_to(np.eye(4),(frames,count+1,4,4)).copy()
  for j in bones:
   x,y,z,q=c[j,'rotation'].T
   rot=np.stack((1-2*(y*y+z*z),2*(x*y-z*q),2*(x*z+y*q),2*(x*y+z*q),1-2*(x*x+z*z),2*(y*z-x*q),2*(x*z-y*q),2*(y*z+x*q),1-2*(x*x+y*y)),axis=1)
   t[:,j,:3,:3]=rot.reshape(-1,3,3)
   t[:,j,:3,3]=c.get((j,'translation'),nodes[j]['translation'])
   t[:,j]=t[:,pa[j]]@t[:,j]
  boneskin=t[:,1:]@ibm
  vel=np.array([-1 if 'Left' in act else 1 if 'Right' in act else 0,0,1 if act=='Back' else 0 if 'Left' in act or 'Right' in act else -1])*rates.get(act,0)/30
  world=np.array([np.einsum('nkij,nk,nj->ni',frame[sel],weights,points)[:,:3]*100 for frame in boneskin])
  floor=-51.4 if role=='Watchman' else 0
  z=world[:,:,1]-floor
  mins=np.stack([z[:,signs==b].min(axis=1) for b in [True,False]])
  heights=mins.min(axis=0)
  speed=np.linalg.norm((np.diff(world,axis=0)+vel)[:,:,[0,2]],axis=2)
  stable=(z[:-1]<2.5)&(z[1:]<2.5)
  mid=np.median(speed[stable]) if stable.any() else -1
  print(role,act,'sole cm min/median/max',np.percentile(heights,[0,50,100]).round(2),'median drift cm/frame',round(mid,3),'loop cm',round(float(np.max(np.linalg.norm(world[0]-world[-1],axis=1))),3))
for k in ('Alexey_Medic','Bato','Watchman','Andrey'):measure(k)
