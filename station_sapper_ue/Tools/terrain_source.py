"""Convert exported watershed vertices and route controls to UE rows (+Y), columns (+X)."""
import json, struct
from pathlib import Path
import numpy as np
from scipy.interpolate import RegularGridInterpolator
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

root=Path(__file__).resolve().parents[1]
out=root/"TerrainSource"
out.mkdir(exist_ok=True)
cfg=json.loads((root.parent/"level_pipeline/config/level_config.json").read_text())
with (root/"Saved/Scene/Terrain.glb").open("rb") as f:
    f.seek(12)
    header=json.loads(f.read(struct.unpack("<II",f.read(8))[0]))
    f.read(8)
    data=f.read()
def attribute(name,width):
    a=header["accessors"][header["meshes"][0]["primitives"][0]["attributes"][name]]
    v=header["bufferViews"][a["bufferView"]]
    return np.frombuffer(data,"<f4",count=a["count"]*width,offset=v.get("byteOffset",0)).reshape(-1,width)
p=attribute("POSITION",3)
x,i=np.unique(-p[:,2],return_inverse=True)
y,j=np.unique(p[:,0],return_inverse=True)
assert (len(x),len(y))==(449,641) and len(p)==len(x)*len(y)
grid=np.empty((len(y),len(x),4))
grid[j,i]=np.column_stack((p[:,1],attribute("COLOR_0",4)[:,:3]))
sample=RegularGridInterpolator((y,x),grid)
Y,X=np.mgrid[0:200:1261j,0:140:883j]
h,r,g,b=sample((Y,X)).transpose(2,0,1)
raw=np.rint((h*100-1600)*16+32768)
assert raw.min()>0 and raw.max()<65535
raw.astype("<u2").tofile(out/"Valley.r16")
def smooth(v):
    v=np.clip(v,0,1)
    return v*v*(3-2*v)
routes={}
dist=np.full_like(X,100)
for name,(width,points) in cfg["routes"].items():
    path=np.array(points,float)[:,:2]
    for _ in range(3):
        path=np.vstack([path[0],np.stack([.75*path[:-1]+.25*path[1:],.25*path[:-1]+.75*path[1:]],1).reshape(-1,2),path[-1]])
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    def line(step):
        return np.column_stack([np.interp(np.linspace(0,s[-1],1+int(np.ceil(s[-1]/step))),s,v) for v in path.T])
    pts=line(3.2)
    pts=pts[(pts[:,0]>=0)&(pts[:,0]<=200)&(pts[:,1]>=0)&(pts[:,1]<=140)]
    if len(pts)<2:continue
    z=sample(pts)[:,0]
    routes[name]=np.round(np.column_stack((pts[:,1]*100,pts[:,0]*100,z*100,np.full(len(z),width*42))),3).tolist()
    d=cKDTree(line(.16)).query(np.column_stack((Y.ravel(),X.ravel())),distance_upper_bound=8)[0].reshape(X.shape)
    dist=np.minimum(dist,d-width/2)
(out/"routes.json").write_text(json.dumps(routes,indent=1))
ratio=(r/g)**(1/2.2)
slope=np.hypot(*np.gradient(h,140/882))
yard=smooth(1-np.maximum(np.abs(Y-151)-20,np.abs(X-106)-17.5))
wet=smooth((.8-h)/1.4)
rock=smooth((slope-.47)/.58)
# Replace old baked road paint by background soil under editable splines.
dirt=smooth((ratio-1.04)/.16)*np.where(dist<.9,.18,.77)
moss=smooth((1.065-ratio)/.09)*.44
weights=np.stack([1-dirt-moss,dirt,wet*2,rock*2,moss,yard])
weights[:5]*=1-yard
weights=gaussian_filter(weights,(0,1.8,1.8))
edges=np.rint(255*weights.cumsum(axis=0)/weights.sum(axis=0))
weights=np.diff(edges,axis=0,prepend=0).astype("u1")
assert (weights.sum(axis=0)==255).all()
for n,w in zip("Grass Dirt Mud Gravel Moss Concrete".split(),weights):
    w.tofile(out/(n+".r8"))
print(h.min(),h.max(),{k:len(v) for k,v in routes.items()})
print("r16 round trip max cm",abs((raw-32768)/16+1600-h*100).max())
