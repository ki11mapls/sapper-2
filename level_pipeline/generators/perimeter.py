"""Exterior only. Sample the accepted mesh, never rewrite its vertices."""
from core import *
import numpy as np
from roads import smooth
from station_parts import Part
PLAY,BUF,FAR='PLAYABLE_ZONE','BUFFER_ZONE','BACKGROUND_ZONE'
R=random.uniform
def organise(s):
    old=list(s.collection.children)
    for name in [PLAY,BUF,FAR]:
        group=bpy.data.collections.new(name)
        s.collection.children.link(group)
        collections[name]=group
        link(name,bpy.data.objects.new(name,None)).empty_display_size=.1
    for g in old:
        collections[PLAY].children.link(g)
        s.collection.children.unlink(g)
    for o in list(bpy.data.collections['Terrain'].objects):
        if o.name.startswith('Section'):bpy.data.objects.remove(o,do_unlink=True)

def parent_zones():
    for key in [PLAY,BUF,FAR]:
        root=bpy.data.objects[key]
        for o in list(collections[key].all_objects):
            if not o.parent and o!=root:o.parent=root

def read_ground():
    global heights,tints
    m=bpy.data.objects['Watershed'].data
    v=np.empty((449,641,3),'f')
    m.vertices.foreach_get('co',v.ravel())
    heights=v[:,:,2]
    tints=np.empty((449,641,4),'f')
    m.color_attributes['Ground'].data.foreach_get('color',tints.ravel())

def channel(x):
    return .59*(x-122)-3*np.sin(.12*x)+np.where(x<122,13*np.sin((x-122)*.053)*smooth((122-x)/25),np.where(x>200,11*np.sin((x-200)*.052)*smooth((x-200)/32),0))

def surface(x,y):
    # Edge-constrained valley floor and two outer ridgelines.
    d=np.maximum.reduce([-x,x-200,-y,y-140])
    i=np.rint(np.clip(x,0,200)*3.2).astype(int)
    j=np.rint(np.clip(y,0,140)*3.2).astype(int)
    bank=y-channel(x)
    u=x+6*np.sin(y*.092)
    v=y+4*np.sin(x*.13)
    waves=2.1*np.sin(u*.104+v*.025)+1.85*np.cos(v*.135-u*.025)+.72*np.sin((x+y)*.32)+.33*np.cos(.66*x-.37*y)
    z=4+26*smooth((v+u*.16-27)/96)+waves
    for a,b,w,h,k in [(-32,85,32,50,24),(41,195,65,41,26),(182,195,55,36,14),(264,151,43,60,21),(247,-22,58,33,19),(30,-73,49,32,16),(-74,-37,37,48,13),(119,-79,45,21,13)]:
        z+=k*np.exp(-((u-a)/w)**2-((v-b)/h)**2)
    z+=smooth((d-60)/110)*(17+13*np.sin(u*.056)*np.cos(v*.042))
    z*=.08+.92*smooth((abs(bank)-7)/40)
    z=np.maximum(z,.24+.12*np.sin(v))
    # Continue each exit with the same width, tangent and two ruts.
    road=np.full_like(x,1e4)
    for pts,w in [
        ([(-248,-128,12),(-91,-50,8),(-53,-17,4),(-26,-13,2),(-3,0,0),(9,10,.5)],2.8),
        ([(98,4,.1),(109,2,0),(114,.8,.05)],2.65),
        ([(89,135,28),(77,140,26.7),(52,151,27),(22,160,29),(6,176,32),(-29,194,30),(-80,186,31),(-246,268,40)],3),
        ([(194,114,26),(200,105,24.5),(207,95,21),(221,93,17),(249,102,14),(285,130,16),(325,162,20),(448,260,29)],3)]:
        p=np.array(pts,float)
        for _ in range(2):
            p=np.vstack([p[0],np.stack([.75*p[:-1]+.25*p[1:],.25*p[:-1]+.75*p[1:]],1).reshape(-1,3),p[-1]])
        dist=np.full_like(x,1e4)
        level=z.copy()
        for (a,b,h),(f,g,k) in zip(p,p[1:]):
            dx,dy=f-a,g-b
            t=np.clip(((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy),0,1)
            r=np.hypot(x-a-dx*t,y-b-dy*t)
            mask=r<dist
            dist[mask]=r[mask]
            level[mask]=h+t[mask]*(k-h)
        road=np.minimum(road,dist-w)
        z+=(level-z)*smooth((11-dist)/8)
    spread=5*smooth((d-55)/118)
    z+=(-1.64-z)*smooth((8.4+spread-abs(bank+.45*np.sin(.6*x)))/4)
    z+=(heights[j,i]-z)*(1-smooth(d/15))
    # Match the palette along the shared edge.
    color=np.array([[.25,.204,.102,1],[.136,.165,.068,1],[.19,.18,.15,1],[.158,.09,.047,1],[.482,.303,.132,1]])
    woodland=np.sin(.18*u)+np.cos(.157*v)+.55*np.sin(.41*x+.22*y)
    c=color[0]+(color[1]-color[0])*smooth((woodland+1.6)/2.8)[:,None]
    c+=(color[2]-c)*smooth((waves-1.6)/2.8)[:,None]
    c+=(color[3]-c)*smooth((10-abs(bank))/3)[:,None]
    c+=(color[4]-c)*smooth((.65-road)/1.45)[:,None]
    c[:,:3]*=(1+.067*waves-.2*np.exp(-((road+1.84)/.48)**2))[:,None]
    c+=(tints[j,i]-c)*(1-smooth(d/4))[:,None]
    return z,c,road,bank

def land(c):
    global distance,grid
    read_ground()
    # Rings share their vertices at both zone boundaries. Stitch unequal
    # sampling rates with triangle fans on the outer side of each strip.
    rows=[(0,1)]+[(r,2) for r in [.625,1.25,1.875,2.5,3.125,3.75,4.375,5]]
    rows+=[(r,4) for r in np.arange(6.25,c['buffer']+.1,1.25)]
    rows+=[(r,4) for r in np.arange(c['buffer']+2.5,90.1,2.5)]
    rows+=[(r,4) for r in np.arange(95,c['extent']+.1,5)]
    distance=np.array([r for r,k in rows])
    counts=np.array([2176//k for r,k in rows])
    grid=[]
    xy=[]
    for r,k in rows:
        t=np.arange(0,2176,k)
        u=np.interp(t,[0,640,1088,1728,2176],[-r,200+r,200+r,-r,-r])
        v=np.interp(t,[0,640,1088,1728,2176],[-r,-r,140+r,140+r,-r])
        xy.append(np.stack((u,v),1))
    X,Y=np.concatenate(xy).T
    Z,C,A,B=surface(X,Y)
    verts=np.stack([X,Y,Z],1)
    offsets=np.r_[0,np.cumsum(counts)]
    for i in range(len(rows)):
        sl=slice(offsets[i],offsets[i+1])
        grid.append(np.stack([Z[sl],A[sl],B[sl]],1))
    join=distance.tolist().index(c['buffer'])
    for group,lo,hi in [(BUF,0,join),(FAR,join,len(rows)-1)]:
        f=[]
        for i in range(lo,hi):
            n,m=counts[i:i+2]
            k=n//m
            a=offsets[i]-offsets[lo]
            b=a+n
            for j in range(m):
                l=a+j*k
                p=b+j
                q=b+(j+1)%m
                f.append((l,p,q,a+((j+1)*k)%n) if k==1 else (l,p,q,l+1))
                if k==2:f.append((l+1,q,a+(j*2+2)%n))
        sl=slice(offsets[lo],offsets[hi+1])
        o=mesh(group,'Valley '+group,verts[sl].tolist(),f,['Watershed palette'])
        attr=o.data.color_attributes.new(name='Ground',type='FLOAT_COLOR',domain='POINT')
        attr.data.foreach_set('color',C[sl].astype('f').ravel())
        o.data.polygons.foreach_set('use_smooth',np.ones(len(f),bool))

    # Separate river continuations. Water planes end below the banks.
    for key,a,b in [(BUF,0,c['buffer']),(FAR,c['buffer'],c['extent'])]:
        for east in (True,False):
            v=[]
            for r in np.arange(a,b+.1,2.5):
                if east:
                    h=channel(200+r)
                    v.extend([(200+r,h-15,-.52),(200+r,h+15,-.52)])
                else:
                    v.extend([(max(-240,72-r*1.7),-r,-.52),(min(199,178-r*1.7),-r,-.52)])
            mesh(key,'River reach',v,[(j,j+2,j+3,j+1) for j in range(0,len(v)-2,2)],['water'])

def sample(x,y):
    d=max(-x,x-200,-y,y-140)
    if d<=0:return heights[round(y*3.2),round(x*3.2)],99,99
    u=(x+d)/(200+2*d)
    v=(y+d)/(140+2*d)
    t=640*u if d==-y else 640+448*v if d==x-200 else 1088+640*(1-u) if d==y-140 else 1728+448*(1-v)
    i=min(len(distance)-2,np.searchsorted(distance,d)-1)
    f=(d-distance[i])/(distance[i+1]-distance[i])
    def at(g):
        q=t*len(g)/2176
        j=int(q)
        return g[j%len(g)]*(1-q+j)+g[(j+1)%len(g)]*(q-j)
    return at(grid[i])*(1-f)+at(grid[i+1])*f



def stone(a,x,y,w,h,ang,m):
    z=sample(x,y)[0]
    k=6
    ring=[(cos(i*tau/k)*R(.75,1.3),sin(i*tau/k)*R(.46,.79)) for i in range(k)]
    a.add([[(x+w*((u*r+t*.16)*cos(ang)-v*r*sin(ang)),y+w*((u*r+t*.16)*sin(ang)+v*r*cos(ang)),z+(h*t if t>0 else -max(h,2))+h*(u*.15+R(-.12,.12))) for u,v in ring] for r,t in [(1,-1),(.93,.51),(.61,1)]],m)

def forest(c):
    colors.update(fir='334b3c',spruce='44593c',larch='616b3e',shadefir='273f35',lichen='72784c')
    for key,lo,hi,clusters in [(BUF,1.8,c['buffer'],85),(FAR,c['buffer'],235,467)]:
        near=key==BUF
        parts={}
        def chunk(x,y):
            tile=(floor(x/60),floor(y/60))
            if tile not in parts:parts[tile]=Part(key,'Woodland %d %d'%tile,edge=0)
            return parts[tile]
        occupied=set()
        trees=0
        for _ in range(clusters):
            while True:
                u,v=R(-hi,200+hi),R(-hi,140+hi)
                if lo<max(-u,u-200,-v,v-140)<hi:break
            tone=random.choice(['spruce','fir','larch','shadefir'])
            for j in range(46 if near else 53):
                x=u+random.gauss(0,9 if near else 16)
                y=v+random.gauss(0,7 if near else 11)
                if not lo<max(-x,x-200,-y,y-140)<hi:continue
                cell=(round(x/3.3),round(y/3.3))
                if cell in occupied:continue
                z,road,bank=sample(x,y)
                if road<2.6 or abs(bank)<9+5*smooth((max(-x,x-200,-y,y-140)-55)/118) or z<.18:continue
                occupied.add(cell)
                a=chunk(x,y)
                h=R(5.5,13.2)*(1 if near else .98)
                m=tone if random.random()<.58 else random.choice(['spruce','fir','larch','pine'])
                if near and j%5==0:
                    for i in range(3):a.post(x+R(-1,1),y+R(-1,1),z-1.1,R(1.7,3.3),1.2,'lichen',6,.35)
                    continue
                trees+=1
                if near:a.post(x,y,z-1.4,1.4+h*.45,.17,'wood',6,.12)
                for i in range(3 if near else 2):
                    t=i*(.24 if near else .38)
                    a.post(x,y,z+(h*.18 if near else -1.6)+t*h,h*(.42 if near else .75),h*(.23-.05*i)*R(.8,1.12),m,7 if near else 5,.047)
        print(key,trees,'trees')
        for p in parts.values():
            if p.v:p.finish()
    # Gravel bars and low vegetation flank both reaches outside the map.
    for key,lo,hi in [(BUF,1.8,39),(FAR,41,131)]:
        a=Part(key,'Alluvial banks',edge=0)
        for side in (-1,1):
            for i in range(56):
                x=R(-82,310)
                y=channel(x)+side*R(6,10)
                for j in range(9):
                    u=x+R(-3.2,3.2)
                    v=y+(u-x)*.6+R(-1.7,1.7)
                    if not lo<max(-u,u-200,-v,v-140)<hi:continue
                    z,road,bank=sample(u,v)
                    if z<-.9 or road<1:continue
                    if j<6:
                        r=R(.35,1.65)
                        stone(a,u,v,r,r*R(.4,1),R(.25,.95),random.choice(['dark','stone','ash']))
                    elif z>-.03:
                        a.post(u,v,z-1,R(1.7,3.2),1.35,'lichen',6,.38)
        if key==BUF:
            for j in range(20):
                u=R(108,115)
                v=R(-4,-1.2)
                stone(a,u,v,R(.55,1.45),R(.38,1.2),R(0,3),'stone')
        if a.v:a.finish()
    for x,y,l,ang,h in [(-14,62,69,1.14,6),(-25,117,43,.42,8),(23,159,43,.4,5),(132,168,65,-.35,5),(216,120,59,1.1,7),(225,69,48,.43,4),(172,-16,48,.42,5),(50,-25,59,-.3,4),(-32,14,35,.76,4),(-74,52,88,1.18,11),(132,215,100,.32,10),(269,154,91,1.4,12),(37,-86,87,-.33,9),(-43,-58,48,.97,7),(265,14,89,.26,9)]:
        a=Part(BUF if max(-x,x-200,-y,y-140)<40 else FAR,'Ridge',edge=0)
        for j in range(int(l*1.35)):
            t=R(-.5,.5)*l
            v=R(-5,5)
            u=x+t*cos(ang)-v*sin(ang)
            w=y+t*sin(ang)+v*cos(ang)
            r=R(.9,5.6)
            if max(-u,u-200,-w,w-140)<r+1:continue
            z,road,bank=sample(u,w)
            if road<r or abs(bank)<9:continue
            stone(a,u,w,r,h*r/4,ang+R(-.41,.41),random.choice(['ash','stone','stone','dark']))
        if a.v:a.finish()

def closure():
    a=Part(PLAY,'Rockfall and uprooted pine',edge=0)
    for x,y,w,h in [(16,19,2.4,1.65),(18.7,20.2,2,1.4),(20.8,19.5,1.4,.95),(22.7,19.4,1.1,1.1),(19.8,11.3,2.2,1.8),(21.8,12.9,1.81,1.33),(23.8,12.5,1.65,.78),(15.1,20.6,1.6,1.21)]:
        stone(a,x,y,w,h,R(-1,1),random.choice(['stone','ash','dark']))
    for i in range(25):
        x,y=R(16,21),random.choice([R(11,13),R(18.9,20)])
        stone(a,x,y,R(.15,.55),R(.11,.47),R(0,3),'stone')
    base=Vector((16.3,18.3,1.96))
    end=Vector((20.8,12.2,1.34))
    a.rod(base,end,.45,'wood',11,.235)
    a.rod(end,end+(end-base).normalized()*.04,.207,'timber',10)
    for j in range(9):
        t=tau*j/9
        a.rod(base,base+Vector((cos(t)*1.13,sin(t)*.67,R(-1.3,1.1))),.24,'umber',7,.056)
    for j in range(6):
        p=base.lerp(end,.22+.11*j)
        a.rod(p,p+Vector((R(-1,.9),R(-1,1),R(.15,.84))),.095,'wood',6,.04)
    a.finish()
    a=Part(PLAY,'Recovery gear',edge=.009)
    for x,y,w in [(21.42,15.46,.86),(22.44,15.26,.94),(23.42,14.95,.74)]:
        z=sample(x,y)[0]
        a.box(x,y,z+.33,w,.67,.68,'timber')
        for s in [-1,1]:a.box(x+s*w*.32,y,z+.35,.073,.72,.72,'lead')
    # Bodywork and a cracked side window on the existing van
    a.box(23,16.02,1.88,4.35,.04,.16,'slab')
    a.box(25.22,17,1.87,.05,.97,.36,'tar')
    for i in range(5):a.box(25.255,17,1.74+i*.065,.036,.96,.023,'steel')
    for s in [-1,1]:
        a.rod((25.19,17+.69*s,1.91),(25.27,17+.69*s,1.91),.147,'chalk')
        for x in [21.6,24.4]:a.rod((x,17+s*1.05,1.34),(x,17+s*1.081,1.34),.205,'steel')
    for x,z in [(24.13,2.38),(24.83,2.77),(24.61,2.29),(24.44,2.89)]:
        a.rod((24.52,16.04,2.58),(x,16.04,z),.012,'zinc',5)
    a.box(24.42,15.97,1.63,1.02,.16,.15,'rust',-.23)
    a.finish()


