from station_parts import *

def door(n,p,w,h,ang,m='enamel'):
    a=Part(H,n,p,ang,.006)
    a.box(w/2,0,h/2,w,.075,h,m)
    for z in [.54,h-.64]:
        a.box(w/2,-.045,z,w-.19,.025,.77,'lead')
        a.box(w/2,-.06,z,w-.25,.02,.71,m)
    a.box(w-.13,-.09,1,.08,.08,.24,'tar')
    a.box(w-.21,-.14,1.05,.21,.045,.04,'steel')
    for z in [.25,h-.25]:a.post(0,0,z,.16,.047,'rust')
    a.finish()

def shell():
    a=Part(I,'Foundation and quarry tiles',edge=.008)
    a.box(0,0,.115,12.25,8.24,.31,'basalt')
    for i in range(24):
        for j in range(16):
            a.box(i*.5-5.75,j*.5-3.75,.28,.494,.494,.04,random.choice(['tile','tile','shade','slab']))
    a.finish()
    for front in (True,False):
        side=-1 if front else 1
        a=Part(S,'South facade' if front else 'North facade',(0,side*3.82,0),0 if front else pi,.005)
        # Masonry spans around full-depth openings
        windows=[(-4.2,1.8),(-1.9,1.35),(2.2,1.55),(4.45,1.55)] if front else [(-4,2),(-.7,2.4),(4,1.4)]
        gaps=[(x-w/2,x+w/2) for x,w in windows]
        if front:gaps.append((-.85,.85))
        cursor=-6
        for l,u in sorted(gaps)+[(6,6)]:
            if l>cursor:
                a.box((l+cursor)/2,0,2.25,l-cursor,.36,3.9,'plaster')
                a.box((l+cursor)/2,-.19,.56,l-cursor,.06,.52,'shade')
            cursor=u
        for x,w in windows:
            a.box(x,0,.98,w,.36,1.36,'plaster')
            a.box(x,-.19,.56,w,.06,.52,'shade')
            a.box(x,0,3.78,w,.36,.84,'plaster')
            a.box(x,-.14,1.63,w+.24,.47,.105,'chalk')
            a.box(x,-.16,3.43,w+.28,.23,.14,'brick')
            a.box(x,.02,2.51,w,.04,1.68,'glass')
            for i in range(4):a.box(x+w*(i/3-.5),-.04,2.51,.055,.13,1.7,'paint')
            for z in [1.71,2.78,3.31]:a.box(x,-.04,z,w,.135,.064,'paint')
        a.box(0,0,4.36,12,.4,.32,'brick')
        a.box(0,-.09,4.56,12.27,.55,.13,'chalk')
        for x in [-5.81,5.81]:
            a.box(x,-.2,2.28,.34,.18,4.1,'brick')
            for j in range(17):a.box(x,-.296,.36+j*.23,.35,.024,.021,'slab')
        if front:
            a.box(0,0,3.45,1.7,.36,1.5,'plaster')
            for x in [-.86,.86]:
                a.box(x,-.1,1.5,.1,.25,2.4,'iron')
                a.rod((x,-.22,2.24),(x,-1.34,2.86),.045,'iron')
            a.box(0,-.77,2.91,2.65,1.72,.13,'lead')
            for j in range(14):a.box(-1.3+.2*j,-.77,3,.047,1.72,.055,'zinc')
            a.box(0,-.23,3.44,1.53,.1,.44,'enamel')
            # Raised station number on the enamel lintel
            for x,bars in [(-.42,'bcefg'),(-.095,'adef'),(.40,'abdeg')]:
                for label,u,v,w,h in [('a',0,.122,.18,.029),('g',0,0,.18,.029),('d',0,-.122,.18,.029),('f',-.08,.061,.029,.127),('b',.08,.061,.029,.127),('e',-.08,-.061,.029,.127),('c',.08,-.061,.029,.127)]:
                    if label in bars:a.box(x+u,-.291,3.44+v,w,.019,h,'paper')
            a.box(.148,-.291,3.44,.106,.019,.027,'paper')
            for x in [-5.52,5.49]:
                a.bend([(x,-.48,4.66),(x,-.48,4.06),(x,-.32,3.86),(x,-.32,.42),(x,-.68,.22)],.074,'zinc')
                for z in [1,2.9]:a.box(x,-.27,z,.2,.2,.07,'lead')
            a.line([(-5.4,-.23,3.88),(5.4,-.23,3.88),(5.4,-.23,1)],.03,'tar')
            for x in [-3.1,1.32,5.3]:
                a.box(x,-.31,3.76,.36,.27,.15,'iron')
                a.box(x,-.33,3.64,.29,.22,.11,'paper')
            a.box(-1.29,-.29,1.44,.49,.25,.68,'steel')
            a.box(-1.29,-.426,1.44,.42,.04,.57,'paint')
            for j in range(3):
                a.bend([(-1.42+.083*j,-.23,1.69),(-1.42+.083*j,-.23,3.97+.052*j),(-5.71,-.23,3.97+.052*j)],.019,'lead')
            for x in [-4.6,-2,3.8]:
                for j in range(5):
                    a.box(x+random.uniform(-.24,.24),-.186,.88+.104*j,random.uniform(.26,.65),.023,.095,'brick')
        a.finish()
    door('Main leaf',(-.81,-4.01,.31),1.14,2.37,-1.79)
    door('Service leaf',(.81,-4.01,.31),.48,2.37,pi)
    a=Part(Y,'Entrance landing')
    for y,h,d in [(-4.76,.3,1.44),(-5.68,.17,.4)]:
        a.box(0,y,h/2,2.72,d,h,'slab')
        a.box(0,y-d/2,h-.045,2.74,.06,.08,'chalk')
    a.finish()
    for s in [-1,1]:
        a=Part(S,'Return wall',(s*5.82,0,0),s*pi/2,.006)
        a.box(0,0,2.4,7.28,.36,4.2,'plaster')
        a.box(0,-.19,.57,7.28,.1,.55,'shade')
        a.box(0,0,4.46,7.3,.51,.22,'brick')
        for x in [-2,1.9]:
            a.box(x,-.21,3.38,1.52,.1,1.02,'tar')
            for j in range(9):a.box(x,-.31,2.95+.106*j,1.42,.16,.046,'steel')
        for z in [2.4,2.55]:a.rod((-3.7,-.26,z),(3.7,-.26,z),.045,'lead')
        a.finish()
    a=Part(R,'Roof | standing seam',(0,0,4.64),edge=.006)
    a.box(0,0,.015,12.7,8.8,.16,'lead')
    for j in range(23):
        x=(j-11)*.55
        a.box(x,0,.11,.544,8.78,.055,random.choice(['zinc','ash','shade','steel']))
        a.box(x+.26,0,.17,.036,8.78,.09,'lead')
    for y in [-4.44,4.44]:a.box(0,y,.045,12.8,.16,.17,'steel')
    for x,y in [(-4,1.9),(2.7,.7)]:
        a.box(x,y,.23,1.6,1.32,.21,'basalt')
        for j in range(6):a.box(x,y,.4+j*.098,1.34,1.04,.061,'steel' if j%2 else 'tar')
        a.box(x,y,1,1.7,1.36,.15,'lead')
    for x in [4.5,5.1]:
        a.post(x,2,.14,1.45,.16,'rust')
        a.post(x,2,1.59,.18,.33,'lead',20,.09)
    a.finish().rotation_euler.x=.023
    a=Part(I,'Room partitions',edge=.009)
    a.box(-3.99,0,2.25,3.36,.16,3.9,'plaster')
    for y in [-1.85,1.85]:
        for offset in [-1.18,1.18]:
            a.box(-2.22,y+offset,2.25,.18,1.29,3.9,'plaster')
            a.box(-2.12,y+offset,1,.04,1.29,1.4,'paint')
        a.box(-2.22,y,3.43,.18,1.08,1.54,'plaster')
        door('Internal door',(-2.32,y-.53,.31),1.03,2.31,pi,'patina')
    a.finish()
    a=Part(S,'Wall lights and service tray',edge=.003)
    for x in [-4.23,0,3.94]:
        a.box(x,3.51,3.64,1.32,.19,.26,'lead')
        a.box(x,3.39,3.64,1.2,.09,.16,'paper')
    a.finish()
    a=Part(S,'East cable tray',edge=.003)
    for z in [3.15,3.27]:
        a.rod((5.52,-3.6,z),(5.52,3.56,z),.045,'iron')
    for y in [-3,-1,1,3]:a.box(5.56,y,3.08,.35,.08,.07,'lead')
    a.finish()
    a=Part(R,'Industrial luminaires',edge=.005)
    for x in [-4,0,4]:
        for y in [-2,2]:
            a.box(x,y,4.05,1.5,.33,.15,'lead')
            for u in [-.55,.55]:a.post(x+u,y,4.1,.5,.018,'tar')
            for v in [-.08,.08]:a.rod((x-.65,y+v,3.96),(x+.65,y+v,3.96),.046,'paper')
    a.finish()



