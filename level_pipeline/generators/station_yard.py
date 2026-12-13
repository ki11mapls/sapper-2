from station_parts import *
from station_shell import door
from station_machines import flange

def network(c):
    for x,y,h in c['tanks']:
        a=Part(T,'Reservoir',(x,y,0),edge=.006)
        a.post(0,0,-.08,.44,2.64,'slab',48)
        for i in range(5):
            z=.36+i*h/5
            a.post(0,0,z,h/5,2.27,['lead','steel','steel','zinc','steel'][i],48)
            a.post(0,0,z,.083,2.32,'rust',48)
        z=h+.36
        a.post(0,0,z,.5,2.35,'lead',48,.41)
        a.post(0,0,z+.49,.28,.41,'rust',24)
        for i in range(18):
            t=i*tau/18
            a.post(2.23*cos(t),2.23*sin(t),z,1.02,.035,'lead')
            a.rod((2.3*cos(t),2.3*sin(t),z+.04),(.43*cos(t),.43*sin(t),z+.52),.019,'zinc')
        for v in [.55,1.01]:a.line([(2.23*cos(i*tau/48),2.23*sin(i*tau/48),z+v) for i in range(49)],.032,'lead')
        for u in [-.31,.31]:a.post(u,-2.39,.33,z+.69,.042,'rust')
        for i in range(int(z/.31)):a.rod((-.31,-2.39,.48+i*.31),(.31,-2.39,.48+i*.31),.027,'steel')
        for i in range(1,int(z)):a.rod((0,-2.4,i),(0,-2.2,i),.041,'lead')
        a.finish()
    a=Part(T,'Exterior mains',edge=.006)
    a.bend([(-13,5,1.6),(-13,10,1.6),(-1.32,10,1.6),(-1.32,6.6,1.6),(-1.32,6.6,2.79),(-1.32,5.3,2.79)],.256,'blue')
    a.bend([(7,2.98,1.6),(12,2.98,1.6),(12,-1,1.6)],.256,'blue')
    a.bend([(12,1,1.6),(12,9,1.6),(2,9,1.6),(2,4,1.6)],.225,'cool')
    a.bend([(2,3.98,1.6),(2,3.35,1.6),(2,3.35,1.31),(2,2.98,1.31)],.17,'cool')
    for x,y,axis in [(-13,8,1),(-10,10,0),(-6,10,0),(-2.6,10,0),(2,6,1),(4,9,0),(8,9,0),(11,9,0),(12,6,1),(8,2.98,0),(10.7,2.98,0)]:
        a.box(x,y,.19,1,.96,.38,'slab')
        a.box(x,y,.85,.39,.39,1,'slab')
        a.box(x,y,1.33,.68,.68,.14,'lead')
        flange(a,x+.62*(1-axis),y+.62*axis,1.6,.245,axis)
    for x,y in [(-8,10),(6,9),(9.5,2.98)]:
        a.post(x,y,1.36,.68,.31,'enamel')
        a.post(x,y,2.04,.22,.07,'steel')
        wheel('Yard valve',(x,y,2.26),.34)
    a.finish()

def fence():
    for x,y,l,ang in [(-22,-19.5,10,0),(-7,-19.5,25,0),(-22,15.5,7,0),(-9,15.5,27,0),(-22,-19.5,35,pi/2),(18,-19.5,35,pi/2)]:
        a=Part(F,'Fence run',(x,y,0),ang,0)
        n=ceil(l/3.2)
        for i in range(n+1):
            u=i*l/n
            a.box(u,0,.24,.31,.32,.54,'slab')
            a.box(u,0,1.23,.134,.134,2.28,'lead')
            a.box(u,0,2.37,.17,.17,.08,'rust')
        for z in [.21,1.85,2.17]:a.box(l/2,0,z,l,.065,.07,'iron')
        for j in range(1,int(l*4)):a.box(j/4,0,1,.034,.034,1.9,'lead')
        a.finish()
    for x,y,w,ang in [(-12,-19.5,2.45,1.61),(-7,-19.5,2.45,1.49),(-15,15.5,2.95,-1.62),(-9,15.5,2.95,-1.48)]:
        a=Part(H,'Gate leaf',(x,y,.11),ang,.005)
        for z in [.12,1.88]:a.box(w/2,0,z,w,.1,.13,'paint')
        for i in range(15):a.box(i*w/14,0,1,.059,.069,1.75,'iron')
        a.rod((0,-.064,.12),(w,-.064,1.88),.052,'paint')
        a.finish()

def yard():
    a=Part(Y,'Concrete courses',edge=.013)
    for i in range(19):
        for j in range(16):
            x,y=-20+2*i,-18.48+2*j
            if abs(x)<7 and abs(y)<5:continue
            if min(abs(x+20),abs(x-16),abs(y+18.48),abs(y-11.52))<1 and not (-12<x<-7 or -15<x<-9 and y>0):continue
            if x>7 and y<-7 and not (x<10 and -15<y<-9):continue
            if x<-12 and y>1:continue
            if y>6 and x>4:continue
            if y<-14 and x>2:continue
            h=random.uniform(.037,.067)
            m=random.choice(['tile','ash','slab','slab','ash'])
            if -3<x<3 and -11<y<-4:m='chalk'
            a.box(x,y,h-.074,1.971,1.971,.148,m)
            if random.random()<.14:
                a.line([(x-1,y-.82,h),(x-.58,y-.52,h),(x-.42,y-.56,h),(x-.15,y-.32,h)],.012,'dark',5)
    a.finish()
    a=Part(Y,'Maintenance shed',(-17,-9,0),edge=.009)
    a.box(0,0,.2,5.37,6.36,.4,'basalt')
    a.box(0,0,1.75,5,6,2.85,'mortar')
    for j in range(30):a.box(-2.42+j*.166,-3.04,1.71,.155,.095,2.74,random.choice(['timber','wood','umber']))
    for i in range(37):a.box(2.51,-2.94+i*.162,1.72,.1,.15,2.76,'umber')
    for z in [.48,2.94]:a.box(2.58,0,z,.11,6.13,.14,'wood')
    a.box(0,0,3.21,5.62,6.66,.19,'lead')
    for i in range(24):
        a.box(-2.65+i*.23,0,3.34,.23,6.65,.084,random.choice(['rust','roof','mortar']))
        a.box(-2.65+i*.23,0,3.4,.046,6.66,.07,'rust')
    a.finish()
    door('Store shutter',(-18.75,-12.16,.08),1.63,2.58,0,'paint')
    door('Store shutter',(-15.45,-12.16,.08),1.63,2.58,pi,'paint')
    a=Part(D,'Bench',(-9,-12,.05),edge=.008)
    for x in [-1,1]:
        a.box(x,0,.23,.09,.59,.46,'lead')
        a.box(x,.25,.68,.08,.08,.62,'lead')
    for j in range(4):a.box(0,-.24+.15*j,.49,2.62,.133,.067,'timber')
    for z in [.73,.91]:a.box(0,.21,z,2.62,.076,.148,'timber')
    a.finish()
    for x,y in [(-19,11),(-13,-17),(15,-15),(15,12)]:
        a=Part(Y,'Pole light',(x,y,0),edge=.006)
        a.box(0,0,.33,.72,.72,.66,'slab')
        a.post(0,0,.42,5.48,.105,'lead',12,.062)
        a.bend([(0,0,5.7),(0,0,6.35),(.95,0,6.35)],.065,'iron')
        a.box(1,0,6.26,.78,.38,.19,'lead')
        a.box(1,0,6.13,.68,.31,.1,'paper')
        a.finish()
    for x,y in [(-19.1,-13.6),(-16,-15.5),(10,-14),(13,-7),(-18,-2)]:
        a=Part(D,'Freight',(x,y,.055),random.uniform(-.19,.19),.006)
        for i in [-.57,0,.57]:a.box(i,0,.06,.12,1.24,.12,'wood')
        for i in range(7):a.box(0,-.54+.18*i,.15,1.55,.155,.065,'timber')
        for j in range(2 if x==-18 else 1):
            a.box(0,0,.64+.92*j,1.15,.94,.89,'timber')
            for i in [-.49,.49]:a.box(i,0,.64+.92*j,.11,1.03,.96,'umber')
            for i in range(4):a.box(0,-.475,.36+i*.19+.92*j,1.14,.02,.023,'wood')
        a.finish()
    for x,y in [(8,-5),(8.8,-5.3),(9,-4.47),(-14,-13),(11,-14)]:
        a=Part(D,'Drum',(x,y,.04),edge=.005)
        a.post(0,0,0,1,.34,random.choice(['rust','paint','enamel']),24)
        for z in [.02,.29,.71,.98]:a.post(0,0,z,.044,.36,'lead',24)
        a.finish()
    a=Part(D,'Stock rack',(-9,1,0),edge=.005)
    for y in [-1.4,1.4]:a.box(0,y,.21,1.89,.26,.42,'wood')
    for x in [-.58,0,.58]:
        a.rod((x,-2.5,.69),(x,2.5,.69),.27,'rust',24)
        a.rod((x,-2.52,.69),(x,-2.5,.69),.218,'tar',24)
    a.finish()
    a=Part(Y,'Drain and soil margins',edge=0)
    for x,y,w,d in [(-20.9,-2,.78,28),(16.7,-2,1.4,29),(6,14.4,19,1.3),(7,-18.48,18,1.65),(-19,3,2,5.4)]:
        a.box(x,y,.012,w,d,.031,'earth')
        for _ in range(40):
            u,v=x+random.uniform(-w/2,w/2),y+random.uniform(-d/2,d/2)
            a.post(u,v,.013,.046,random.uniform(.045,.23),random.choice(['dark','stone','grass']),6,.04)
    for x in [-5.9,5.9]:
        a.box(x,-4.6,.02,1.23,.54,.07,'tar')
        for i in range(14):a.box(x-.56+.086*i,-4.6,.063,.045,.51,.025,'steel')
    a.finish()
    a=Part(D,'Tool stand',(-13.95,-9,.03),edge=.005)
    for j in range(3):
        y=j*.41
        a.rod((.16,y,0),(-.46,y,2),.034,'timber')
        a.box(.12,y,.21,.08,.28,.39,'lead')
    for j in range(2):
        a.box(-.25,.42,.55+j*.76,.65,1.53,.1,'wood')
    for y in [-.27,1.13]:a.box(0,y,.7,.07,.07,1.4,'iron')
    a.finish()
    a=Part(Y,'Verge',edge=0)
    for i in range(85):
        x,y=random.choice([(-21,random.uniform(-18,14)),(17,random.uniform(-18,14)),(random.uniform(-6,17),-18.7),(random.uniform(-7,17),14.7)])
        for j in range(14):
            u,v=x+random.uniform(-.7,.7),y+random.uniform(-.5,.5)
            a.rod((u,v,-.04),(u+random.uniform(-.2,.2),v+.12,random.uniform(.13,.62)),.085,random.choice(['moss','sage','grass']),5,.005)
    a.finish()



