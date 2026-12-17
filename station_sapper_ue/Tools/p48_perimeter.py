"""Blender background. Rebuild selected decorative meshes from their original glTF sections.
Source coordinates below are Blender metres (local X = Valley Y). No collision or landscape changes.
"""
from pathlib import Path
import bpy,sys,struct,json,math,random,numpy as np
from mathutils import Vector,Matrix
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'Tools'))
import prototype_props as p
rng=random.Random(48667)
R=rng.uniform
def sections(name):
    data=(root/'Art/Parallel48/Source'/(name+'.glb')).read_bytes()
    n=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+n])
    def read(i):
        a=doc['accessors'][i];b=doc['bufferViews'][a['bufferView']]
        assert b.get('byteStride',12)==12
        return np.frombuffer(data,dtype={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']],
            count=a['count']*(3 if a['type']=='VEC3' else 1),offset=n+28+b.get('byteOffset',0)+a.get('byteOffset',0)).reshape((-1,3))
    for part in doc['meshes'][0]['primitives']:
        j=part['material']
        v=read(part['attributes']['POSITION'])[:,[0,2,1]]*[1,-1,1]
        yield j,doc['materials'][j].get('name',''),v,read(part['indices'])
def start():
    global coords,faces,slots,ids
    coords=[];faces=[];slots=[];ids=[]
def add(m,verts,tris):
    base=len(coords)
    if m not in slots:slots.append(m)
    coords.extend(verts)
    faces.extend(tuple(base+int(i) for i in t) for t in tris)
    ids.extend([slots.index(m)]*len(tris))
def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(coords,[],faces)
    for m in slots:mesh.materials.append(m)
    mesh.polygons.foreach_set('material_index',np.array(ids,np.int32))
    mesh.update()
    assert not mesh.validate(verbose=True)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(p.out/(name+'.glb')),export_format='GLB',use_selection=True,export_yup=True,export_animations=False)
    print('P48 saved',name,len(mesh.polygons),'surfaces',[m.name for m in slots])
needles=[p.paint('TreeLine'+str(i),c) for i,c in enumerate(('35403B','414A39','4A5140','3B4535','52533D','414639'))]
wet=p.paint('Runoff','4D5C5D',.26)
def crown(item,n,far,material):
    # The source contains overlapping 7-sided cones. Keep their centres, heights and tier widths.
    x,y,z=item[:n].mean(axis=0)
    h=item[n,2]-z
    r=math.hypot(*(item[0,:2]-[x,y]))
    assert 1.8<h<11 and .18<r<6
    h*=R(.84,1.08)
    count=9 if not far else 7
    lean=R(-.12,.12)
    verts=[];fs=[]
    rows=[(.06,.68),(.42,.42),(.32,.68),(.77,.19),(.69,.36)] if not far else [(.03,.81),(.52,.38),(.39,.61)]
    angle=R(0,6.28)
    for k,(t,a) in enumerate(rows):
        for i in range(count):
            u=angle+(i+k*.41)*math.tau/count
            length=r*a*R(.7,1.29)
            verts.append((x+length*math.cos(u)+lean*t,y+length*math.sin(u),z+h*(t+R(-.10,.09))))
            if k:
                j=k*count+i;l=k*count+(i+1)%count
                fs.extend([(j-count,l-count,l),(l,j,j-count)])
    q=len(verts)
    verts.append((x+lean,y,z+h))
    verts.append((x,y,z+h*.19))
    for i in range(count):
        j=(i+1)%count
        fs.extend([(q-count+i,q-count+j,q),(q+1,j,i)])
    add(material,verts,fs)
for g,key in enumerate(['WoodWest','WoodEast','WoodFar']):
    start()
    for j,m,v,tri in sections('Background'+str(g)):
        if m in ('fir','spruce','larch','shadefir','pine'):
            n=5 if g==2 else 7
            for item in v.reshape(-1,n*6,3):crown(item,n,g==2,rng.choice(needles))
        elif m=='wood':add(p.root,v,tri)
        elif m in ('water','water2'):add(wet,v,tri)
        elif m=='Watershed':add(p.shale,v,tri)
        else:
            assert m in ('lichen','lichen2','stone','ash','dark') or (m=='' and g==0 and j==0)
            print('P48 omitted',g,j,m,len(tri))
    save(key)
start()
concrete=p.paint('Abutment','847E70',.94)
for j,m,v,tri in sections('Terraces'):
    if j==2:add(concrete,v,tri)
    else:print('P48 omitted terrace stones',j,len(tri))
save('TankBase')
start()
clay=[p.paint('Kiln'+str(i),c) for i,c in enumerate(['854C36','804330','A36348','633F32','90503A'])]
joint=p.paint('Cement','656156',.92)
plaster=[p.paint('Marl'+str(i),c) for i,c in enumerate(['978F81','867E70','898274','7D786A'])]
def solid(m,c,u,b,z0,z1):
    a=[(* (c[:2]+u*i+b*j),z) for z in [z0,z1] for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    add(m,a,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
for j,m,v,tri in sections('Ruins'):
    if j>=2:
        add(p.timber[0] if j==2 else p.rust,v,tri)
        continue
    for block in v.reshape(-1,24,3):
        c=block.mean(0)
        base=block[:4,:2]
        d=sorted([pt-base[0] for pt in base[1:]],key=np.linalg.norm)
        b,u=d[:2]
        if u[0]*b[1]<u[1]*b[0]:b=-b
        width=np.linalg.norm(u)
        depth=np.linalg.norm(b)
        U=u/width;B=b/depth
        lo,hi=block[:,2].min(),block[:,2].max()
        top=hi-R(.16,.33)
        solid(rng.choice(plaster),c,u*.495,b*.495,lo,top)
        # Recessed mortar, broken brick bond and the remains of a lime wash.
        rows=3 if top-lo>1 else 2
        solid(joint,c,u*.47,b*.472,top,top+.081*rows-.12)
        for t in range(rows):
            col=max(3,round(width/.238))
            for k in range(col):
                if t==rows-1 and rng.random()<.39:continue
                q=c[:2]+u*((k+.5)/col-.5+(.035 if t%2 else -.035))
                solid(rng.choice(clay),q,u*.48/col,b*R(.489,.504),top+.081*t,top+.081*t+R(.065,.078))
        for sign in (-1,1):
            side=B*sign;along=U*sign
            # Exposed brick rectangles underneath the mortar in small patched areas.
            mid=R(-.14,.14)
            zmid=top-R(.47,1.06)
            for row in range(5):
                count=[1,2,3,2,1][row]
                for col in range(count):
                    center=c[:2]+side*depth*.493+along*(mid+(col+.5-count/2)*.246)
                    z=zmid+row*.079
                    solid(rng.choice(clay if rng.random()<.76 else plaster),center,along*.118,side*R(.009,.017),z,z+.07)
            for k in range(10):
                length=R(.08,.63)
                point=c[:2]+along*R(-.41,.41)*width+side*depth*.496
                z=top-R(.03,.13)
                solid(rng.choice(plaster+[joint]),point,along*R(.005,.031),side*.002,z-length,z)
        if rng.random()<.63:
            for k in range(2):
                at=c[:2]+u*R(-.4,.4)
                solid(p.rust,at,U*.009,B*.009,top-.12,hi+R(.06,.29))
save('Brickworks')
# Local book geometry in centimetres, +X on the page faces towards decreasing Valley Y.
p.start()
page=p.paint('Ledger','D7CCA6')
ink=p.paint('Carbon','423837')
rubric=p.paint('Ruling','827664')
font=bpy.data.fonts.load(str(root/'Content/Data/Fonts/Roboto-Black.ttf'))
def label(s,x,y,size,mat=ink):
    curve=bpy.data.curves.new('Printed','FONT')
    curve.font=font;curve.body=s;curve.size=size;curve.resolution_u=3;curve.align_x='CENTER';curve.align_y='CENTER'
    o=bpy.data.objects.new('Note',curve);bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    tmp=o.to_mesh()
    tmp.transform(Matrix.Translation(Vector((-x,-y,.424))) @ Matrix.Rotation(math.pi,4,'Z'))
    for f in tmp.polygons:f.material_index=p.slot(mat)
    p.mesh.from_mesh(tmp)
    o.to_mesh_clear();bpy.data.objects.remove(o,do_unlink=True)
for x in [-12.5,12.5]:
    p.prism(page,(-x,0,.2),(24,35.6,.4))
    for k in range(7):
        p.prism(rubric,(-x,10.6-k*3.46,.406),(21.3,.065,.01))
    p.prism(p.rust,(-x,-11,.406),(21.1,.135,.01))
label('ЖУРНАЛ  СМЕН',-12.5,13.8,2.52)
label('НС-2    /    НОЯБРЬ',12.5,13.8,2.38)
for k,(a,b) in enumerate([('ВРЕМЯ       БРИГАДА','ОТМЕТКА О СДАЧЕ'),('00.00               I','ПРИНЯТО'),('02.00               I','ОСМОТР'),('04.00               II','ПРИНЯТО'),('06.00               II',''),('','')]):
    label(a,-12.5,8.52-k*3.46,1.85)
    if b:label(b,12.5,8.52-k*3.46,1.81)
label('ПОДПИСЬ',6.9,-13,1.52,p.rust)
p.prism(ink,(-16.7,13.58,.406),(11.9,.09,.01))
p.end('ShiftLog',(0,0,0))
bpy.ops.wm.save_as_mainfile(filepath=str(p.out/'Perimeter.blend'),compress=True)
