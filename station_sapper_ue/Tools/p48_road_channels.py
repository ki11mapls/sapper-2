"""Bake data (signed distance, rut relief, water coverage) from the authored splines and heightfield."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates, gaussian_filter
import json
root=Path(__file__).resolve().parents[1]
src=root/'TerrainSource'
height=np.fromfile(src/'Valley.r16',dtype='<u2').reshape(1261,883).astype(float)/16
slope=np.hypot(*np.gradient(height,15.87))
routes=json.loads((src/'routes.json').read_text())
lut=[]
for k,vs in routes.items():
    line=np.array(vs)
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(line[:,:2],axis=0),axis=1))]
    dist=np.arange(0,s[-1],2)
    x,y,r=[np.interp(dist,s,line[:,i]) for i in [0,1,3]]
    dx,dy=np.gradient(gaussian_filter(x,28),2),np.gradient(gaussian_filter(y,28),2)
    length=np.maximum(.02,np.hypot(dx,dy))
    lut.append(np.column_stack([x,y,dx/length,dy/length,dist,r]))
table=np.vstack(lut)
tree=cKDTree(table[:,:2])
w,h=2048,4096
tex=np.zeros((h,w,3),np.uint8)
def smooth(v):
    v=np.clip(v,0,1)
    return v*v*(3-2*v)
for start in range(0,h,64):
    y,x=np.mgrid[start:start+64,0:w]
    x=(x+.5)*14000/w
    y=(y+.5)*20000/h
    d,i=tree.query(np.stack([x,y],axis=-1),distance_upper_bound=420,workers=3)
    X,Y,U,V,t,r=table[np.minimum(i,len(table)-1)].transpose(2,0,1)
    lateral=(y-Y)*U-(x-X)*V
    wobble=6*np.sin(t*.009)+3*np.sin(t*.024)+2*np.sin(t*.043)
    gap=np.minimum(77,r*.52)
    diff=np.abs(lateral+wobble)-gap
    rut=np.exp(-(diff/18)**2)*smooth((r+36-d)/35)
    track=rut*(.84+.16*np.sin(t*.32+np.abs(diff)*.26))
    damp=.5+.24*np.sin(t*.014+Y*.006)+.16*np.sin(t*.028+lateral*.014)+.13*np.cos(t*.063+diff*.048)
    slope_here=map_coordinates(slope,[y*.063,x*.063],order=1)
    wet=smooth((damp-.42)/.27)*smooth((.24-slope_here)/.18)*smooth((rut-.19)/.56)
    tex[start:start+64]=np.rint(np.stack([smooth((r+70-d)/105),track,wet],axis=-1)*255).astype('u1')
out=root/'Art/Parallel48/T_RoadChannels.png'
Image.fromarray(tex).save(out)
print(out,tex.max(axis=(0,1)),(tex>80).sum(axis=(0,1)))
