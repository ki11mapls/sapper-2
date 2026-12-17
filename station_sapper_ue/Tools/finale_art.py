"""Blender background build. Author in centimetres (depth, right, up) relative to Valley's landing."""
from pathlib import Path
import bpy, bmesh, json, random, math
from mathutils import Matrix, Vector
from math import sin,cos,tau,pi,sqrt
root=Path(__file__).resolve().parents[1]
src=root/'Art'/'Finale'
out=root/'Saved'/'Finale'
for p in (src,out):p.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
bpy.context.preferences.filepaths.save_version=0
random.seed(471)
R=random.uniform
def cm(p):return Vector((p[1],p[0],p[2]))*.01
def export(o):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=o
    o.select_set(True)
    pos=o.location.copy()
    o.location=(0,0,0)
    bpy.ops.export_scene.gltf(filepath=str(out/(o.name+'.glb')),export_format='GLB',use_selection=True,
                              export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
    o.location=pos

# Remove exactly the two old doors, leaving the canopy, painted sign, roof and side wall intact.
bpy.ops.import_scene.gltf(filepath=str(root/'Saved/Scene/Cutaway.glb'))
shell=bpy.context.object
shell.name='HallShell'
for i,m in enumerate(shell.data.materials):m.name='Shell_%02d'%i
bm=bmesh.new()
bm.from_mesh(shell.data)
# Group split normals by shared position for the search only. Do not weld the production mesh.
links={}
for v in bm.verts:links.setdefault(tuple(round(a,5) for a in v.co),[]).append(v)
remove=[]
for v in bm.verts:
    if v.tag:continue
    vs=[v]; v.tag=True
    for a in vs:
        for b in links[tuple(round(x,5) for x in a.co)]+[e.other_vert(a) for e in a.link_edges]:
            if not b.tag:vs.append(b);b.tag=True
    xx,yy,zz=zip(*[(a.co.y*100-10400,a.co.x*100-15300,a.co.z*100-3030) for a in vs])
    if min(xx)>-117 and max(xx)<17 and min(yy)>-122 and max(yy)<87 and min(zz)>0 and max(zz)<239:
        remove.append(vs)
assert len(remove)==18,len(remove)
bmesh.ops.delete(bm,geom=sum(remove,[]),context='VERTS')
bm.to_mesh(shell.data);bm.free()
export(shell)
bpy.data.objects.remove(shell,do_unlink=True)

palette={}
def paint(key,h,rough=.7,metal=.08,age=.1,lit=0):
    c=[(v/255)**2.2 for v in bytes.fromhex(h)]
    m=bpy.data.materials.new(key)
    m.diffuse_color=(*c,1);m.roughness=rough;m.metallic=metal
    shader=m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*c,1)
    shader.inputs['Roughness'].default_value=rough
    shader.inputs['Metallic'].default_value=metal
    shader.inputs['Emission Color'].default_value=(*c,1)
    shader.inputs['Emission Strength'].default_value=lit
    palette[key]=[c,rough,metal,age,lit]
paint('Baltic','39655f',.58,.26,.55)
paint('Sea','527d73',.52,.23,.38)
paint('Edge','759088',.55,.29,.26)
paint('Night','223634',.68,.22,.21)
paint('Grit','282d2b',.82,.12,.1)
paint('Soot','101718',.85)
paint('Iron','49504c',.48,.57,.45)
paint('Nickel','abb3a9',.33,.68,.18)
paint('Brass','b28a4f',.48,.55,.46)
paint('Oxide','85422b',.92,.1,.3)
paint('Scab','5c3528',.82,.07,.27)
paint('Sienna','b96133',.72,.24,.31)
paint('Bone','e1d3ac',.74,.06,.12)
paint('Lime','b5a384',.91,.02,.2)
paint('Chip','877d68',.87,.01,.14)
paint('Straw','a69760',.89,.01,.03)
paint('Brick','a46448',.88,.01,.16)
paint('Bark','564b36')


paint('GlassRT','76938d',.25,.4,0)
paint('DustFX','baaa85',.9,0,0)
font=bpy.data.fonts.load('C:/Windows/Fonts/ARIALNB.TTF')
models={}
def begin(name,origin=(0,0,0)):
    global groups,title,pivot,slots
    groups={};title=name;pivot=cm(origin);slots=[]
def material(key):
    if key not in slots:slots.append(key)
    return slots.index(key)
def geom(key,b):
    return groups.setdefault(b,None) or groups.update({b:bmesh.new()}) or groups[b]
def tint(vs,key):
    idx=material(key)
    for v in vs:
        for f in v.link_faces:f.material_index=idx
def box(k,p,d,b=.24,tilt=0):
    mesh=geom(k,min(b,.39*min(d)))
    tr=Matrix.Translation(cm(p)-pivot)@Matrix.Rotation(tilt,4,'Y')@Matrix.Diagonal((*cm(d),1))
    tint(bmesh.ops.create_cube(mesh,size=1,matrix=tr)['verts'],k)
def rod(k,p,q,r,n=16,b=.08,r2=None):
    a=cm(p)-pivot;z=cm(q)-pivot
    mesh=geom(k,min(b,r*.31,(z-a).length*34))
    tr=Matrix.Translation((a+z)*.5)@(z-a).to_track_quat('Z','Y').to_matrix().to_4x4()
    tint(bmesh.ops.create_cone(mesh,cap_ends=True,cap_tris=False,segments=n,radius1=.01*r,
         radius2=.01*(r if r2 is None else r2),depth=(z-a).length,matrix=tr)['verts'],k)
def disk(k,x,y,z,r,h,n=24,b=.08):rod(k,(x,y,z),(x-h,y,z),r,n,b)
def ring(k,p,r,w,a=0,c=tau,n=36):
    x,y,z=p
    tube(k,[(x,y+cos(a+(c-a)*i/n)*r,z+sin(a+(c-a)*i/n)*r) for i in range(n+1)],w)
def tube(k,pts,w,n=12):
    mesh=geom(k,0)
    path=[cm(p)-pivot for p in pts]
    closed=(path[0]-path[-1]).length<.00001
    if closed:path.pop()
    ref=(path[1]-path[0]).normalized().orthogonal().normalized()
    rows=[]
    for i,pt in enumerate(path):
        tangent=(path[(i+1)%len(path)]-path[i-1] if closed else path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
        bi=tangent.cross(ref).normalized()
        ref=bi.cross(tangent).normalized()
        row=[mesh.verts.new(pt+.01*w*(ref*cos(j*tau/n)+bi*sin(j*tau/n))) for j in range(n)]
        rows.append(row)
    for a,z in zip(rows,rows[1:]+([rows[0]] if closed else [])):
        for j in range(n):mesh.faces.new((a[j-1],a[j],z[j],z[j-1])).smooth=True
    if not closed:
        mesh.faces.new(rows[0][::-1]);mesh.faces.new(rows[-1])
    tint(sum(rows,[]),k)
def label(k,x,y,z,s,size):
    cu=bpy.data.curves.new('Stamp','FONT');cu.body=s;cu.font=font;cu.align_x='CENTER';cu.align_y='CENTER'
    cu.size=.01*size;cu.resolution_u=3
    o=bpy.data.objects.new('Mark',cu);sc.collection.objects.link(o)
    bpy.context.view_layer.update()
    tmp=o.to_mesh()
    tmp.transform(Matrix.Translation(cm((x,y,z))-pivot)@Matrix.Rotation(pi/2,4,'X'))
    for f in tmp.polygons:f.material_index=material(k)
    geom(k,0).from_mesh(tmp)
    o.to_mesh_clear();bpy.data.objects.remove(o,do_unlink=True)
def patch(k,x,y,z,w,h,n=13):
    mesh=geom(k,0)
    pts=[mesh.verts.new(cm((x,y+w*cos(i*tau/n)*R(.5,1.2),z+h*sin(i*tau/n)*R(.62,1.18)))-pivot) for i in range(n)]
    mesh.faces.new(pts).material_index=material(k)
def scar(x,y,z,w,h):
    patch('Scab',x,y,z,w,h)
    patch('Oxide',x-.025,y,z,.73*w,.62*h)
    for j in range(5):patch('Oxide',x-.04,y+R(-w,w)*1.3,z+R(-h,h)*1.4,w*.075,h*.15,6)
def finish():
    data=bpy.data.meshes.new(title)
    for k in slots:data.materials.append(bpy.data.materials[k])
    merged=bmesh.new()
    for b,mesh in groups.items():
        if b:
            edges=[e for e in mesh.edges if e.is_manifold and e.calc_face_angle()>.65]
            if edges:bmesh.ops.bevel(mesh,geom=edges,offset=b*.01,segments=3 if b>.12 else 2,profile=.5,affect='EDGES',clamp_overlap=True)
        mesh.normal_update()
        tmp=bpy.data.meshes.new('Layer')
        mesh.to_mesh(tmp);merged.from_mesh(tmp)
        bpy.data.meshes.remove(tmp);mesh.free()
    merged.normal_update()
    uv=merged.loops.layers.uv.new('Grain')
    for f in merged.faces:
        axis=max(range(3),key=lambda j:abs(f.normal[j]))
        for loop in f.loops:
            x,y,z=loop.vert.co
            loop[uv].uv=((x/.138+.5,z/.138+.5) if title=='Silver' else [(y,z),(x,z),(x,y)][axis])
    bmesh.ops.triangulate(merged,faces=[f for f in merged.faces if len(f.verts)>4])
    merged.to_mesh(data);merged.free()
    data.validate();data.update()
    o=bpy.data.objects.new(title,data)
    sc.collection.objects.link(o);o.location=pivot
    models[title]=slots
    print(title,len(data.vertices),len(data.polygons),slots,flush=True)
    export(o)
    return o

begin('Leaf',(-6.9,-80,0))
for a,w in [(-23,113)]:
    box('Baltic',(1,a,120),(6,w,232),.8)
    for z,h in [(59,78),(175,80)]:
        box('Night',(-2.2,a,z),(.8,w-17,h+3),.25)
        box('Sea',(-2.95,a,z),(1.4,w-20,h),.55)
        for i in range(4):box('Baltic',(-4.05,a-32+i*21,z),(1.2,3.8,h-12),.55)
    for z,h in [(9,10),(111,9),(230,10)]:
        box('Baltic',(-3.9,a,z),(4.1,w,h),.52)
        box('Edge',(-6.01,a,z+h*.5-.7),(.24,w-2,.44),.07)
        for i in range(8):disk('Iron',-5.96,a-50+i*14.25,z,.85,.58,8)
    for y in [-75,29]:
        box('Baltic',(-3.94,y,120),(3.8,7.8,210),.43)
        for z in [19,98,124,212]:disk('Iron',-5.82,y,z,.94,.62,8)
    for z in [32,122,208]:
        box('Iron',(-5.96,-69,z),(1.2,22,6))
        for y in [-61,-71]:disk('Nickel',-6.55,y,z,.8,.42,6)
        rod('Iron',(-6.9,-80,z-4),(-6.9,-80,z+4),2.6,20,.26)
        for h in [-5,4]:rod('Brass',(-6.9,-80,z+h),(-6.9,-80,z+h+1),2.74)
    for z in [101,127]:
        disk('Iron',-3.68,15,z,4,1.2)
        disk('Nickel',-4.9,15,z,2.5,1)
    tube('Nickel',[(-5.9,15,101),(-10,15,101),(-12,15,102),(-13,15,104),(-13,15,124),(-12,15,126),(-10,15,127),(-5.9,15,127)],1.45)
    rod('Grit',(-13,15,105),(-13,15,123),1.65)
    box('Night',(-5,-25,165),(1.2,61,24),.4)
    for z in [154,176]:box('Lime',(-5.65,-25,z),(.2,59,.36))
    for y in [-54,4]:box('Lime',(-5.65,y,165),(.2,.36,22))
    label('Bone',-5.8,-25,168,'НАСОСНАЯ',10.8)
    label('Lime',-5.81,-25,159,'СТАНЦИЯ   •   2',5.5)
    for y,z,w,h in [(-57,8,7,3),(-69,10,5,2),(-74,64,2,9),(30,129,2,4),(22,112,5,1.8),(-40,229,9,2),(-5,9,5,3),(-24,109,6,2)]:scar(-6.04,y,z,w,h)
    for i in range(18):
        y=R(-58,7);z=R(26,84)
        rod('Edge' if i%2 else 'Night',(-3.69,y,z),(-3.69,y+R(1,8),z+R(1,3)),R(.035,.1),5,0)
    for z in [54,179]:box('Iron',(5,a,z),(2,110,5))
box('Iron',(-6.7,27,110),(1.6,13,9))
for y in [23,29]:disk('Nickel',-7.5,y,110,.75,.44,6)
tube('Oxide',[(-7.3,31,110),(-11,31,110),(-12,29,112),(-11,27,114)],.97)
finish()

begin('Surround')
box('Baltic',(1,57.5,120),(6,46,232),.64)
for z in [60,172]:
    box('Night',(-2.25,57,z),(1,32,89))
    box('Sea',(-3.1,57,z),(1.5,30,87))
    for y in [50,64]:box('Baltic',(-4,y,z),(1.2,3.6,76))
for z in [9,111,230]:
    box('Baltic',(-3.9,57,z),(4,46,9))
    for y in [39,57,74]:disk('Iron',-5.9,y,z,.9,.57,8)
for s in [-1,1]:
    box('Night',(-4.5,86*s,119),(4.8,10,238),.58)
    box('Iron',(-7.3,89*s,119),(1.5,3,238))
    for z in [32,122,208]:
        for h in [-10,5]:rod('Iron',(-6.9,80*s,z+h),(-6.9,80*s,z+h+5),2.57)
        for h in [-9,9]:disk('Nickel',-8,86*s,z+h,.98,.71,6)
box('Night',(-1,0,238),(13,182,4))
box('Iron',(-1,0,1.1),(21,161,2.2),.4)
for x in [-9,-6,-3,0,3,6,9]:box('Nickel',(x,0,2.32),(.72,159,.28),.08)
box('Iron',(-7,42,110),(2,16,9))
for y in [38,46]:
    for z in [107,113]:disk('Nickel',-8,y,z,.69,.43,6)
tube('Nickel',[(-8,37,110),(-11,37,110),(-13,37,109),(-13,37,107),(-11,37,106),(-8,37,106)],.78)
for y,z in [(51,9),(74,111),(85,56),(-87,13)]:scar(-8.14 if abs(y)>80 else -5.97,y,z,3,3)
for i in range(7):
    y=R(38,51);z=R(95,124)
    rod('Edge',(-4.1,y,z),(-4.1,y+R(1,6),z+R(-4,4)),.1,5,0)
# Split plaster at the brick reveal and a capped conduit.
for s,y,z in [(1,113,113),(-1,-106,59)]:
    patch('Chip',-.24,y,z,25,30,24)
    for j in range(6):
        w=R(16,22)
        box('Brick' if j%3 else 'Oxide',(-.74,y+R(-4,4),z+(j-2.5)*7.4),(1.18,w,6.55),.32)
    path=[(-.36,y+s*a,z+h) for a,h in [(0,18),(3,37),(-4,45),(4,51),(2,61),(7,71)]]
    for p,q in zip(path,path[1:]):rod('Bark',p,q,.39,5,0)
rod('Iron',(-10,132,-18),(-10,132,215),3.7)
for z in [21,96,189]:
    box('Iron',(-4,132,z),(6,20,5))
    rod('Oxide',(-10,132,z-3),(-10,132,z+3),4.8)
    for y in [124,140]:disk('Nickel',-7.1,y,z,1.07,.75,6)
tube('Iron',[(-10,132,215),(-10,132,220),(-9,132,222),(-6,132,224),(0,132,224)],3.7)
for i in range(22):
    y=R(96,133);x=R(-92,-13)
    rod(random.choice(['Brick','Chip','Lime']),(x,y,0),(x+.58,y,R(.7,3)),R(1,4),5,.17,R(.8,2))
for y in [-152,148,164]:
    for i in range(23):
        x=R(-135,-92);v=R(y-6,y+6)
        rod(random.choice(['Straw','Bark','Chip']),(x,v,-25),(x+R(-10,8),v+R(-8,12),R(-14,2)),.49,4,0,.03)
for i in range(27):
    x=R(-144,-23);y=R(-130,124)
    rod('Chip',(x,y,.11),(x+R(-3,4),y+R(-5,5),.12),.12,5,0)
finish()

begin('Padlock')
box('Iron',(0,0,0),(4.5,9.3,7.8),1.15)
for side in [-1,1]:
    box('Brass',(side*2.15,0,-.04),(.58,8.48,6.82),.22)
    for y in [-3.35,3.35]:
        for z in [-2.49,2.49]:rod('Nickel',(side*2.44,y,z),(side*2.59,y,z),.32,12,.06)
for z in [-3.32,3.31]:
    box('Nickel',(0,0,z),(4.79,9,.29),.1)
for y in [-2.76,2.76]:
    rod('Grit',(0,y,3.87),(0,y,4.35),1.18,20)
    rod('Nickel',(0,y,4.35),(0,y,4.6),.95,24)
tube('Nickel',[(0,2.76,4.56)]+[(0,2.76*cos(t*pi/20),8+2.76*sin(t*pi/20)) for t in range(21)]+[(0,-2.76,7.2),(-.38,-3.15,6.78)],.78,20)
rod('Nickel',(0,-2.76,4.6),(.07,-2.76,5.28),.78,20)
rod('Oxide',(.07,-2.76,5.28),(.16,-2.86,5.56),.77,9,0,.49)
disk('Grit',-2.44,0,-.55,2,.19,40)
disk('Nickel',-2.63,0,-.55,1.66,.25,40)
ring('Iron',(-2.87,0,-.55),1.4,.046)
disk('Soot',-2.889,0,-.14,.55,.026)
box('Soot',(-2.924,0,-.92),(.029,.62,1.32),.01)
label('Scab',-2.48,0,2.07,'ВЯТКА',1.45)
for y,z in [(-3,1),(-2.7,-1.7),(3.4,-1.84),(1,3)]:scar(-2.47,y,z,.75,.49)
for i in range(12):
    y=R(-4,3);z=R(-3.1,-1.8)
    rod('Lime',(-2.5,y,z),(-2.52,y+R(.2,1.1),z+R(.03,.46)),.03,5,0)
# Matching split-circle stamp on the reverse and the fictional field reader.
for a in [0,pi]:
    ring('Scab',(2.473,0,.4),1.67,.17,a+.3,a+2.9)
disk('Sea',2.55,0,.4,.7,.08)
for i in range(4):box('Scab',(2.47,-1.2+.8*i,-2),(.08,.38,.42+.17*i),.01)
lock=finish()
lock.location=cm((-13,37,97.5))
begin('Mirror')
disk('Grit',.95,0,0,7.55,1.11,64)
ring('Nickel',(-.24,0,0),7.26,.39,n=64)
ring('Grit',(-.32,0,0),6.99,.16,n=64)
rod('Iron',(.33,6,-3),(.33,9,-4.5),1.06,20)
disk('Brass',.41,8,-4,1.1,1.21)
rod('Nickel',(.33,8,-4),(.33,21,-8),.54)
rod('Grit',(.33,21,-8),(.33,35,-12.3),1.46,24,.24)
for i in range(9):rod('Iron',(.33,22+i*1.35,-8.3-i*.41),(.33,22.37+i*1.35,-8.41-i*.41),1.53)
mirror=finish()
begin('Silver')
disk('GlassRT',-.177,0,0,6.93,.035,72,0)
silver=finish()
for o in [mirror,silver]:o.location=cm((-40,-24,14))
paint('Canvas','646440',.76,.08,.23)
begin('InnerPull',(-6.9,-80,0))
for z in [91,122]:
    rod('Iron',(4,13,z),(6,13,z),4.3)
    rod('Nickel',(6,13,z),(7.7,13,z),2.6)
tube('Iron',[(7.6,13,91),(12,13,91),(14,13,93),(14,13,120),(12,13,122),(7.6,13,122)],1.9)
for i in range(11):
    rod('Canvas' if i%3 else 'Lime',(14,13,96+2*i),(14,13,97.9+2*i),2.22,20,.17)
for z in [116,99]:
    tube('Lime',[(14,15,z),(16,17,z-3),(15,18,z-7),(16,17,z-9)],.31,7)
finish()
begin('Handset')
box('Night',(0,0,0),(5,11,17),1.26)
box('Grit',(-2.66,0,-.8),(1,9,13),.39)
for i in range(7):box('Iron',(-3.24,0,-5+i*.86),(.36,7,.35),.11)
box('Canvas',(-3.2,0,4),(.38,7.4,3.8))
label('Bone',-3.45,0,4,'ОРИОН',2.4)
rod('Grit',(0,-3,8.4),(0,-3,20),.67)
rod('Iron',(0,2.9,8.4),(0,2.9,10),1.26)
box('Sienna',(0,5.46,3.3),(2.3,.8,4))
radio=finish();radio.location=cm((-70,31,124))
paint('Cord','d6a461',.79,.02,.08)
begin('LooseFibre',(-6.9,-80,0))
tube('Lime',[(14,18,102),(15,19,97),(15,18,90),(13,20,76),(12,26,57),(11,35,46)],.15,7)
finish()
# A detached canvas sewing roll, shown independently of the door.
begin('SewingKit')
box('Canvas',(5,0,0),(6,47,24),2.1)
box('Baltic',(1.9,0,0),(1.2,38,19),.44)
for z in [-8.7,8.7]:
    for j in range(24):box('Lime',(1.24,j*1.52-17.5,z),(.14,.79,.099),.035)
for y in [-16,16]:
    box('Canvas',(1,y,0),(1,4,19),.36)
    disk('Brass',.48,y,2,1.3,1.12)
    disk('Iron',-.63,y,2,.56,.24)
    for z in [-7,7]:disk('Iron',.4,y,z,.66,.28)
box('Bark',(1.18,-8,6),(.4,10,3.8))
label('Lime',.95,-8,6,'РЕМКОМПЛЕКТ',1.53)
finish().location=cm((-85,0,110))
begin('Yarn')
rod('Cord',(0,0,0),(0,1.04,0),.142,10,0)
finish().location=cm((-86,0,112))
for s in [-1,1]:
    begin('SnipL' if s<0 else 'SnipR')
    ring('Grit',(.26*s,2.4*s,-5.3),2.16,.65)
    ring('Iron',(.26*s,2.4*s,-5.3),1.68,.22)
    tube('Nickel',[(.26*s,2.4*s,-3.4),(.26*s,.27*s,0),(.26*s,-.69*s,.8)],.57)
    box('Nickel',(.27*s,-.39*s,3.65),(.49,.81,7.96),.22,.026*s)
    if s<0:
        disk('Brass',.91,0,0,1.1,1.9)
        disk('Nickel',-1,0,0,.57,.17,8)
    finish().location=cm((-88,0,107))
begin('Marker')
box('Bark',(0,0,12),(37,43,23),2.8)
box('Canvas',(0,0,22),(39,45,7),2)
for y in [-15,15]:
    box('Lime',(-18.53,y,12),(.6,4,22))
    box('Lime',(0,y,25.6),(39,4,.6))
    box('Iron',(-19,y,15),(1.6,6,6))
    box('Nickel',(-20,y,15),(.8,2,3))
tube('Iron',[(0,-8,26),(0,-8,34),(0,-6,36),(0,6,36),(0,8,34),(0,8,26)],1.35)
box('Sienna',(-18.8,0,10),(1,21,10))
label('Bone',-19.4,0,10,'02',10)
finish().location=cm((-445,256,-25))
begin('Rushes')
for i in range(42):
    a=R(0,tau);r=R(3,30)
    rod(random.choice(['Straw','Bark','Lime']),(r*cos(a),r*sin(a),0),((r+9)*cos(a),(r+9)*sin(a),R(12,44)),.95,4,0,.08)
finish().location=cm((-460,194,-25))
begin('Flake')
rod('Chip',(0,0,-1),(.67,0,1.25),1.86,5,.08,.92)
finish()
begin('Puff')
box('DustFX',(0,0,0),(.05,100,100),0)
finish().hide_render=True
begin('HallSigns')
for y in [65,425]:
    box('Night',(221.8,y,17),(1.6,48,18))
    label('Bone',220.88,y,17,'НАСОС   0'+('1' if y==65 else '2'),9.6)
    for v in [-21,21]:disk('Nickel',220.83,y+v,17,.81,.56,6)
for i in range(3):
    y=-508+91*i
    box('Sienna',(643,y,109),(1,52,16))
    label('Bone',642.39,y,109,'ЩИТ   0'+str(i+1),9)
# Symmetrical wall lights inside
for y in [86,397]:
    box('Iron',(745,y,253),(9,100,24))
    box('Bone',(739,y,253),(5,92,17))
    for j in range(9):box('Iron',(736,y-40+10*j,253),(1,1.6,20))
finish()
begin('Impressions')
# Dry, broken marks on the tiles, stopping short of the raised floor grate.
for i,(x,y) in enumerate([(62,137),(98,162),(106,205),(157,265),(171,302)]):
    a=.66+(.15 if i%2 else -.1)
    def mud(u,v,w,h,k='Bark'):
        m=geom(k,0)
        pts=[]
        for j in range(10):
            U=u+w*cos(tau*j/10)*R(.75,1.08);V=v+h*sin(tau*j/10)*R(.76,1.05)
            pts.append(m.verts.new(cm((x+U*sin(a)+V*cos(a),y+U*cos(a)-V*sin(a),.12+R(0,.026)))))
        m.faces.new(pts).material_index=material(k)
    for j in range(4):
        for v in [-2.7,2.7]:mud(j*3.1+v*.38,v,1.35,2.43)
    for j in [-10,-7]:mud(j,0,1.44,4.6)
    for j in range(19):mud(R(-13,15),R(-7,7),R(.15,.83),R(.12,.67),'Chip' if j%2 else 'Bark')
# Pencil, paper tabs and the desk edge.
rod('Sienna',(122,-398,84.6),(122,-417,84.6),.5,6,.035)
rod('Lime',(122,-417,84.6),(122,-419,84.6),.49,6,0,.09)
for i in range(3):box('Sienna',(94+6*i,-408,87.6),(3.5,4,.09),.02)
finish()
(out/'models.json').write_text(json.dumps(['HallShell']+list(models)))
(out/'palette.json').write_text(json.dumps(palette))
for o in sc.objects:o.hide_render=o.name not in ['Leaf','Surround','Padlock']
sc.render.engine='CYCLES';sc.cycles.samples=6;sc.cycles.use_denoising=True
sc.world=bpy.data.worlds.new('Overcast')
sc.world.color=(.55,.59,.65)
sc.render.resolution_x=900;sc.render.resolution_y=720;sc.render.resolution_percentage=100
bpy.ops.object.light_add(type='AREA',location=(-1,-2,3))
bpy.context.object.data.energy=90;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=1.8
bpy.ops.object.camera_add()
cam=sc.camera=bpy.context.object
cam.data.clip_start=.005
def photo(tag,p,t):
    cam.location=cm(p);cam.rotation_euler=(cm(t)-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=str(out/(tag+'.png'))
    bpy.ops.render.render(write_still=True)
photo('Front',(-435,79,159),(0,0,117))
photo('Lock',(-47,51,105),(-13,37,101))
for o in sc.objects:o.hide_render=o.name not in ['Mirror','Silver','Handset','InnerPull','Leaf','Marker','Rushes']
photo('Tool',(-89,-14,23),(-40,-17,13))
bpy.data.lights[0].energy=245
sc.objects['SnipL'].hide_render=False
sc.objects['SnipR'].hide_render=False
sc.objects['SewingKit'].hide_render=False
photo('Kit',(-150,0,110),(-85,0,110))
photo('Handset',(-182,26,154),(-70,7,128))
sc.objects['LooseFibre'].hide_render=False
sc.objects['Handset'].hide_render=True
bpy.data.objects['Area'].location=cm((100,55,144))
bpy.data.lights[0].energy=28
photo('Handle',(94,41,98),(14,13,106))
photo('Marker',(-555,293,28),(-445,252,-5))
for o in sc.objects:o.hide_render=o.name=='Puff'
bpy.ops.wm.save_as_mainfile(filepath=str(src/'StationFinale.blend'),compress=True)
