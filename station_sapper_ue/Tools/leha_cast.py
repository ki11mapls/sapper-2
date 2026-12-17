"""Blender 5.3. Rebuild only the supplied cast. Output in metres, 30 Hz, with zero horizontal root travel.
All pose samples use Blender world space. Anatomical left is +X and forward is -Y.
Use a rest-relative quaternion per joint and a common world-aligned rest frame in the glTF skin.
"""
import bpy,json,math,sys,struct
from mathutils import Vector as V,Quaternion as Q,Matrix
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[1]
src=root/'Saved/Parallel48/Leha'
out=root/'Art/Parallel48/Cast'
out.mkdir(parents=True,exist_ok=True)
P='mixamorig_'
sides=('Left','Right')
I=Q((1,0,0,0))
R=Q((0,0,1),math.pi)
def key(s):return s.replace('mixamorig:','').replace('mixamorig_','')
def load(p):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 ctx=bpy.context
 if p.suffix=='.glb':
  ctx.scene.render.fps=30
  bpy.ops.import_scene.gltf(filepath=str(p))
 else:bpy.ops.import_scene.fbx(filepath=str(p), use_image_search=False, ignore_leaf_bones=False,automatic_bone_orientation=False)
 arm,=[o for o in ctx.scene.objects if o.type=='ARMATURE']
 return arm
def basis(arm):return {key(b.name):arm.matrix_world@b.matrix_local for b in arm.data.bones}
def sample(arm,run=False):
 world=basis(arm)
 orient=R if run else I
 scale=100 if world['Hips'].translation.z<.1 else 1
 rest={k:(orient@v.translation)*scale for k,v in world.items()}
 if run:arm.animation_data.action=bpy.data.actions['run']
 act=arm.animation_data.action
 length=round((act.frame_range.y-act.frame_range.x)*30/bpy.context.scene.render.fps)
 rows=[]
 for t in range(length+1):
  f=act.frame_range.x+(act.frame_range.y-act.frame_range.x)*t/length
  bpy.context.scene.frame_set(int(f),subframe=f-int(f))
  ang={};pt={}
  for b in arm.pose.bones:
   k=key(b.name); m=arm.matrix_world@b.matrix
   ang[k]=(orient@m.to_quaternion()@world[k].to_quaternion().inverted()@orient.inverted()).normalized()
   pt[k]=(orient@m.translation)*scale
  rows.append((pt,ang))
 return rest,rows
def prep(role):
 arm=load(next((src/'cast').glob('SK_'+role+'_*.fbx')))
 m,=[o for o in bpy.context.scene.objects if o.type=='MESH']
 dest=out/role;dest.mkdir(exist_ok=True)
 for im in bpy.data.images:
  if im.packed_file:
   name=im.name.split('_')[-1].split('.')[0]
   (dest/('T_'+role+'_'+name+'.png')).write_bytes(im.packed_file.data)
 rest,rows=sample(arm)
 parents={key(b.name):key(b.parent.name) if b.parent else None for b in arm.data.bones}
 geo=surface(m,list(parents))
 return rest,parents,geo,rows
def surface(m,names):
 d=m.data
 d.calc_loop_triangles()
 positions=[];normals=[];tex=[];weights=[];ids=[];indices=[];unique={}
 mat=m.matrix_world
 nm=mat.to_3x3().inverted().transposed()
 uv=d.uv_layers.active.data
 groups={g.index:names.index(key(g.name)) for g in m.vertex_groups if key(g.name) in names}
 for tri in d.loop_triangles:
  for il in tri.loops:
   iv=d.loops[il].vertex_index
   v=d.vertices[iv]
   u,t=uv[il].uv
   normal=nm@d.corner_normals[il].vector
   normal.normalize()
   ident=(iv,u,t,*[round(x,4) for x in normal])
   if ident not in unique:
    unique[ident]=len(positions)
    positions.append(vec(mat@v.co))
    normals.append(vec(normal))
    tex.append((u,1-t))
    items=sorted([(g.weight,groups[g.group]) for g in v.groups if g.group in groups],reverse=True)[:4]
    w=sum(z[0] for z in items)
    if w<1.e-6:items=[(1,0)];w=1
    items.extend([(0,0)]*(4-len(items)))
    weights.append([z[0]/w for z in items]);ids.append([z[1] for z in items])
   indices.append(unique[ident])
 return positions,normals,tex,weights,ids,indices
# Armature in original Station axes. Unity parent scale avoids centimetre factor inherited from FBX.
def vec(v):return (-v.x,v.z,v.y)
def quat(q):return (-q.x,q.z,q.y,q.w)
def fk(rest,parent,pose,hip):
 p={}
 for k,h in parent.items():p[k]=hip if h==None else p[h]+pose[h]@(rest[k]-rest[h])
 return p
def ik(rest,par,ang,hip,a,b,c,target,hint):
 pts=fk(rest,par,ang,hip)
 start=pts[a];v=target-start
 l=(rest[a]-rest[b]).length;r=(rest[b]-rest[c]).length
 axis=v.normalized()
 d=max(abs(l-r)+.001,min(l+r-.0004,v.length))
 cos=(l*l+d*d-r*r)/(2*d)
 pole=hint-hint.dot(axis)*axis
 if pole.length<.001:pole=axis.orthogonal()
 joint=axis*cos+pole.normalized()*math.sqrt(max(0,l*l-cos*cos))
 ang[a]=(rest[b]-rest[a]).rotation_difference(joint)
 ang[b]=(rest[c]-rest[b]).rotation_difference(axis*d-joint)
 return (start+axis*d-target).length
def smooth(v):
 x=max(0,min(1,v))
 return x*x*(3-2*x)
def sit(rest,par,rows):
 # Seat is the upper surface of the bench. Anchor the pelvis, bend both knees and plant boots at slab height.
 out=[]
 for p,a in rows:
  hip=V((p['Hips'].x*.10,-.014,.078+.12*(p['Hips'].z-.81)))
  a['Hips']=I.slerp(a['Hips'],.16)
  for s,sign in zip(sides,(1,-1)):
   foot=V((sign*.175,-.414 if sign>0 else -.364,-.390))
   ik(rest,par,a,hip,s+'UpLeg',s+'Leg',s+'Foot',foot,V((sign*.21,-1,.38)))
   for k in ('Foot','ToeBase'):a[s+k]=Q((0,0,1),sign*.086)
   pos=fk(rest,par,a,hip)
   palm=pos[s+'Hand']
   alpha=1-smooth((palm.z-.13)/.27)
   if alpha>0:
    goal=palm.lerp(V((sign*.195,-.342,.111)),alpha)
    ik(rest,par,a,hip,s+'Arm',s+'ForeArm',s+'Hand',goal,V((sign*.64,.6,-1)))
  out.append((hip,a))
 return out
def gait(rest,par,source,name,idle):
 other,rows=source
 def leg(r):return sum((r[a]-r[b]).length for a,b in [('LeftUpLeg','LeftLeg'),('LeftLeg','LeftFoot')])
 ratio=leg(rest)/leg(other)
 count=len(rows)-1
 travel=rows[-1][0]['Hips']-rows[0][0]['Hips'];travel.z=0
 if name=='Run' and travel.length<.4:
  # Previous run was authored in place. Estimate stride from the grounded part of the track.
  velocity=[]
  for s in sides:
   for (p,_),(q,_) in zip(rows,rows[1:]):
    if p[s+'ToeBase'].z<.075:velocity.append(q[s+'ToeBase'].y-p[s+'ToeBase'].y)
  dist=max(2.15,float(np.median(velocity))*count)
 else:dist=travel.length*ratio
 poses=[];errors=[]
 for i,(p,a) in enumerate(rows):
  footp={};hip=(p['Hips']-travel*(i/count))*ratio
  hip.z=rest['Hips'].z+(p['Hips'].z-other['Hips'].z)*ratio-.008
  ang={k:a.get(k,I).copy() for k in par}
  # Low-speed gait uses only the leg performance. Retain the protagonist's own neutral upper body.
  if name=='Careful':
   for k in par:
    if k!='Hips' and not any(k==s+t for s in sides for t in ('UpLeg','Leg','Foot','ToeBase','Toe_End')):
     ang[k]=idle[k].copy()
  for s in sides:
   ank=s+'Foot';toe=s+'ToeBase'
   aim=(p[ank]-travel*(i/count))*ratio
   aim.z=rest[ank].z+(p[ank].z-other[ank].z)*ratio
   flat=rest[toe].z-(ang[ank]@(rest[toe]-rest[ank])).z
   aim.z=max(aim.z,flat,rest[ank].z-.001)
   touch=min(p[toe].z-other[toe].z,p[ank].z-other[ank].z)
   if touch<.02:aim.z+=((max(flat,rest[ank].z))-aim.z)*(1-smooth(touch/.02))
   footp[s]=aim
  pts=fk(rest,par,ang,hip)
  lower=0.
  for s in sides:
   delta=pts[s+'UpLeg']-footp[s]
   span=(rest[s+'UpLeg']-rest[s+'Leg']).length+(rest[s+'Leg']-rest[s+'Foot']).length
   lower=max(lower,delta.z-math.sqrt(max(.01,(span-.002)**2-delta.x**2-delta.y**2)))
  hip.z-=min(.087,lower)
  for s,sign in zip(sides,(1,-1)):
   bend=(p[s+'Leg']-p[s+'UpLeg']).normalized()-(p[s+'Foot']-p[s+'Leg']).normalized()
   pole=V((sign*.13,-.30,0))+bend
   errors.append(ik(rest,par,ang,hip,s+'UpLeg',s+'Leg',s+'Foot',footp[s],pole))
  poses.append((hip,ang))
 # Close loop exactly. All clips start at mid-support of the right foot.
 poses[-1]=poses[0]
 print('CAST GAIT',name,'frames',count,'travel',round(dist,4),'cm/s',round(3000*dist/count,2),'maxIKmm',round(max(errors)*1000,1),flush=True)
 return poses,round(3000*dist/count,3)
def export(role,rest,par,geo,clips):
 nodes=[{'name':role,'children':[1,len(par)+1]}]
 bone=list(par)
 for k,h in par.items():
  local=rest[k]-rest[h] if h else rest[k]
  node={'name':P+k,'translation':vec(local)}
  children=[i+1 for i,c in enumerate(bone) if par[c]==k]
  if children:node['children']=children
  nodes.append(node)
 nodes.append({'name':'Body','mesh':0,'skin':0})
 data=bytearray();views=[];access=[]
 def add(x,kind,ty=5126):
  arr=np.array(x,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[ty])
  assert np.all(np.isfinite(arr))
  views.append(dict(buffer=0,byteOffset=len(data),byteLength=arr.nbytes))
  data.extend(arr.tobytes());data.extend(b'\0'*(-len(data)%4))
  acc=dict(bufferView=len(views)-1,componentType=ty,count=len(arr),type=kind)
  if ty==5126 and kind in ['VEC3','SCALAR']:
   acc.update(min=np.atleast_1d(np.min(arr,axis=0)).tolist(),max=np.atleast_1d(np.max(arr,axis=0)).tolist())
  access.append(acc)
  return len(access)-1
 ibm=[]
 for k in bone:
  m=np.eye(4);m[3,:3]=vec(-rest[k]);ibm.append(m.reshape(-1))
 skin={'name':role+'_Skin','skeleton':1,'joints':list(range(1,len(bone)+1)),'inverseBindMatrices':add(ibm,'MAT4')}
 pos,nor,uv,wei,ids,ix=geo
 prim={'attributes':{'POSITION':add(pos,'VEC3'),'NORMAL':add(nor,'VEC3'),'TEXCOORD_0':add(uv,'VEC2'),'WEIGHTS_0':add(wei,'VEC4'),'JOINTS_0':add(ids,'VEC4',5123)},'indices':add(ix,'SCALAR',5125)}
 tracks=[]
 for name,samples in clips.items():
  sam=[];chan=[]
  ti=add([i/30 for i in range(len(samples))],'SCALAR')
  def channel(j,path,key):
   chan.append({'sampler':len(sam),'target':dict(node=j,path=path)})
   sam.append({'input':ti,'output':key,'interpolation':'LINEAR'})
  channel(1,'translation',add([vec(p) for p,a in samples],'VEC3'))
  for j,k in enumerate(bone,1):
   h=par[k];qs=[];prev=None
   for p,a in samples:
    local=(a[h].inverted()@a[k] if h else a[k].copy()).normalized()
    if prev and prev.dot(local)<0:local.negate()
    qs.append(quat(local));prev=local
   channel(j,'rotation',add(qs,'VEC4'))
  tracks.append(dict(name=name,channels=chan,samplers=sam))
 doc=dict(asset={'version':'2.0','generator':'Station Cast'},scene=0,scenes=[{'nodes':[0]}],nodes=nodes,meshes=[{'name':role,'primitives':[prim]}],skins=[skin],animations=tracks,buffers=[dict(byteLength=len(data))],bufferViews=views,accessors=access)
 header=json.dumps(doc,separators=(',',':')).encode();header+=b' '*(-len(header)%4)
 with (out/role/(role+'.glb')).open('wb') as f:
  f.write(struct.pack('<III',0x46546C67,2,len(header)+len(data)+28))
  f.write(struct.pack('<II',len(header),0x4E4F534A));f.write(header)
  f.write(struct.pack('<II',len(data),0x004E4942));f.write(data)
 print('CAST BODY',role,len(pos),len(ix)//3,list(clips),flush=True)
def main():
 for role,act in [('Alexey_Medic','Speak'),('Bato','Talk'),('Watchman','Seated'),('Andrey','Idle')]:
  rest,par,geo,rows=prep(role)
  if role=='Watchman':clips={act:sit(rest,par,rows)}
  else:clips={act:[(p['Hips'],a) for p,a in rows]}
  if role=='Andrey':
   rates={}
   motions={'Walking(1)':'Walk','Walking Backward':'Back','Left Strafe Walking':'Left','Right Strafe Walking':'Right',
     'Walk Strafe Left':'NearLeft','Walk Strafe Right':'NearRight','Walk With Rifle':'Careful'}
   for srcname,name in list(motions.items())+[('Sapper','Run')]:
    path=src/'motion'/(srcname+'.fbx') if name!='Run' else root/'Saved/Scene/Sapper.glb'
    clips[name],rates[name]=gait(rest,par,sample(load(path),name=='Run'),name,rows[0][1])
   (out/'Stride.json').write_text(json.dumps(rates,indent=2))
  export(role,rest,par,geo,clips)
main()
