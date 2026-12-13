from core import *
from mathutils import Matrix
colors.update(plaster='c5b99d',chalk='e1d8bd',brick='9e6046',mortar='754b39',paint='57776e',
 enamel='325965',steel='798788',lead='505958',tar='292e2d',zinc='92948b',patina='626f59',
 ochre='d79a45',signal='b64326',umber='715039',timber='98744e',paper='eee1bf',cool='527481',
 shade='858173',tile='afa794',blue='386784',basalt='424443',linen='d2c49f',moss='687337')
S,R,I,P,T,E,O,Y,D,F,H=['STATION_'+s for s in 'STRUCTURE ROOF INTERIOR PUMPS PIPEWORK ELECTRICAL OPERATOR_ROOM YARD PROPS FENCE INTERACTIVE_PLACEHOLDERS'.split()]
origin=Vector()
def setup(c):
    global origin
    origin=Vector(c['origin'])
    random.seed(c['seed'])

# Each assembly owns its local pivot, including hinged leaves and valve wheels.
class Part:
    def __init__(self,g,n,p=(0,0,0),angle=0,edge=.012):
        self.g,self.n,self.p,self.angle,self.edge=g,n,Vector(p),angle,edge
        self.v,self.f,self.ids,self.m=[],[],[],[]
    def add(self,rings,m):
        a=len(self.v)
        k=len(rings[0])
        for ring in rings:self.v.extend(ring)
        b=len(self.v)-k
        self.f.extend([tuple(reversed(range(a,a+k))),tuple(range(b,b+k))])
        for j in range(a,b,k):
            for i in range(k):
                u=j+i
                v=j+(i+1)%k
                self.f.append((u,v,v+k,u+k))
        if m not in self.m:self.m.append(m)
        self.ids.extend([self.m.index(m)]*(len(self.f)-len(self.ids)))
    def box(self,x,y,z,w,d,h,m,ang=0):
        self.add([[(x+i*cos(ang)-j*sin(ang),y+i*sin(ang)+j*cos(ang),z+l)
                   for i,j in [(-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2)]] for l in (-h/2,h/2)],m)
    def rod(self,a,b,r,m,k=16,end=None):
        a,b=Vector(a),Vector(b)
        mat=(b-a).to_track_quat('Z','Y').to_matrix()
        self.add([[v+mat@Vector((w*cos(t*tau/k),w*sin(t*tau/k),0)) for t in range(k)]
                  for v,w in [(a,r),(b,end if end!=None else r)]],m)
    def post(self,x,y,z,h,r,m,k=16,end=None):
        self.rod((x,y,z),(x,y,z+h),r,m,k,end)
    def line(self,pts,r,m,k=12):
        for a,b in zip(pts,pts[1:]):self.rod(a,b,r,m,k)
    def bend(self,pts,r,m):
        path=[Vector(pts[0])]
        for a,b,c in zip(pts,pts[1:],pts[2:]):
            a,b,c=map(Vector,(a,b,c))
            w=min((a-b).length*.48,(c-b).length*.48,r*2.7)
            u=b+(a-b).normalized()*w
            v=b+(c-b).normalized()*w
            for i in range(9):
                t=i/8
                path.append((1-t)**2*u+2*t*(1-t)*b+t*t*v)
        path.append(Vector(pts[-1]))
        rings=[]
        normal=(path[1]-path[0]).orthogonal().normalized()
        for j,v in enumerate(path):
            tangent=(path[min(j+1,len(path)-1)]-path[max(j-1,0)]).normalized()
            side=tangent.cross(normal).normalized()
            normal=side.cross(tangent)
            rings.append([v+r*(normal*cos(i*tau/24)+side*sin(i*tau/24)) for i in range(24)])
        self.add(rings,m)
    def finish(self):
        o=mesh(self.g,self.n,self.v,self.f,self.m)
        o.data.polygons.foreach_set('material_index',self.ids)
        o.location=origin+self.p
        o.rotation_euler.z=self.angle
        if self.edge:
            mod=o.modifiers.new('Edge highlights','BEVEL')
            mod.width=self.edge
            mod.segments=2
            mod.use_clamp_overlap=False
            mod.angle_limit=.7
        return o

def wheel(name,p,r=.22):
    a=Part(H,name,p,edge=0)
    a.line([(r*cos(i*tau/32),r*sin(i*tau/32),0) for i in range(33)],.022,'signal')
    for i in range(5):a.rod((0,0,0),(r*cos(i*tau/5),r*sin(i*tau/5),0),.014,'signal')
    a.post(0,0,-.045,.09,.05,'rust')
    a.finish()

def dial(a,x,y,z,r):
    a.rod((x,y,z),(x,y-.068,z),r,'tar',24)
    a.rod((x,y-.069,z),(x,y-.079,z),r*.84,'paper',24)
    a.rod((x,y-.084,z),(x+r*.48,y-.084,z+r*.48),r*.06,'signal',7)
    for i in range(7):
        t=i*pi/6
        a.rod((x+.62*r*cos(t),y-.083,z+.62*r*sin(t)),(x+.77*r*cos(t),y-.083,z+.77*r*sin(t)),.004,'tar',5)

