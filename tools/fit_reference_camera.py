"""Fit camera framing to reference landmarks; never edit scene geometry."""
from pathlib import Path
import json,math
import numpy as np
ROOT=Path(__file__).resolve().parents[1];P=ROOT/'experiments/lighting_proxy'
# Native world coordinates paired with observed image locations (1672 x 941).
records=[
 ('shed front left',[-7.1,2.6,.12],[282,354],1.2),
 ('shed front right',[-1.9,2.6,.12],[698,286],1.2),
 ('shed eave left',[-7.32,2.38,3.22],[279,163],1.2),
 ('shed eave right',[-1.68,2.38,3.22],[716,89],1.2),
 ('shed roof back left',[-7.32,6.62,3.51],[215,94],.6),
 ('shed roof back right',[-1.68,6.62,3.51],[649,15],.6),
 ('truck centre',[4.1,5,1.30],[1353,207],1.2),
 ('bench seat',[4.4,-3.7,.46],[1265,767],1.0),
 ('sign centre',[6.5,-4.3,1.25],[1462,653],.8),
 ('marker 1',[1.3,-8,0],[890,782],.4),
 ('marker 2',[1.3,-5.4,0],[1055,680],.4),
 ('marker 3',[1.9,-2.9,0],[1200,595],.4),
 ('marker 4',[2.6,-.5,0],[1360,515],.4),
 ('marker 5',[3.2,1.6,0],[1475,445],.4),
]
world=np.array([r[1] for r in records]);target=np.array([r[2] for r in records]);weights=np.array([r[3] for r in records])
W,H=1672,941;f=W*52/36
def basis(p):
    yaw,pitch,dist,x,y=p;yaw=math.radians(yaw);pitch=math.radians(pitch)
    back=np.array([math.sin(yaw)*math.cos(pitch),-math.cos(yaw)*math.cos(pitch),math.sin(pitch)])
    right=np.array([math.cos(yaw),math.sin(yaw),0]);up=np.cross(back,right)
    aim=np.array([x,y,.7]);eye=aim+back*dist
    return eye,aim,right,up,back
def project(p):
    eye,aim,right,up,back=basis(p);q=world-eye;z=-q@back
    return np.column_stack((W/2+f*(q@right)/z,H/2-f*(q@up)/z))
def residual(p):return ((project(p)-target)*np.sqrt(weights[:,None])).ravel()
lo=np.array([-55,15,20,-7,-5]);hi=np.array([55,55,80,7,9])
best=None
for start in [-35,-15,0,15,35]:
    p=np.array([start,32,36,0,1.3]);damping=.1
    for k in range(160):
        r=residual(p);J=np.column_stack([(residual(p+np.eye(5)[j]*.002)-r)/.002 for j in range(5)])
        step=-np.linalg.solve(J.T@J+np.eye(5)*damping,J.T@r)
        trial=np.clip(p+step,lo,hi)
        if np.linalg.norm(residual(trial))<np.linalg.norm(r):p=trial;damping=max(1e-5,damping*.6)
        else:damping*=4
        if np.linalg.norm(step)<1e-6:break
    cost=float(np.mean(residual(p)**2))
    if best is None or cost<best[0]:best=(cost,p.copy())
cost,p=best;eye,aim,*_=basis(p);pred=project(p)
report={'camera_position':eye.tolist(),'target':aim.tolist(),'lens_mm':52,'yaw_degrees':float(p[0]),'elevation_degrees':float(p[1]),'weighted_error_pixels':math.sqrt(cost),'geometry_changed':False,'landmarks':[{'name':r[0],'target':r[2],'predicted':v.tolist(),'error_pixels':float(np.linalg.norm(v-np.array(r[2])))} for r,v in zip(records,pred)]}
(P/'reference_camera_fit.json').write_text(json.dumps(report,indent=2))
print(json.dumps({k:v for k,v in report.items() if k!='landmarks'},indent=2))
