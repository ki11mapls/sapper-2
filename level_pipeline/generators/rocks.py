from core import *
import terrain
R=random.uniform
def reserved(x,y,r):
    return any(hypot((x-a)/(w+r),(y-b)/(h+r))<1.04 for a,b,w,h,k in terrain.protected)
def rock(x,y,a,b,h,rot,m='stone',g='Outcrops',n='Shale'):
    k=random.randint(6,9)
    rim=[(cos(t*tau/k)*R(.83,1.17),sin(t*tau/k)*R(.85,1.18)) for t in range(k)]
    layers=[]
    for z,r in [(-1.5,.87),(.26,1),(.85,.76),(1,.49)]:
        layers.append([(a*(u*r+z*.14),b*v*r,h*(z+.15*u+R(-.07,.07))) for u,v in rim])
    if reserved(x,y,a) or terrain.D[round(y/terrain.S),round(x/terrain.S)]<2.1+a:return
    o=rings(g,n,(x,y,ground(x,y)),layers,m)
    o.rotation_euler.z=rot
    return o
def build():
    for x,y,L,ang,H in [(10,81,39,.63,6),(26,98,33,.54,6),(52,111,21,.2,4),(40,84,17,.6,3),(51,93,15,.8,4),(75,96,13,.1,2),(66,72,11,.15,1.6),(101,95,20,.26,3),(115,113,13,.32,2),(81,39,23,.46,4),(94,34,32,.5,5),(121,49,32,.65,5),(143,59,32,.72,4),(161,72,21,.58,5),(179,93,23,1,4),(11,43,13,1,3),(44,30,9,.2,1.6),(130,70,10,.4,2),(156,82,16,.22,2.6),(30,69,12,.3,2)]:
        for j in range(int(L*1.45)):
            t=R(-.5,.5)*L
            v=R(-3,3)
            a=R(.9,3.6) if j<L*.48 else R(.24,1.4)
            rock(x+t*cos(ang)-v*sin(ang),y+t*sin(ang)+v*cos(ang),a,a*R(.42,.85),a*H*R(.24,.54),ang+R(-.35,.35),random.choice(['stone','ash','stone','dark']))
    for x,y in [(26,25),(36,30),(44,48),(50,35),(57,33),(40,22),(88,74),(94,77),(82,84),(66,84),(83,66),(78,45),(117,76),(42,49),(62,28),(71,34),(68,43),(58,29),(25,49),(86,58),(51,59),(108,73),(132,83),(116,96),(92,89),(37,60),(152,34),(180,50),(125,18),(195,57)]:
        for i in range(24):
            a=R(.08,.38) if i else 1.25
            rock(x+R(-3,3),y+R(-2,2),a,a*.76,a*R(.5,1.3),R(0,6),random.choice(['ash','stone','dark']))




