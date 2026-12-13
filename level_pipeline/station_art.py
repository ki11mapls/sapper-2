"""Run from repository root with blender -b -P level_pipeline/station_art.py."""
import bpy, mathutils, random, os
from math import *
from mathutils import Vector as V, Euler
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(940)
R=random.uniform
palette=dict(enamel='767e61',cap='b1ab8c',rubber='211f1a',pane='28393b',rim='817968',iron='474039',oxide='82472c',lamp='f8d391',amber='ca5624',brick='8a4836',clay='a65e40',lime='ad9980',cement='8e8a7b',wood='574331',pine='243f34',tip='47593a',reed='897944',olive='70703d')
mats={}
for k,h in palette.items():
    m=bpy.data.materials.new(k)
    m.diffuse_color=[(x/255)**2.2 for x in bytes.fromhex(h)]+[1]
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=m.diffuse_color
    bs.inputs["Roughness"].default_value=.86
    m.roughness=.85
    m.use_backface_culling=False
    mats[k]=m
verts,faces,keys=[],[],[]
origin=V((0,0,0))
rot=Euler().to_matrix()
def frame(p=(0,0,0),yaw=0):
    global origin,rot
    origin=V(p)
    rot=Euler((0,0,yaw)).to_matrix()
def piece(k,points,polys):
    i=len(verts)
    verts.extend(origin+rot@V(p) for p in points)
    faces.extend(tuple(i+a for a in f) for f in polys)
    keys.extend([k]*len(polys))
def loft(k,layers):
    n=len(layers[0])
    last=(len(layers)-1)*n
    fs=[tuple(reversed(range(n))),tuple(range(last,last+n))]
    for j in range(0,last,n):
        for i in range(n):
            a=j+i;b=j+(i+1)%n
            fs.append((a,b,b+n,a+n))
    piece(k,sum(layers,[]),fs)
def box(k,x,y,z,w,d,h,a=0,b=0,c=0):
    mat=Euler((a,b,c)).to_matrix()
    loft(k,[[V((x,y,z))+mat@V((i*w/2,j*d/2,t*h/2)) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for t in [-1,1]])
def rod(k,p,q,r,end=None,n=9):
    u=V(q)-V(p)
    mat=u.to_track_quat('Z','Y').to_matrix()
    loft(k,[[V(t)+mat@V((s*cos(i*tau/n),s*sin(i*tau/n),0)) for i in range(n)] for t,s in [(p,r),(q,r if end is None else end)]])
def save(name,bevel=0):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    used=list(dict.fromkeys(keys))
    for k in used:mesh.materials.append(mats[k])
    uv=mesh.uv_layers.new()
    for f,k in zip(mesh.polygons,keys):
        f.material_index=used.index(k)
        axis=max(range(3),key=lambda a:abs(f.normal[a]))
        for i in f.loop_indices:
            p=mesh.vertices[mesh.loops[i].vertex_index].co
            uv.data[i].uv=(p[(axis+1)%3]/2,p[(axis+2)%3]/2)
    if bevel:
        mod=obj.modifiers.new('Rolled edges','BEVEL')
        mod.width=bevel;mod.segments=2
        mod.harden_normals=True
        obj.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    verts.clear();faces.clear();keys.clear();frame()

# Pressed body, rounded corners and a shallow vaulted roof
def shell(k,profile):
    loft(k,[[(x*(l-r)+r*cos((j+i/6)*pi/2),y*(w-r)+r*sin((j+i/6)*pi/2),z)
        for j,(x,y) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]) for i in range(7)] for z,l,w,r in profile])
shell('enamel',[(.46,2.1,.88,.18),(.53,2.16,.94,.19),(1.2,2.16,.94,.21),(1.32,2.15,.94,.22),(1.91,2.08,.915,.28),(2,2.05,.91,.29)])
shell('cap',[(1.98,2.1,.96,.29),(2.03,2.1,.96,.29),(2.14,2,.87,.32),(2.2,1.8,.66,.35),(2.215,1.45,.43,.27)])
box('rubber',0,0,.4,3.8,1.5,.25)
for s in [-1,1]:
    box('iron',s*2.18,0,.51,.14,1.97,.145)
    for x,w in [(-1.43,.68),(-.58,.81),(.39,.84),(1.42,.78)]:
        for y,k,t in [(.935,'rubber',0),(.946,'pane',.055)]:
            box(k,x,s*y,1.615,w-t,.028,.54-t,.044*s)
        box('iron',x-.03,s*.965,1.62,.023,.02,.47)
    for x in [-1.87,-1.02,-.075,.913,1.89]:
        box('iron',x,s*.945,1.21,.015,.013,1.45)
    for x in [.69,1.06]:
        box('iron',x,s*.974,1.216,.164,.045,.036)
    for z in [.63,1.255]:
        box('enamel',0,s*.947,z,3.9,.026,.037)
    for x in [-1.3,1.08]:
        for y,t,r,k in [(.94,.025,.44,'rubber'),(.77,.24,.39,'rubber'),(1.014,.045,.238,'rim'),(1.066,.022,.14,'iron'),(1.091,.02,.087,'rim')]:
            rod(k,(x,s*y,.39),(x,s*(y+t),.39),r,n=28)
        for i in range(16):
            a=pi*i/15
            box('enamel',x+.445*cos(a),s*.974,.39+.445*sin(a),.095,.071,.047,0,pi/2-a)
        for i in range(6):
            a=tau*i/6
            rod('rubber',(x+.18*cos(a),s*1.05,.39+.18*sin(a)),(x+.18*cos(a),s*1.072,.39+.18*sin(a)),.03)
    for x,k,t in [(2.13,'rubber',0),(2.146,'pane',.059)]:
        box(k,x,.388*s,1.619,.038,.752-t,.56-t,0,-.116)
    for x,k,r in [(2.14,'iron',.142),(2.191,'lamp',.106)]:
        rod(k,(x,.67*s,.936),(x+.052,.67*s,.936),r,n=20)
    rod('amber',(2.14,.694*s,1.171),(2.207,.694*s,1.171),.056)
    rod('iron',(1.83,.91*s,1.31),(1.67,1.17*s,1.56),.021)
    box('iron',1.65,1.17*s,1.59,.07,.155,.252)
    rod('rubber',(2.18,.59*s,1.34),(2.19,.25*s,1.48),.013)
    box('pane',-2.117,.412*s,1.61,.043,.654,.51,0,.113)
    box('amber',-2.17,.77*s,.85,.047,.105,.206)
box('rubber',2.164,0,.921,.03,.934,.417)
for i in range(7):box('enamel',2.19,0,.75+i*.057,.024,.91,.021)
box('cap',2.258,0,.512,.018,.5,.122)
for i in range(12):box('iron',-1.76+i*.046,-.957,1.065,.016,.02,.18)
save('ServiceVan',.014)

# Irregular branch whorls with drooping lateral sprays
for variant in range(2):
    rod('wood',(0,0,0),(0,0,9),.194,.024)
    for j in range(108):
        h=1.6+j*.067
        a=j*2.401+R(-.26,.26)
        length=(9.25-h)**.77*R(.31,.52)
        frame((0,0,h),a)
        rise=R(-.32,.21)+(h/9)**4*.46
        rod('wood',(0,0,0),(length,0,rise),.046,.008,5)
        for i in range(10):
            x=length*(i+.3)/11
            z=rise*x/length
            for s in [-1,1]:
                d=(length-x)**.66*R(.21,.41)
                end=V((x+d*.79,d*s,z-d*R(.25,1.12)))
                mid=(end+V((x,0,z)))*.5
                t=d*.37
                piece('pine' if R(0,1)<.64 else 'tip',[(x,0,z+.08),mid+V((t,0,0)),end,mid-V((t,0,0)),mid+V((0,0,t))],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])
    save('Spruce'+str(variant))
for i in range(62):
    x,y=R(-.26,.26),R(-.24,.24)
    h=R(.13,.5)
    piece(random.choice(['olive','reed']),[(x,y,0),(x+.037,y+.015,0),(x*1.36,y*1.2,h*.75),(x*1.78,y*1.46,h)],[(0,1,2),(2,1,3)])
save('Sedge')
# One continuous shell per building, in survey coordinates.
def run(a,b,base,h,window=False):
    x,y=a
    length=dist(a,b)
    frame((x,y,base),atan2(b[1]-y,b[0]-x))
    box('cement',length/2,0,-.17,length+.04,.7,.84)
    count=round(length/.255)
    w=length/count
    for i in range(count):
        u=(i+.5)*w
        z=.25
        top=round((h[0]+(h[1]-h[0])*u/length+R(-.36,.29)+.23*sin(u*3.1))/.091)*.091
        if window:top=3.24
        gap=window and abs(u-length/2)<.88
        stop=1.008 if gap else top
        box('brick',u,0,(stop+z)/2,w+.001,.501,stop-z)
        if gap:box('brick',u,0,2.978,w+.002,.5,.524)
        if not window:
            for j in range(random.randint(0,3)):
                box(random.choice(['clay','brick']),u,0,top+.043+j*.087,w-.007,.49,.082)
    if window:
        for z in [1,2.72]:box('cement',length/2,0,z,2.16,.629,.152)
        for i in range(5):box('iron',length/2+(i-2)*.452,0,1.869,.049,.09,1.67)
        for i in range(4):box('iron',length/2,0,1.067+i*.54,1.82,.08,.04)
        for i in range(4):
            for j in range(3):
                if R(0,1)<.34:box('pane',length/2+(i-1.5)*.452,0,1.34+j*.54,.423,.013,.51)
        box('cement',length/2,0,3.3,length,.63,.156)
    for i in range(int(length*6)):
        u=R(0,length);s=random.choice([-1,1])
        box(random.choice(['clay','brick','cement']),u,s*R(.31,.83),R(.014,.093),.247,.126,.094,R(-.49,.49),R(-.4,.4),R(0,pi))
def wall(points,z,windows=()):
    for i,(a,b) in enumerate(zip(points,points[1:])):
        run(a[:2],b[:2],z,(a[2],b[2]),i in windows)
wall([(16,54,.52),(13,55,2.83),(13,58,3.2),(13,62,3.21),(17,63,3.2),(21,64,3.2),(25,62,1.5),(25,60,.55)],7,[2,3,4])
wall([(19,55,.73),(19,52,2.42),(26,51,2.33),(28,55,.74),(25,56,1.47)],7)
wall([(17,60,.47),(19,62,2.27)],7)
frame((13.26,61.78,7))
for i in range(5):
    l=R(1.7,3.8)
    box('wood',l/2,-i*.71,3.37,l,.13,.18,0,.045)
for i in range(19):
    box('oxide',1.25,-i*.125,3.52,2.91,.132,.038,(-1)**i*.29,.045)
frame((19,52,7),-.142)
for i in range(3):
    rod('oxide',(.38,.31,1.06+i*.29),(6.67,.31,1.06+i*.29),.088)
for i in range(2):
    box('iron',.31+i*.93,.53,.62,.87,.45,1.24)
    box('enamel',.31+i*.93,.769,.62,.81,.04,1.17)
    for j in range(6):box('rubber',.31+i*.93,.793,.8+j*.045,.57,.02,.02)
# Disused repair bench and remains of a truss in the west bay.
frame((13.87,59.77,7),pi/2)
for x in [-1,1]:
    for y in [-.27,.27]:box('iron',x,y,.42,.065,.065,.9)
for i in range(4):box('wood',0,-.27+i*.18,.915,2.38,.17,.086)
for i in range(6):
    rod('oxide',(-.4+i*.12,.07,.96),(-.4+i*.12,.07,1.08),.048)
frame((13.1,58.8,10.22))
rod('iron',(0,0,0),(2.93,0,-1.47),.062,n=5)
rod('iron',(0,0,-.51),(2.93,0,-1.98),.062,n=5)
for i in range(8):
    rod('oxide',(i*.366,0,-i*.184-.51*(i%2)),((i+1)*.366,0,-(i+1)*.184-.51*((i+1)%2)),.036,n=5)
save('Depot',.006)
wall([(109,62,.63),(104,59,1.24),(100,63,3.2),(104,67,3.2),(109,66,.66)],11.86,[2])
wall([(104,67,1.91),(106,64,.61)],11.86)
frame((101.45,62.9,11.86),pi/4)
for x in [.12,1.04,1.96]:
    for y in [-.5,.5]:box('iron',x,y,.83,.052,.054,1.96)
    for z in [.38,.86,1.34]:box('wood',x,0,z,.88,1,.075)
save('Storehouse',.006)
wall([(87,55,.54),(87,58,1.47),(92,58,1.48),(92,55,.6)],9.64)
wall([(131,65,.53),(135,66,2.21),(137,71,.52)],14.58)
save('Cellars',.005)
frame((126,73,14.08))
for i in range(64):
    a=tau*i/64
    x,y=4.88*cos(a),4.88*sin(a)
    box('oxide',x,y,.019,.19,.49,.038,0,0,a)
    rod('iron',(x,y,0),(x,y,.125),.033)
    if 8<i<27:
        h=.27+sin((i-9)*.18)*.49+R(0,.15)
        box('oxide',x,y,h/2,.045,.49,h,0,0,a)
for r in [4.1,3.35]:
    rod('oxide',(-1,r,.19),(1.6,r,.19),.151)
    for x in [-1,1.6]:rod('iron',(x,r,.19),(x+.076,r,.19),.223,n=18)
save('TankSeat',.006)
rod('wood',(0,0,-.45),(0,0,6.35),.148,.091)
box('cement',.18,0,.78,.19,.21,2.3)
for z in [.81,1.59,5.46,6]:
    rod('iron',(0,0,z),(0,0,z+.084),.165)
    if z>5:
        box('iron',0,0,z,1.77,.091,.092)
        for x in [-.76,.76]:
            rod('iron',(x,0,z),(x,0,z+.29),.027)
            for i in range(3):rod('cap',(x,0,z+.12+i*.047),(x,0,z+.16+i*.047),.08,.052)
save('LinePost',.005)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('level_pipeline/station_art.blend'))
bpy.ops.export_scene.gltf(filepath=os.path.abspath('station_sapper/StationArt.glb'),export_apply=True)
