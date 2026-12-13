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



def zones(c):
    # Broken masonry follows the grade. Leave breaches facing each spur.
    def wall(name,path,height=2):
        for (x,y),(u,v) in zip(path,path[1:]):
            length=hypot(u-x,v-y)
            count=ceil(length/1.45)
            for i in range(count):
                t=(i+.5)/count
                a,b=x+t*(u-x),y+t*(v-y)
                h=height*random.uniform(.39,1.15)
                box('Ruins',name,(a,b,ground(a,b)+h/2-.48),
                    (length/count-.018,.72,h+.96),'slab',atan2(v-y,u-x))
    wall('West shelter',[(16,54),(13,55),(13,62),(21,64),(25,62),(25,60)],3)
    wall('West annex',[(19,55),(19,52),(26,51),(28,55),(25,56)],2.3)
    wall('Dividing wall',[(17,60),(19,62)],1.9)
    wall('Ridge barracks',[(109,62),(104,59),(100,63),(104,67),(109,66)],2.8)
    wall('Ridge return',[(104,67),(106,64)],1.6)
    wall('Switchback cellar',[(87,55),(87,58),(92,58),(92,55)],1.7)
    wall('East annex',[(131,65),(135,66),(137,71)],2.4)
    for x,y,z,w,d in [(17,58,7,4.8,4),(22,58,7,5,4),(105,63,12,4,3)]:
        box('Ruins','Exposed footing',(x,y,z-.11),(w,d,.32),'ash')
    # Segmented revetment and collapsed parapet, with west access.
    x,y=c['markers']['INTERACTION_B']
    for start,end in [(-145,-93),(-76,15),(35,142)]:
        arc=[(x+10*cos(radians(t)),y+8*sin(radians(t))) for t in range(start,end+1,9)]
        wall('B | parapet',arc,1.65)
    tube('Terraces','B | circular hardstand',(x,y,13.4),(x,y,14.07),6.4,'slab',48)
    tube('Terraces','B | worn surface',(x,y,14.065),(x,y,14.08),5.78,'yard',48)
    # Tilted ledges around A, leaving the western ramp clear.
    for i in range(-14,15):
        if i in (-12,-8,-7,0,5,8,9,13): continue
        t=i*.17
        a,b=60+12.9*cos(t),36+10*sin(t)
        h=random.uniform(.55,1.9)
        a+=random.uniform(-1,1)
        b+=random.uniform(-.75,.75)
        rim=[(-1,-.4),(-.3,-1),(.85,-.7),(1,.3),(.35,.8),(-.8,.65)]
        o=rings('Terraces','A | broken lip',(a,b,ground(a,b)),[
            [(u*r,v*r,h*z+.26*v) for u,v in rim]
            for r,z in [(1.4,-1.8),(1.6,.12),(.85,.58)]],random.choice(['stone','ash','dark']))
        o.rotation_euler.x=random.uniform(-.42,.12)
    for i in range(13):
        a,b=119+i*1.14,83.3+1.6*cos(i*.28)
        if i<3: b+=1
        z=ground(a,b)
        rings('Terraces','Approach ledge',(a,b,z),[
            [(u*r,v*r,h+.5*u) for u,v in rim]
            for r,h in [(2.4,-9),(2.1,.4),(1.42,random.uniform(1,3))]],random.choice(['stone','ash','dark']))
    for a,b in [(141,82),(144,82),(147,82)]:
        z=ground(a,b)
        box('Terraces','South retaining course',(a,b,z-1.6),(2.98,1,4),'ash')
    # Separate service bays and pedestrian apron in the existing yard.
    for x,y,w,d,n in [(137,105,6,5,'West bay'),(159,96,6,5,'East bay'),
                       (141,121,5.6,6,'Service gate'),(144,94,4,7,'Walk'),
                       (148.5,96,5,3,'Meeting'),(153,96,4,4,'Entrance')]:
        box('Yard',n,(x,y,30.015),(w-.06,d-.06,.06),'slab' if 'bay' in n else 'ash')
    for x,y in [(134,109),(166,96),(166,100),(135,115)]:
        box('Yard','Utility plinth',(x,y,30.3),(1.6,2,.6),'slab')
        box('Yard','Utility case',(x,y,31),(1.25,1.4,.8),'iron')
    for x,y,w,d in [(151,108,.18,4),(149,108.5,4,.18)]:
        box('Interior','Room divider',(x,y,31.8),(w,d,3.2),'wall')
    for y in [107,110.5]:
        box('Interior','Hall plinth',(156,y,30.29),(3,1.3,.18),'slab')


