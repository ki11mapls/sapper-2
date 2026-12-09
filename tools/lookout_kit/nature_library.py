"""A small draft kit: branched conifers, two light deciduous trees, granite shapes."""
import math,random,bmesh
from mathutils import Vector,Matrix
from modular_helpers import Geo

TAU=math.tau

def twig(g,points,radius,material,n=10):
    points=[Vector(p) for p in points]
    for i,(a,b) in enumerate(zip(points,points[1:])):
        f=1-i/max(1,len(points)-1)
        g.cylinder((a+b)/2,max(.008,radius*f),(b-a).length,material,n,b-a,radius_top=max(.006,radius*(f-.28)))

def ellipsoid(g,centre,dims,mat,seed,rotation=0,ragged=.12):
    rng=random.Random(seed)
    if mat in (2,3,4,5,6):
        # Broad serrated sprays keep the silhouette airy and conifer-like.
        # These are foliage masses, with no modelled individual needles.
        n=24;rz=Matrix.Rotation(rotation,3,'Z');c=Vector(centre);verts=[]
        for radius,z in ((.34,-.23),(1.0,-.015),(.60,.26),(.18,.35)):
            for j in range(n):
                a=j*TAU/n;edge=1.0 if j%2==0 else rng.uniform(.66,.82)
                rr=radius*edge*(1+rng.uniform(-.09,.09))
                p=Vector((math.cos(a)*dims[0]*.5*rr,math.sin(a)*dims[1]*.5*rr,
                    (z+rng.uniform(-.045,.045))*dims[2]))
                verts.append(c+rz@p)
        faces=[]
        for ring in range(3):
            for j in range(n):faces.append((ring*n+j,ring*n+(j+1)%n,(ring+1)*n+(j+1)%n,(ring+1)*n+j))
        faces.extend([tuple(reversed(range(n))),tuple(range(3*n,4*n))])
        g.add(verts,faces,mat);return
    bm=bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1)
    bm.verts.ensure_lookup_table();bm.verts.index_update()
    rz=Matrix.Rotation(rotation,3,'Z');centre=Vector(centre)
    verts=[]
    for v in bm.verts:
        p=v.co.copy();noise=1+ragged*(.45*math.sin(p.x*8+p.z*3+seed)+.35*math.cos(p.y*9-seed)+rng.uniform(-.35,.35))
        # Subtle scalloped masses stand for foliage sprays, not individual needles.
        p=Vector((p.x*dims[0]/2,p.y*dims[1]/2,p.z*dims[2]/2))*noise
        verts.append(centre+rz@p)
    g.add(verts,[tuple(v.index for v in f.verts) for f in bm.faces],mat)
    bm.free()

def trunk(g,height,radius,lean,seed,bark=0,tip_radius=.018):
    rng=random.Random(seed);rings=12;sides=16;v=[];f=[]
    for j in range(rings):
        t=j/(rings-1);z=height*t
        cx=lean[0]*t*t+.045*math.sin(t*9+seed)*t
        cy=lean[1]*t*t+.04*math.sin(t*11-seed)*t
        r=tip_radius+(radius-tip_radius)*(1-t)**.85
        if j==0:r*=1.35
        for i in range(sides):
            a=TAU*i/sides;rr=r*(1+.07*math.sin(i*4.8+seed))
            v.append((cx+rr*math.cos(a),cy+rr*math.sin(a),z))
    for j in range(rings-1):
        for i in range(sides):f.append((j*sides+i,j*sides+(i+1)%sides,(j+1)*sides+(i+1)%sides,(j+1)*sides+i))
    f.extend([tuple(reversed(range(sides))),tuple(range((rings-1)*sides,rings*sides))])
    g.add(v,f,bark)
    for i in range(5):
        a=i*TAU/5+rng.uniform(-.3,.3);d=Vector((math.cos(a),math.sin(a),0))
        twig(g,[(0,0,.33),d*(radius*1.8)+Vector((0,0,.09)),d*(radius*3.0)+Vector((0,0,-.10))],radius*.45,bark,10)
    return lambda t:Vector((lean[0]*t*t+.045*math.sin(t*9+seed)*t,lean[1]*t*t+.04*math.sin(t*11-seed)*t,height*t))

def pine(height,width,seed,kind='open'):
    rng=random.Random(seed);g=Geo();lean=(rng.uniform(-.35,.35),rng.uniform(-.35,.35))
    if kind=='wind':lean=(.8,-.25)
    if kind=='young':lean=(.08,-.06)
    radius=.023*height if kind!='young' else .021*height
    stem=trunk(g,height,radius,lean,seed)
    levels=7 if kind in ('open','wind') else 9
    bottom=.40 if kind=='open' else (.42 if kind=='wind' else .22)
    for layer in range(levels):
        t=bottom+(0.96-bottom)*layer/(levels-1)
        if 0<layer<levels-1:t+=rng.uniform(-.020,.020)
        node=stem(t)
        count=rng.choice((4,5,6));phase=layer*2.399+seed
        envelope=(1-(t-bottom)/(1.01-bottom))**.62
        for k in range(count):
            a=phase+k*TAU/count+rng.uniform(-.22,.22)
            if kind in ('open','wind') and rng.random()<.14:continue
            d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0))
            L=width*.5*envelope*rng.uniform(.78,1.15)
            if kind=='wind':L*=.58 if d.x<-.15 else 1.15
            tip=node+d*L+Vector((0,0,rng.uniform(.03,.21)*L))
            mid=node+d*L*.52-Vector((0,0,.09*L))
            twig(g,[node,mid,tip],max(.015,radius*.34*(1-t*.6)),0,10)
            # Several tapered, overlapping needle masses on each secondary twig.
            for j in (0,1,2):
                f=.43+j*.22;p=node+d*L*f+Vector((0,0,(f-.45)*L*.18))
                sprig=L*(.32-j*.055)
                for sign in (-1,1):
                    end=p+d*sprig*.36+side*(sign*sprig*.70)+Vector((0,0,.12))
                    twig(g,[p,end],max(.008,radius*.09),0,8)
                    sz=max(.24,min(.85,sprig*1.17))
                    ellipsoid(g,end,(sz*.82,sz*1.55,sz*.64),2+(layer+j+k)%3,seed*900+layer*90+k*9+j+(1 if sign>0 else 0),a-math.pi/2,.19)
            ellipsoid(g,tip,(max(.25,L*.34),max(.35,L*.57),max(.30,L*.31)),3,seed+layer*22+k,a-math.pi/2,.16)
    for i in range(6 if kind!='young' else 2):
        t=rng.uniform(.15,bottom);p=stem(t);a=rng.random()*TAU
        twig(g,[p,p+Vector((math.cos(a),math.sin(a),.1))*rng.uniform(.25,.6)],radius*.18,1,9)
    ellipsoid(g,stem(.97),(.30,.34,.58),3,seed+3,0,.16)
    return g

def spruce(height,width,seed):
    rng=random.Random(seed);g=Geo();stem=trunk(g,height,height*.021,(.12,-.1),seed)
    for layer in range(12):
        t=.14+layer*.068;node=stem(t);L=width*.5*(1-t)**.85
        count=5 if layer%2 else 6
        for k in range(count):
            a=layer*2.399+k*TAU/count+rng.uniform(-.12,.12)
            d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0));length=L*rng.uniform(.84,1.14)
            end=node+d*length-Vector((0,0,.13*length))
            twig(g,[node,node+d*length*.60-Vector((0,0,.18*length)),end],max(.012,.045*(1-t)),0,10)
            for j in range(4):
                f=.30+j*.21;p=node+d*length*f-Vector((0,0,.10*length))
                spread=max(.16,length*.30*(1-f*.45))
                for sign in (-1,1):
                    c=p+side*sign*spread*.40
                    ellipsoid(g,c,(spread*1.8,max(.30,length*.50),max(.20,spread*.80)),5+(j+k)%2,seed*1000+layer*55+k*7+j+(1 if sign>0 else 0),a-math.pi/2,.20)
    ellipsoid(g,stem(.94),(.32,.35,height*.14),5,seed,0,.20)
    return g

def aspen(height,width,seed):
    rng=random.Random(seed);g=Geo();stem=trunk(g,height*.92,height*.017,(.24,.16),seed,7)
    for j in range(11):
        t=.34+.052*j;p=stem(t);a=j*2.399+seed;d=Vector((math.cos(a),math.sin(a),0))
        L=width*.5*(.65+.35*math.sin(math.pi*j/11))*rng.uniform(.7,1)
        end=p+d*L+Vector((0,0,.24*L));twig(g,[p,p+d*L*.5,end],.025*(1-t*.6),7,10)
        for sign in (-1,1):
            side=Vector((-d.y,d.x,0));c=end+side*sign*.25
            ellipsoid(g,c,(width*.42,width*.35,height*.20),8+(j%2),seed*100+j*3+sign,a,.19)
    ellipsoid(g,stem(.98),(width*.65,width*.55,height*.27),8,seed+88)
    # The pale trunks get a few broad dark marks, without bark textures.
    for z in (.7,1.25,1.8,2.5):
        g.box((0,-height*.018,z),(height*.027,.008,.035),1)
    return g

def stone(dims,seed,flat=False):
    rng=random.Random(seed);bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1)
    # Rounded block shapes and fracture planes produce readable granite forms.
    planes=[(Vector((.87,.31,.38)).normalized(),.83),(Vector((-.55,.1,.83)).normalized(),.86)]
    if flat:planes.append((Vector((.1,-.08,1)).normalized(),.60))
    for v in bm.verts:
        p=v.co.copy();den=(abs(p.x)**3.8+abs(p.y)**3.8+abs(p.z)**3.8)**(1/3.8);p/=den
        p*=1+.035*math.sin(p.x*5+seed)+.025*math.cos(p.y*7-p.z*3+seed)
        for n,d in planes:
            distance=p.dot(n)-d
            if distance>0:p-=n*distance
        p.x+=.10*p.z+.04*p.y*p.z;p.y+=.07*p.z*p.z
        v.co=(p.x*dims[0]/2,p.y*dims[1]/2,p.z*dims[2]/2)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.verts.ensure_lookup_table();bm.verts.index_update();g=Geo()
    zmin=min(v.co.z for v in bm.verts)
    g.add([(v.co.x,v.co.y,v.co.z-zmin) for v in bm.verts],[tuple(v.index for v in f.verts) for f in bm.faces],10)
    bm.free();return g

def define_nature(kit):
    entries=[('N_Pine_Mature_A',pine(10.5,5.2,17),'Сосна · взрослая · открытая крона','08 Природа · деревья'),
      ('N_Pine_Mature_B',pine(9.0,4.3,29),'Сосна · компактная · неровная крона','08 Природа · деревья'),
      ('N_Pine_Wind',pine(7.5,4.4,43,'wind'),'Сосна · ветреный склон','08 Природа · деревья'),
      ('N_Pine_Young',pine(4.5,2.5,57,'young'),'Сосна · молодняк','08 Природа · деревья'),
      ('N_Spruce',spruce(8.4,4.2,71),'Ель · плотная крона','08 Природа · деревья'),
      ('N_Aspen',aspen(6.3,3.6,83),'Лиственное дерево · осина','08 Природа · деревья')]
    for name,g,label,family in entries:kit.define(name,g,label,family,'Основание ствола; верх +Z')
    for i,(dims,flat,label) in enumerate([((3.0,2.2,1.8),False,'Валун · массивный'),((1.7,1.5,2.1),False,'Камень · высокий скол'),((2.1,1.5,.65),True,'Камень · плоская плита'),((1.25,1.0,.9),False,'Булыжник · средний'),((.50,.40,.30),False,'Камень · мелкая осыпь')]):
        kit.define('N_Rock_'+str(i+1),stone(dims,97+i*13,flat),label,'09 Природа · камни','Нижняя точка камня; верх +Z')
    for name,master in kit.masters.items():
        for p in master.data.polygons:p.use_smooth=True
        if name.startswith('N_Rock_'):master.data.set_sharp_from_angle(angle=math.radians(20))
