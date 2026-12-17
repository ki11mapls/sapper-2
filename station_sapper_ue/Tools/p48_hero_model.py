"""Valley hero modules. Blender 5.3 background, centimetres in Valley axes. No source mesh edits."""
import bpy, math, random, json, struct, sys
from pathlib import Path
from mathutils import Vector as V, Matrix
from math import sin,cos,pi,tau
root=Path(__file__).resolve().parents[1]
out=root/'Art/Parallel48/Hero'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(4809)
U=rng.uniform
def begin():
    global vertices,polys,indices,smooth,slots
    vertices=[]; polys=[]; indices=[]; smooth=[]; slots=[]
begin()
def geom(mat,points,faces,soft=0):
    if mat not in slots:slots.append(mat)
    offset=len(vertices)
    vertices.extend([(y*.01,x*.01,z*.01) for x,y,z in points])
    for i,f in enumerate(faces):
        polys.append(tuple(offset+k for k in reversed(f)))
        indices.append(slots.index(mat)); smooth.append(i<soft)
def save(name,bevel=0):
    if ('--feeder' in sys.argv and name!='Feeder') or ('--boards' in sys.argv and not name.startswith('Battens')):
        begin();return
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],polys)
    for k in slots:
        mat=bpy.data.materials.get(k) or bpy.data.materials.new(k)
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',indices)
    mesh.polygons.foreach_set('use_smooth',smooth)
    mesh.update()
    assert not mesh.validate(),name
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(ob)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=ob
    ob.select_set(True)
    if bevel:
        b=ob.modifiers.new('Rolled edge','BEVEL')
        b.width=bevel*.01;b.segments=2;b.limit_method='ANGLE';b.angle_limit=.72
        b.use_clamp_overlap=False;b.harden_normals=True
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,
                              export_yup=True,export_animations=False,export_apply=True,export_texcoords=False)
    print('VALLEY',name,len(polys),slots)
    begin()
def shell(m,ringA,ringB,soft=False):
    n=len(ringA)
    sides=[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    geom(m,ringA+ringB,sides+[tuple(reversed(range(n))),tuple(range(n,2*n))],n if soft else 0)
def box(m,p,s,rot=0):
    r=rot if isinstance(rot,Matrix) else Matrix.Rotation(rot,3,'Z')
    ring=lambda h:[V(p)+r@V((x*s[0]*.5,y*s[1]*.5,h*s[2]*.5)) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    shell(m,ring(-1),ring(1))
def rod(m,a,b,r,n=10,r2=None):
    a=V(a); b=V(b); axis=(b-a).normalized()
    u=axis.orthogonal().normalized();v=axis.cross(u)
    unit=[u*cos(tau*i/n)+v*sin(tau*i/n) for i in range(n)]
    shell(m,[a+t*r for t in unit],[b+t*(r if r2 is None else r2) for t in unit],n>=10)
def disc(m,x,y,z,r,h,n=32,r2=None):
    rod(m,(x,y,z-h/2),(x,y,z+h/2),r,n,r2)
def pipe(m,pts,r,n=10):
    for a,b in zip(pts,pts[1:]):rod(m,a,b,r,n)
def arc(m,x,y,z,r,t,a=0,b=tau,n=36):
    pipe(m,[(x+r*cos(a+(b-a)*i/n),y+r*sin(a+(b-a)*i/n),z) for i in range(n+1)],t,8)
def torus(m,c,r,t,n=64,axis='Z'):
    pts=[]; faces=[]
    rot=Matrix.Rotation(0 if axis=='Z' else pi/2,3,'Y' if axis=='X' else 'X')
    for i in range(n):
        for j in range(8):
            w=r+t*cos(j*tau/8)
            pts.append(V(c)+rot@V((w*cos(i*tau/n),w*sin(i*tau/n),t*sin(j*tau/8))))
            p=i*8+j;q=i*8+(j+1)%8
            faces.append((p,(p+8)%(n*8),(q+8)%(n*8),q))
    geom(m,pts,faces,len(faces))
S='Steel'; O='Oxide'; C='Sill'; D='Band'; G='Green'; P='Pane'; Z='Galvanised'
def tank(num,h,m):
    r=234
    def at(a,d,z):return (d*cos(a),d*sin(a),z)
    # Continuous new shell hides the two original 24-sided drums in the combined static yard.
    disc('Foundation',0,0,20,251,54,104,245)
    disc(S,0,0,51,243,9,112)
    disc(m,0,0,(h+51)/2,r,h-51,128)
    for i in range(24):
        a=i*tau/24
        box(O,at(a,240,61),(19,6,17),a)
        disc(Z,*at(a,246,57),2.35,8,6)
    for i in range(6):
        z=55+(h-55)*i/6
        torus(O if i in (0,5) else S,(0,0,z),r,1.42,128)
        if i in (0,4):disc(S,0,0,z+4,236,5,128)
        for k in range(9):
            a=(k+i*.46)*tau/9
            rod(S,at(a,r-.25,z),at(a,r-.25,z+(h-55)/6),.85,6)
    disc(S,0,0,h+1,241,7,128)
    disc(m,0,0,h+25,237,43,128,45)
    for k in range(18):
        a=k*tau/18
        rod(S,at(a,236,h+5),at(a,44,h+47),1,6)
    for radius,z,ht,material in [(49,h+48,5,S),(38,h+60,21,Z),(45,h+71,4,O),(43,h+74,3,S),(28,h+83,15,G),(34,h+91,4,S)]:
        disc(material,0,0,z,radius,ht,48)
    for i in range(16):disc(Z,*at(i*tau/16,40,h+75),1.85,6,6)
    # Caged access and platform with toe board. Keep the climbing opening clear in the guard.
    a=pi+(.26 if num==1 else -.53);u=V(at(a,1,0));v=V((-u.y,u.x,0))
    def loc(x,y,z):return u*x+v*y+V((0,0,z))
    for y in [-26,26]:
        rod(O,loc(255,y,35),loc(255,y,h+112),3.0,12)
        for z in range(62,h,116):rod(S,loc(229,y,z),loc(255,y,z),2.4)
    for z in range(62,h+31,28):rod(Z,loc(255,-26,z),loc(255,26,z),1.67)
    for z in list(range(235,h+55,80))+[h+95]:
        pipe(O,[loc(268+42*cos(i*pi/20),42*sin(i*pi/20),z) for i in range(-12,13)],1.75)
    for i in [-12,-6,0,6,12]:
        q=loc(268+42*cos(i*pi/20),42*sin(i*pi/20),235)
        rod(S,q,q+V((0,0,h-140)),1.28)
    for side in (-1,1):
        for y in (41,85):
            rod(S,loc(204,y*side,h-94),loc(278,y*side,h+18),3.2)
            rod(S,loc(278,y*side,h+18),loc(278,y*side,h+111),2)
        box(S,loc(246,side*66,h+18),(89,73,6),a)
        for z in [h+67,h+112]:
            pipe(O,[loc(255,side*26,z),loc(283,side*42,z),loc(283,side*100,z),loc(202,side*100,z)],2.2)
    box(Z,loc(173,0,h+20),(97,202,5),a)
    for i in range(-6,7):box(S,loc(173,i*14,h+23),(94,2,1.3),a)
    for z in (h+65,h+111):arc(O if z==h+111 else S,0,0,z,224,2.4,a+.46,a+tau-.46,70)
    for i in range(15):
        b=a+.46+(tau-.92)*i/14
        rod(S,at(b,224,h+2),at(b,224,h+111),2.2)
    # Blind flange on the service side and return line to the manifold.
    for b,z,radius in [(a+.68,161,39),(a-.55,266,23)]:
        rod(S,at(b,218,z),at(b,261,z),radius,40)
        va=V((-sin(b),cos(b),0));vz=V((0,0,1))
        for d in (254,262):rod(O,at(b,d,z),at(b,d+5,z),radius+9,48)
        rod(m,at(b,267,z),at(b,270,z),radius,40)
        for i in range(16):
            p=va*((radius+4)*cos(i*pi/8))+vz*((radius+4)*sin(i*pi/8))
            rod(Z,p+V(at(b,251,z)),p+V(at(b,271,z)),2.6,6)
    for y in [-1,1]:
        b=a+1.4*y
        pipe(S,[at(b,229,100),at(b,257,100),at(b,271,114),at(b,271,h-54),at(b,257,h-40),at(b,225,h-40)],7,14)
        for z in range(140,h-68,108):
            rod(O,at(b,228,z),at(b,274,z),3)
            disc(Z,*at(b,271,z),10.2,5,16)
    save('Filter'+str(num))
tank(1,705,'Tank')
tank(2,824,'Enamel')

# Surveyed origin (10400,15300,3006). Existing door, NS-2 enamel sign and working interior remain visible.
B='Brick'; L='Render'; H='Foundation'
windows=[(-511,-331),(-258,-123),(142,297),(367,523)]
def faceskin():
    for k,(a,b) in enumerate(windows):
        c=(a+b)/2; w=b-a
        box(H,(-9,c,35),(24,w+65,72))
        box(D,(-11,c,71),(27,w+65,7))
        box(L,(-5,c,111),(16,w+50,75))
        box(C,(-15,c,149),(44,w+32,13))
        box(Z,(-18,c,157),(42,w+24,3),Matrix.Rotation(-.09,3,'Y'))
        for y in (a-6,b+6):
            box('Lime',(-2,y,244),(32,13,170))
            box(S,(-4,y+(5 if y<a else -5),245),(24,5.2,170))
        for z in (163,263,328):box(S,(-1,c,z),(25,w,4))
        for j in range(1,5):box(G,(3,a+j*w/5,245),(17,3.8,166))
        for j in range(5):
            box('Cloud' if (j+k)%3 else P,(12,a+w*(j+.5)/5,296),(6,w/5-2,60))
        box(C,(-12,c,339),(35,w+27,15))
        box('Lintel',(-5,c,385),(21,w+63,76))
        for j in range(int(w/8)+1):
            box(B,(-19,a+j*8,359),(8,7.3,21))
    # Corner returns, alternating courses and belt mouldings.
    for i,y in enumerate((-581,-294,-100,116,331,581)):
        w=[47,45,33,28,40,47][i]
        box(B,(-8,y,235),(39,w,355))
        box(H,(-11,y,38),(46,w+8,78))
        for z,t in [(76,9),(404,12),(420,18)]:
            box(C,(-10,y,z),(46,w+8,t))
        for j in range(11):
            box('Burnt',(-29,y,96+j*29.6),(5,w-1,6.6))
    for side in (-1,1):
        for x in [6,242,504,749]:
            box(B,(x,side*609,210),(48,42,424))
            box(H,(x,side*609,34),(59,49,76))
            box(C,(x,side*609,419),(61,56,22))
        for c in [124,373,627]:
            box(L,(c,side*599,249),(225,24,339))
            box(H,(c,side*601,40),(224,28,80))
            for z in (80,399):box(C,(c,side*610,z),(231,22,10))
            if c==373:
                box(B,(c,side*613,252),(183,15,139))
                box(C,(c,side*617,180),(200,27,13))
                box(C,(c,side*617,328),(200,27,14))
            else:
                box(S,(c,side*616,270),(172,16,128))
                for j in range(6):
                    for k in range(3):
                        box(P if (j+2*k)%5 else 'Cloud',(c+27.7*(j-2.5),side*625,230+40*k),(24,4,36))
                box(C,(c,side*623,205),(187,31,9))
                box(C,(c,side*623,342),(190,31,14))
    # Recessed overhead portal, stone jambs around the functional metal door.
    for sign in (-1,1):
        box(C,(-14,sign*89,164),(34,12,270))
        box(S,(-33,sign*89,164),(6,11,266))
        box(D,(-23,sign*89,48),(36,17,42))
        for z in [91,212,283]:rod(Z,(-40,sign*89,z),(-34,sign*89,z),2,8)
    box(C,(-16,0,303),(41,207,14))
    for y in (-97,97):rod(S,(-25,y,361),(-117,y,314),2.6)
    box(S,(-72,0,311),(114,229,6))
    for y in range(-110,112,11):
        box(Z,(-72,y,315),(116,3.7,3.7))
    box(G,(-129,0,308),(6,232,13))
    # Cornice, parapet and vented gable with a full-width pitched seam roof.
    for x in (-12,792):
        for z,depth,ht,m in [(419,57,15,'Lime'),(430,73,9,D),(438,91,9,C)]:
            box(m,(x,0,z),(depth,1255,ht))
        ring=lambda k:[(x+k,-623,438),(x+k,623,438),(x+k,0,603)]
        shell(B,ring(-22),ring(22))
        box(D,(x-23,0,487),(17,163,66))
        for j in range(8):box(Z,(x-32,0,462+j*7.4),(9,153,3.6),Matrix.Rotation(.25,3,'Y'))
    for side in [-1,1]:
        a=-side*.258
        rot=Matrix.Rotation(a,3,'X')
        box('Roof',(394,side*325,527),(925,684,15),rot)
        for x in range(-58,865,48):
            box(S,(x,side*325,536),(4.5,684,7),rot)
        for x in (-74,858):
            box(Z,(x,side*325,522),(18,698,31),rot)
        box(S,(394,side*651,439),(949,21,21))
        for x in [25,764]:
            xx=x-64 if x==25 else x+62
            pipe(Z,[(xx,side*652,443),(xx,side*652,414),(xx,side*635,395),(xx,side*635,43),(xx-20,side*635,25)],6,16)
            for z in range(65,400,80):
                disc(O,xx,side*635,z,7.5,4,16)
                box(S,(xx+(13 if xx<0 else -13),side*631,z),(31,12,3))
    # Offset lantern spanning the machine bay. Translucent wired panes simulated by opaque milky glass.
    box(S,(428,0,636),(507,304,139))
    for side in (-1,1):
        for i in range(10):
            for j in range(2):
                box('Cloud' if (j+i)%4 else P,(202+i*50,side*154,621+j*52),(45,6,47))
        for i in range(6):
            for j in range(2):box(P if (i+j)%3 else 'Cloud',(428+side*256,50*i-125,621+j*52),(6,45,47))
        rot=Matrix.Rotation(-side*.147,3,'X')
        box('Roof',(428,side*86,712),(551,176,14),rot)
        for i in range(12):box(S,(165+i*48,side*86,721),(4,174,6),rot)
    box(Z,(428,0,729),(559,24,10))
    for x,y,r,h in [(117,-383,36,714),(716,388,42,658)]:
        disc(S,x,y,524,r+18,75)
        disc(Z,x,y,(545+h)/2,r,h-545)
        for z in range(561,h,43):disc(O,x,y,z,r+3,4)
        disc(S,x,y,h-4,r+12,14)
        for i in range(4):rod(Z,(x+r*cos(i*pi/2),y+r*sin(i*pi/2),h),(x+r*cos(i*pi/2),y+r*sin(i*pi/2),h+26),2.5)
        disc('Roof',x,y,h+34,r+23,24,32,8)
    save('HallRevetment',.53)
faceskin()

# Four independent stretches with rotted tongues, split tops and broken rails.
for j in range(4):
    for y in (-157,0,157):
        box('Wood',(5,y,49),(11,12,135))
        box('Wood',(5,y,116),(13,14,2),Matrix.Rotation(.09,3,'X'))
        for z in [24,83]:
            rod(S,(-8,y,z),(12,y,z),1.85)
    for z in [25,83]:
        box('Wood',(-3,0,z),(6,332,10),Matrix.Rotation(U(-.016,.016),3,'X'))
    if j in [1,2]:box('Wood',(8,69,55),(5,151,9),Matrix.Rotation(.38,3,'X'))
    # High Megascans section supplies both rails and the upright. Keep just the front boards.
    if '--boards' in sys.argv:begin()
    for i in range(22):
        if '--boards' in sys.argv and ((j==1 and i in (4,5,6,16)) or (j==2 and i in (7,17)) or (j==3 and i in (14,15,16,19)) or (j==0 and i in (3,12))):continue
        y=(i-10.5)*15
        h=U(108,124)
        if i in (3+j*2,15+j):h=U(52,80)
        lean=U(-4,4) if i not in (7,13) else U(-10,-5)
        w=U(5.4,6.7);x=U(-10.2,-9.6)
        m=rng.choice(['Picket','Picket','Wood','Wash','Picket','Wash'])
        pts=[(-w,U(-3,6)),(w,U(-4,5)),(w-.15,h*.41),(w-.6,h*.43),(w,h*.64),(w,h-U(4,8)),
            (w-2,h-.8),(2,h-U(0,2)),(1.7,h-U(3,17)),(.9,h),(0,h+U(0,2)),(-w,h-U(3,9)),(-w+.4,h*.58)]
        pp=lambda d:[(x+d+z*.01,y+a+lean*z/h,z) for a,z in pts]
        shell(m,pp(-1.6),pp(1.6))
        for z in [51,100]:
            if z<h-6:rod(O,(x-2.1+z*.01,y+lean*z/h,z),(x+z*.01,y+lean*z/h,z),.75,8)
    save(('Battens' if '--boards' in sys.argv else 'Paling')+str(j),.105)
# Bodywork for the existing two-tone service van. Local origin 1700 2300 100.
def van():
    M='Coach'; K='Rubber'
    def coachring(w,l,r,z):
        pts=[]
        for i,(x,y) in enumerate(((w-r,l-r),(-w+r,l-r),(-w+r,-l+r),(w-r,-l+r))):
            for j in range(9):
                a=(i+j/8)*pi/2
                pts.append((x+r*cos(a),y+r*sin(a),z))
        return pts
    rows=[(102,228,16,191),(103,229,16,199),(101,228,20,211),(97,223,29,220),(84,214,36,224)]
    for a,b in zip(rows,rows[1:]):shell('Ivory',coachring(*a),coachring(*b),True)
    shell(S,coachring(105,230,17,189),coachring(105,230,17,193),True)
    for x in range(-65,75,22):box('Ivory',(x,0,224),(7,348,3))
    # Crown rack and luggage.
    for sign in (-1,1):
        for y in [-160,-72,16,104]:
            box(S,(sign*95,y,211),(5,6,36))
            box(Z,(0,y,229),(194,6,5))
            rod(S,(sign*94,y,230),(sign*94,y,251),1.67)
        for z in (232,251):rod(S,(sign*94,-164,z),(sign*94,109,z),2.1)
    for x in range(-85,92,17):box(S,(x,-27,233),(3,270,3))
    box('Tarp',(-26,-98,252),(98,108,38))
    for y in [-135,-66]:box(K,(-26,y,252),(100,6,41))
    # Projecting front, divided windscreen, side panels, rain strips, mirror stalks.
    box(M,(0,221,89),(192,16,77))
    for s in [-1,1]:
        box(K,(s*47,226,156),(94,7,67),Matrix.Rotation(.091,3,'X'))
        box(P,(s*47,229,156),(87,6,58),Matrix.Rotation(.091,3,'X'))
        box(M,(s*96,218,156),(7,16,68),Matrix.Rotation(.091,3,'X'))
        rod(K,(s*69,236,129),(s*49,236,150),1.3)
        rod(K,(s*73,236,147),(s*24,236,152),1.65)
        for y in [-209,-111,-17,93,207]:
            box(K,(s*99,y,82),(4,1.3,96))
            box(M,(s*100,y,156),(4,6,67))
        for i,(y,w) in enumerate([(-160,89),(-64,86),(38,100),(150,104)]):
            box(K,(s*99,y,156),(5,w,63))
            box(P,(s*102,y,156),(3,w-7,56))
            box(M,(s*99,y,94),(4,w+6,53))
            if i>=2:
                box(Z,(s*104,y+14,155),(2,2,54))
                box(K,(s*102,y-w/2+14,112),(4,17,3))
        for z in (71,122):box(M,(s*101,0,z),(4,431,3))
        for i in range(8):box(K,(s*102,-187,81+i*4),(3,28,2.1))
        for y in [-140,140]:
            a=lambda x:(s*x,y,35)
            rod(K,a(68),a(111),39,48)
            torus(K,a(108),32,7,48,'X')
            rod(Z,a(111),a(114),23.5,40)
            torus(M,a(114),21,2.2,40,'X')
            rod(S,a(112),a(116),12,36)
            rod(Z,a(115),a(118),7,36)
            for i in range(6):
                b=lambda x:(s*x,y+16*cos(i*pi/3),35+16*sin(i*pi/3))
                rod(K,b(114),b(115),3.7)
            for i in range(38):
                box(K,(s*94,y+39*cos(i*tau/38),35+39*sin(i*tau/38)),(33,2,4.4),Matrix.Rotation(i*tau/38,3,'X'))
            pipe(M,[(s*103,y+45*cos(i*pi/24),35+46*sin(i*pi/24)) for i in range(25)],3.6)
            box(K,(s*94,y-43,27),(24,3,33))
        f=lambda d:(s*73,d,95)
        rod(S,f(228),f(233),15,32)
        rod('Light',f(233),f(234),12,32)
        torus(Z,f(234),12.8,1.6,32,'Y')
        rod(O,(s*74,229,117),(s*74,233,117),5.4,20)
        box(S,(s*85,236,47),(8,18,21))
        pipe(S,[(s*102,196,125),(s*125,202,166),(s*103,183,166)],1.8)
        box(K,(s*125,202,164),(6,8,26),.33*s)
    box(M,(0,229,155),(4,8,68),Matrix.Rotation(.091,3,'X'))
    box(K,(0,230,92),(107,6,53))
    for z in range(70,118,6):box(M,(0,234,z),(103,3,3))
    for x in (-48,0,48):box(Z,(x,235,93),(3,3,49))
    box(S,(0,235,48),(210,15,20))
    box('Ivory',(0,244,49),(49,3,12))
    for i in range(7):box(K,(i*6-18,246,49),(3,1,7))
    save('DepotVan',.36)
van()

# Soviet distribution line on existing foundations, porcelain caps and twin concrete stays.
def tower():
    def node(z,i):
        r=202*(1-z/1540)+45
        return V((r*(1 if i%4 in (0,1) else -1),r*(1 if i%4 in (1,2) else -1),z))
    for i in range(4):
        box(H,node(-8,i),(82,82,132))
        for z in range(0,1500,150):
            rod(S,node(z,i),node(z+150,i),7,8)
            rod(S,node(z,i),node(z,i+1),4.4,6)
            for s in [-1,1]:rod(Z,node(z,i),node(z+150,i+s),3.7,6)
    for z in (1000,1230,1460):
        k=385 if z==1230 else 313
        for sign in (-1,1):
            for x in (-52,52):
                rod(S,(x,0,z),(x,k*sign,z),6)
                rod(S,(x,0,z+106),(x,k*sign,z),4)
                for j in range(1,5):
                    rod(Z,(x,sign*k*j/5,z),(x,sign*k*(j+.5)/5,z+106*(.9-j/5)),3)
            rod(S,(-52,k*sign,z),(52,k*sign,z),5)
            rod(S,(0,k*sign,z),(0,k*sign,z-91),3)
            for h in range(13,89,9):disc('Cloud',0,k*sign,z-h,10,5,12,6)
    save('Truss')
tower()
poles=json.loads((root/'Content/Data/world.json').read_text())['instances']['Batch18']
def span(a,b,r):
    a=V(a);b=V(b)
    pipe('Rubber',[a.lerp(b,k/24)-V((0,0,(b-a).length*.17*k*(24-k)/576)) for k in range(25)],r,6)
def tie(i,s):
    p=poles[i][0]
    return V(p)+V((0,s*67,705))
poles[5][0]=[1324,3606,98]
poles.extend([[[5796,8615,1058]],[[5731,10248,1088]]])
for i,j in [(5,6),(6,1),(4,0),(7,8)]:
    for s in (-1,1):span(tie(i,s),tie(j,s),1.04)
for index,(p,*_) in enumerate(poles):
    box(H,V(p)+V((0,0,9)),(51,46,74))
    for s in [-1,1]:
        rod(H,V(p)+V((s*18,0,35)),V(p)+V((s*15,0,180)),8.7,8)
        for z in (68,139):
            box(S,V(p)+V((0,0,z)),(55,39,6))
    box(S,V(p)+V((0,0,671)),(12,169,10))
    for s in [-1,1]:
        for h in (683,694,705):disc('Ivory',*tie(index,s)[:2],p[2]+h,9.3,9,16,6.6)
save('Feeder')
# Substation feeder in the distance.
for k,z in [(313,1000),(385,1230),(313,1460)]:
    for s in (-1,1):span((0,k*s,z-91),(4210,k*s,z-91+75),1.45)
save('HighVoltage')
