from core import *
def build(c):
    X,Y,Z=c['station']
    def p(x,y,z): return (X+x,Y+y,Z+z)
    def B(n,x,y,z,w,d,h,m,g='Yard'):return box(g,n,p(x,y,z),(w,d,h),m)
    w,d=c['building']
    B('Floor',2,2,.1,w,d,.2,'dark','Interior')
    for s in [-1,1]:
        B('Gable',2+s*(w/2-.15),2,2.4,.3,d,4.8,'wall','Station')
        B('Portal',2+s*(w/4+.55),2-d/2,2.4,w/2-1.1,.3,4.8,'wall','Station')
        for x in [2+s*3.75]:
            B('Recess',x,-2.18,2.6,2.6,.1,1.9,'glass','Station')
            for i in [-1,0,1]: B('Mullion',x+i*.68,-2.25,2.6,.06,.06,1.9,'iron','Station')
            B('Sill',x,-2.23,1.61,2.9,.26,.13,'slab','Station')
        for x in [2+s*5.8,2+s*1.35]:
            B('Pier',x,-2.22,2.35,.42,.42,4.7,'slab','Station')
    B('North',2,2+d/2,2.4,w,.32,4.8,'wall','Station')
    B('Lintel',2,-2,3.9,2.25,.32,1.8,'wall','Station')
    B('Canopy',2,-2.95,3.12,3.5,2,.22,'pipe','Station')
    B('Threshold',2,-2.56,.07,2.6,1,.14,'slab','Station')
    B('PumpHouse_Roof',2,2,4.94,w+.9,d+.95,.36,'roof','Roof')
    for i in range(-6,7):B('Standing seam',2+i,2,5.15,.06,d+.95,.09,'rust','Roof')
    for i in [0,1]:
        B('Vent',5+i*1.4,4,5.55,.8,.85,1,'iron','Roof')
        B('Cap',5+i*1.4,4,6.08,1,1,.12,'dark','Roof')
    B('Tool shed',-15,-7,1.6,5,7,3.2,'wall')
    B('Lean-to',-15,-7,3.36,5.7,7.8,.29,'iron').rotation_euler.x=.07
    B('Shutter',-15,-10.54,1.22,2.8,.1,2.44,'pipe')
    for x in [-10,-8]:B('Leg',x,-6,.24,.18,.55,.48,'iron')
    B('Bench',-9,-6,.52,2.55,.6,.11,'wood')
    B('Back',-9,-5.75,.78,2.55,.1,.56,'wood')
    a,b=[i/2 for i in c['yard']]
    for s in [-1,1]:
        for start,end,y in [(-a,-10 if s<0 else -13,b*s),(-5 if s<0 else -7,a,b*s)]:
            fence(B,start,end,y,False)
        fence(B,-b,b,s*a,True)
    for x,y in [(-16,3),(-15,4),(12,-12),(13,-12),(12,-11)]:
        B('Crate',x,y,.45,.95,.95,.9,'wood')
        for u in [-.34,.34]:B('Band',x+u,y,.46,.075,.99,.96,'dark')
    for x in [-10,-5]:
        B('Gatepost',x,-b,1.2,.36,.36,2.4,'slab')
        B('Open gate',x,-b+1.15,.85,.11,2.3,1.7,'pipe')
    for i in range(-2,3):
        for j in range(3):
            B('Apron',2+i*2,-3.22-j*2,.024,1.96,1.96,.052,'slab')
    g='Pipework'
    for x,y,h in [(-11,7,7),(14,1,6)]:
        for z,r,t,m in [(0,2.65,.35,'slab'),(.35,2.3,h,'rust'),(h+.35,2.36,.17,'dark')]+[(i,2.35,.11,'iron') for i in range(1,h,2)]:
            tube(g,'Tank',p(x,y,z),p(x,y,z+t),r,m,32)
        tube(g,'Crown',p(x,y,h+.52),p(x,y,h+.96),2.33,'roof',32,.38)
    for x,y,u,v in [(-11,7,-11,12),(-11,12,14,12),(14,12,14,1),(14,1,8,1),(-11,5,-4,5),(5,12,5,6)]:
        tube(g,'Main',p(x,y,1.6),p(u,v,1.6),.42,'pipe')
        count=ceil(hypot(u-x,v-y)/4)
        for i in range(count):
            t=(i+.5)/count
            B('Saddle',x+t*(u-x),y+t*(v-y),.61,.62,.65,1.22,'slab',g)
def fence(B,l,h,y,side):
    def bar(x,z,w,d,t,m):
        if side:B('Fence',y,x,z,d,w,t,m)
        else:B('Fence',x,y,z,w,d,t,m)
    for z in [.21,1.85]:bar((l+h)/2,z,h-l,.14,.12,'iron')
    n=ceil((h-l)/.38)
    for i in range(n+1):
        w=.15 if i%7==0 or i==n else .039
        bar(l+(h-l)*i/n,1,w,w,2,'iron')


