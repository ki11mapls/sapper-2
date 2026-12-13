from station_parts import *

def flange(a,x,y,z,r,axis=1):
    def disc(offset,w,radius,m,u=0,v=0):
        p=Vector((x,y,z))
        p[axis]+=offset
        p[(axis+1)%3]+=u
        p[(axis+2)%3]+=v
        q=p.copy()
        q[axis]+=w
        a.rod(p,q,radius,m,24 if radius>.1 else 6)
    for i in [-.062,.005]:disc(i,.057,r*1.52,'lead')
    for j in range(8):
        t=tau*j/8
        disc(-.078,.156,.024,'zinc',1.26*r*cos(t),1.26*r*sin(t))

def pumps(c):
    for idx,x in enumerate(c['pump_axes']):
        a=Part(P,'Motor & volute %d'%(idx+1),(x,0,0),edge=.005)
        a.box(0,0,.49,1.56,3.54,.38,'slab')
        for s in [-1,1]:
            a.box(s*.46,0,.75,.19,3.31,.15,'iron')
            for y in [-1.4,-.54,.64,1.4]:
                a.post(.46*s,y,.81,.085,.055,'zinc',6)
        for y in [-1.12,-.4,.74]:
            a.box(0,y,.87,1.04,.18,.11,'paint')
            a.box(0,y,1,.6,.18,.21,'patina')
        def shaft(y,d,r,m):
            a.rod((0,y,1.31),(0,y+d,1.31),r,m,32)
        shaft(-1.39,1.23,.38,'paint')
        for j in range(24):
            t=tau*j/24
            a.rod((.391*cos(t),-1.29,1.31+.391*sin(t)),(.391*cos(t),-.26,1.31+.391*sin(t)),.035,'paint',7)
        for y in [-1.39,-.23]:shaft(y,.09,.439,'enamel')
        shaft(-1.56,.17,.365,'lead')
        shaft(-1.58,.02,.297,'tar')
        for j in range(-4,5):
            w=sqrt(.29**2-(j*.063)**2)
            a.box(0,-1.596,1.31+j*.063,2*w,.025,.023,'steel')
        a.box(0,-.8,1.76,.39,.45,.2,'paint')
        a.box(0,-.8,1.875,.44,.49,.055,'lead')
        shaft(-.18,.72,.106,'steel')
        shaft(-.085,.46,.188,'ochre')
        for y,d,r,m in [(.37,.2,.3,'patina'),(.56,.46,.52,'enamel'),(.59,.06,.557,'paint'),(.93,.08,.54,'paint'),(1.02,.16,.29,'enamel')]:
            shaft(y,d,r,m)
        for j in range(12):
            t=tau*j/12
            a.rod((.467*cos(t),.51,1.31+.467*sin(t)),(.467*cos(t),1.05,1.31+.467*sin(t)),.029,'steel',6)
        a.bend([(-.18,.81,1.52),(-.18,.81,2.79),(-.18,2.98,2.79)],.175,'blue')
        flange(a,-.18,.81,2,.175,2)
        flange(a,-.18,1.59,2.79,.175)
        a.rod((0,1.14,1.31),(0,2.98,1.31),.205,'blue',24)
        for y in [1.32,2.37]:flange(a,0,y,1.31,.205)
        for u,y,z in [(0,1.87,1.31),(-.18,2.1,2.79)]:
            a.post(u,y,z-.19,.49,.238,'enamel')
            a.post(u,y,z+.3,.07,.28,'lead')
            a.post(u,y,z+.37,.19,.04,'steel')
            wheel('Isolation wheel',(x+u,y,z+.56))
        a.post(.27,.75,1.65,.53,.027,'rust')
        dial(a,.27,.75,2.21,.154)
        a.finish()
    a=Part(T,'Hall headers and brackets',edge=.005)
    a.bend([(-.5,2.98,1.31),(5.5,2.98,1.31),(5.5,2.98,1.6),(7,2.98,1.6)],.205,'blue')
    a.bend([(5,2.98,2.79),(-1.32,2.98,2.79),(-1.32,5.3,2.79)],.175,'blue')
    for x in [1.57,3.21,5.14]:
        a.box(x,2.98,.71,.37,.45,.82,'slab')
        a.box(x,3.28,2.54,.16,.82,.16,'lead')
        flange(a,x,2.98,1.31,.205,0)
    a.finish()
    a=Part(I,'Trench drains',edge=.002)
    for x in [-.61,2.32]:
        a.box(x,-.1,.307,.36,5.94,.014,'tar')
        for j in range(74):a.box(x,j*.08-3,.326,.34,.036,.024,'steel')
    for x in [-.26,1.57,3.33,5.17]:
        for j in range(10):a.box(x,-1.72+.38*j,.305,.066,.31,.009,'ochre')
    a.finish()

def rooms():
    a=Part(E,'Switchgear',edge=.006)
    for j in range(3):
        x=-5.08+.91*j
        a.box(x,2.97,1.5,.9,.83,2.4,'lead')
        a.box(x,2.53,1.56,.84,.095,2.19,'patina')
        a.box(x,2.47,2.21,.67,.06,.47,'iron')
        for i in [-1,0,1]:
            dial(a,x+i*.2,2.44,2.23,.083)
            a.rod((x+i*.16,2.46,1.75),(x+i*.16,2.39,1.75),.046,['ochre','signal','paint'][i])
        for i in range(6):a.box(x,2.47,.66+i*.054,.49,.04,.027,'tar')
        a.post(x,2.98,2.7,.58,.065,'tar')
    a.box(-4,2.98,3.34,3.35,.24,.21,'steel')
    a.box(-5.59,1.26,2.5,.18,1.21,.89,'lead')
    for j in range(9):a.box(-5.48,1.26,2.17+j*.08,.05,1.1,.038,'steel')
    a.finish()
    a=Part(O,'Desk and radiator',edge=.005)
    a.box(-4.33,-3,1.09,2.33,.86,.09,'timber')
    for x in [-5.34,-3.32]:
        a.box(x,-3,.68,.17,.75,.76,'umber')
    for j in range(12):a.box(-5.47,-3.12+j*.092,.8,.2,.072,.77,'linen')
    a.box(-5.17,-.55,1.41,.84,.68,2.22,'umber')
    for x in [-5.36,-4.98]:a.box(x,-.904,1.44,.357,.06,2.04,'timber')
    a.finish()
    a=Part(H,'Dispatch console',edge=.005)
    a.box(-3.79,-.56,.8,1.59,.77,1,'lead')
    a.box(-3.79,-.42,1.58,1.59,.46,.67,'paint')
    for i in range(4):
        dial(a,-4.35+i*.36,-.66,1.61,.14)
        for j in range(2):a.post(-4.35+i*.36,-.8-j*.09,1.3,.056,.037,['ochre','signal'][j])
    obj=a.finish()
    pivot=Vector((-3.79,-.56,.3))
    obj.data.transform(Matrix.Translation(-pivot))
    obj.location+=pivot
    a=Part(O,'Clock and tea',edge=.004)
    dial(a,-4.17,-.12,2.66,.27)
    a.bend([(-5.17,-2.97,1.31),(-5.26,-2.97,1.31),(-5.26,-2.97,1.53),(-5,-2.97,1.53),(-5,-2.97,1.39)],.018,'tar')
    a.post(-5.07,-2.97,1.14,.26,.119,'steel')
    a.post(-5.07,-2.97,1.4,.038,.129,'tar')
    a.line([(-5,-2.97,1.23),(-4.86,-2.97,1.36),(-4.82,-2.97,1.36)],.031,'steel')
    a.post(-3.64,-2.9,1.14,.13,.062,'chalk')
    a.post(-3.64,-2.9,1.27,.004,.052,'wood')
    a.finish()
    a=Part(H,'Shift log',(-4.35,-2.91,1.14),.12,.002)
    a.box(0,0,.015,.52,.33,.03,'rust')
    for x in [-.126,.126]:
        a.box(x,0,.043,.24,.31,.035,'paper')
        for j in range(6):a.box(x,-.09+j*.032,.062,.18,.004,.002,'shade')
    a.finish()
    a=Part(O,'Chair',(-4.96,-2.12,.3),-.29,.005)
    for u in [-.2,.2]:
        for v in [-.19,.19]:a.post(u,v,0,.46,.025,'iron')
        a.post(u,.19,.46,.43,.024,'iron')
    a.box(0,0,.46,.49,.48,.074,'timber')
    a.box(0,.19,.85,.48,.056,.25,'timber')
    a.finish()


