import numpy as np

def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)

def grade(c,x,y,z,noise):
    for a,b,w,h,k in c['pads']:
        r=np.hypot((x-a)/w,(y-b)/h)
        z+=(k-z)*smooth((1.85-r)/1.07)
    dist=np.full_like(z,999.)
    grade=z.copy()
    width=np.zeros_like(z)
    step=c['step']
    for name,(w,points) in c['routes'].items():
        p=np.array(points,float)
        for _ in range(3):
            p=np.vstack([p[0],np.stack([.75*p[:-1]+.25*p[1:],.25*p[:-1]+.75*p[1:]],1).reshape(-1,3),p[-1]])
        print(name, np.linalg.norm(np.diff(p,axis=0),axis=1).sum())
        for (a,b,h),(u,v,k) in zip(p,p[1:]):
            s=np.s_[max(0,int((b-15)/step)):int((b+15)/step),max(0,int((a-15)/step)):int((a+15)/step)]
            dx,dy=u-a,v-b
            X,Y=x[s]-a,y[s]-b
            t=np.clip((X*dx+Y*dy)/(dx*dx+dy*dy),0,1)
            d=np.hypot(X-t*dx,Y-t*dy)
            m=d<dist[s]
            dist[s][m]=d[m]
            grade[s][m]=h+t[m]*(k-h)
            width[s][m]=w/2
    edge=dist-width
    z+=(grade-z)*smooth((6-edge)/6)
    a,b,k=c['station']
    r=np.maximum(abs(x-a)-c['yard'][0]/2,abs(y-b)-c['yard'][1]/2)
    flat=smooth((10-r)/9)
    z+=(k-z)*flat
    return z,edge+noise*.42,dist,r

