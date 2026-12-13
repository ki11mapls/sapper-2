from rocks import *
import terrain
def build():
    g='Grove'
    for a,b in [(8,22),(11,67),(17,108),(51,126),(74,118),(117,119),(181,111),(190,85),(151,51),(109,26),(81,22),(45,74),(57,84),(99,69),(28,87),(11,33),(20,119),(34,131),(136,43),(66,12),(45,9),(16,25),(47,35),(88,92),(58,74),(178,72),(160,134)]:
        for i in range(13):
            x,y=a+R(-6,6),b+R(-4,4)
            z=ground(x,y)
            if (x-51)**2+(y-40)**2<32:continue
            if terrain.D[round(y/terrain.S),round(x/terrain.S)]<4 or z<0:continue
            if i<6:
                h=R(5,12)
                tube(g,'Trunk',(x,y,z-.8),(x,y,z+h*.85),.21,'wood',7,.08)
                for j in range(4):
                    t=z+h*(.21+j*.14)
                    tube(g,'Fir',(x,y,t),(x,y,t+h*.38),h*(.21-.035*j),random.choice(['pine','pine','leaf']),9,.035)
            else:
                for j in range(3):
                    rock(x+R(-1,1),y+R(-1,1),R(.5,1.3),.78,R(.5,1.8),i,random.choice(['leaf','sage']),g,'Scrub')
    for x,y,ang in [(17,61,.2),(23,62,.2),(15,57,1.77),(119,84,.2),(126,85,-.2),(130,80,1.35),(108,65,.4),(82,55,-.2)]:
        for j in range(-3,4):
            u,v=x+j*.86*cos(ang),y+j*.86*sin(ang)
            h=R(.35,2.1)
            box('Ruins','Broken wall',(u,v,ground(u,v)+h/2-.4),(.85,.68,h+.8),'slab',ang)
    x,y=23,17
    z=ground(x,y)
    g='Scale'
    def van(n,a,b,h,w,d,t,m):
        box(g,n,(x+a,y+b,z+h),(w,d,t),m,.0)
    van('UAZ',0,0,.81,4.42,1.93,.89,'van')
    van('Cab',0,0,1.59,4.3,1.87,.71,'van')
    van('Roof',0,0,2,4.34,1.94,.15,'slab')
    van('Windshield',2.16,0,1.58,.04,1.79,.61,'glass')
    van('Bumper',2.25,0,.48,.19,2,.19,'iron')
    for s in [-1,1]:
        for j in range(4):van('Window',-1.54+j*1.03,s*.94,1.58,.9,.03,.53,'glass')
        for a in [-1.4,1.4]:tube(g,'Wheel',(x+a,y+s*.8,z+.35),(x+a,y+s*1.055,z+.35),.39,'glass')
    for x,y in [(27,19),(84,79.4),(147,101)]:
        z=ground(x,y)
        for s in [-1,1]:
            tube(g,'Leg',(x+s*.13,y,z-.04),(x+s*.1,y,z+.88),.096,'iron')
            tube(g,'Arm',(x+s*.27,y,z+.82),(x+s*.21,y,z+1.36),.08,'coat')
        tube(g,'Jacket',(x,y,z+.78),(x,y,z+1.43),.2,'coat',10,.26)
        tube(g,'Head',(x,y,z+1.43),(x,y,z+1.75),.147,'slab',10)



