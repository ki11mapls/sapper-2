"""Blender 5.3 -b -t 3 -P Tools/prototype_props.py. One GLB mesh per scene prop.
Blender X is the horizontal width, Y points away and Z up, as in finale_art.py.
Dimensions below are centimetres. UE actors use yaw 90 after glTF import.
"""
import bpy, bmesh, json, struct, random
from mathutils import Matrix, Vector
from math import cos, sin, tau, pi
from pathlib import Path

out = Path(__file__).resolve().parents[1]/'Art'/'Parallel48'/'Props'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
rng=random.Random(480213)
R=rng.uniform
def paint(key,hexcode,rough=.8,metal=.0):
    a=bpy.data.materials.new('P48_'+key)
    col=tuple((n/255)**2.2 for n in bytes.fromhex(hexcode))+(1.,)
    a.diffuse_color=col
    a.roughness=rough
    a.metallic=metal
    shader=a.node_tree.nodes.get('Principled BSDF')
    for label,v in [('Base Color',col),('Roughness',rough),('Metallic',metal)]:
        shader.inputs[label].default_value=v
    return a
timber=[paint('Fence'+str(i),c) for i,c in enumerate(['65655B','867764','786450','847F70','777E71'])]
rust=paint('Rust','683F2B',.72,.35)
shale=paint('Silt','5C4938',.88)
soil=paint('Loam','423328',.79)
root=paint('Root','725138',.95)
leaf=paint('Oak','A16D3C')
clay=paint('Clay','B07A50')
glaze=[paint('Glaze'+str(i),c,.28) for i,c in enumerate(('CF8D46','CB6842','C4AB6B'))]
bone=paint('Cream','E4D2AB',.32)
umber=paint('Patina','493426',.62)
brass=paint('Brass','C39660',.4,.56)
graphite=paint('Ink','31281F',.64)
models={}
def start():
    global mesh,slots
    mesh=bmesh.new()
    slots=[]
def slot(m):
    if m not in slots:slots.append(m)
    return slots.index(m)
def triangle(m,v):
    f=mesh.faces.new(v)
    f.material_index=slot(m)
    return f
def quadstrip(m,a,b):
    for i in range(len(a)):
        triangle(m,[a[i-1],a[i],b[i],b[i-1]])
def disc(m,x,y,z,r,h,n=32,top=None):
    rows=[]
    for zz,rr in [(z,r),(z+h,r if top is None else top)]:
        rows.append([mesh.verts.new((x+rr*cos(i*tau/n),y+rr*sin(i*tau/n),zz)) for i in range(n)])
    quadstrip(m,*rows)
    triangle(m,rows[0][::-1]); triangle(m,rows[1])
def prism(m,p,d,ang=0):
    mat=Matrix.Translation(Vector(p)) @ Matrix.Rotation(ang,4,'Y') @ Matrix.Diagonal((*d,1))
    for v in bmesh.ops.create_cube(mesh,size=1,matrix=mat)['verts']:
        for f in v.link_faces:f.material_index=slot(m)
def rod(m,a,b,r,n=7):
    d=Vector(b)-Vector(a)
    mat=Matrix.Translation((Vector(a)+Vector(b))*.5) @ d.to_track_quat('Z','Y').to_matrix().to_4x4()
    for v in bmesh.ops.create_cone(mesh,cap_ends=True,segments=n,radius1=r,radius2=r,depth=d.length,matrix=mat)['verts']:
        for f in v.link_faces:f.material_index=slot(m)
def end(name,preview):
    bmesh.ops.recalc_face_normals(mesh,faces=list(mesh.faces))
    mesh.normal_update()
    data=bpy.data.meshes.new(name)
    for m in slots:data.materials.append(m)
    mesh.to_mesh(data)
    mesh.free()
    data.transform(Matrix.Scale(.01,4))
    data.validate(verbose=False)
    data.update()
    uv=data.uv_layers.new(name='UVMap')
    for f in data.polygons:
        axis=max(range(3),key=lambda j:abs(f.normal[j]))
        for k in f.loop_indices:
            p=data.vertices[data.loops[k].vertex_index].co
            uv.data[k].uv=(p[(axis+1)%3]+.5,p[(axis+2)%3]+.5)
    ob=bpy.data.objects.new(name,data)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.update()
    path=out/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
        export_yup=True,export_animations=False,export_cameras=False,export_lights=False)
    with path.open('rb') as f:
        magic,version,size,length,kind=struct.unpack('<4s4I',f.read(20))
        assert magic==b'glTF' and version==2 and size==path.stat().st_size
        meta=json.loads(f.read(length))
    assert len(meta['meshes'])==1 and len(meta['nodes'])==1 and meta['nodes'][0]['name']==name
    models[name]=dict(cm=[round(v*100,2) for v in ob.dimensions],triangles=sum(len(f.vertices)-2 for f in data.polygons),
        materials=[m.name for m in slots],bytes=size)
    print('P48',name,models[name])
    ob.location=preview

if __name__=="__main__":
    for side in ('GateL','GateR'):
        start()
        for x in (-159,0,159):
            prism(timber[2],(x,5,56),(11,11,112))
            prism(timber[0],(x,5,111.4),(11.55,11.55,1.2))
        for z in [29,83]:
            prism(timber[2],(0,-2,z),(330,5,9))
        for j in range(24):
            x=(j-11.5)*13.65
            w=R(4.5,5.75)
            height=R(95,109)
            if j in ([1,6,17] if side=='GateL' else [3,11,18]):height-=R(15,35)
            lean=R(-2.2,2.2)
            y=-5.7
            points=[(-w,2),(w,2),(w+lean,height-R(3,8)),(lean+R(0,2),height),
                    (lean-.7,height-R(1,9)),(lean-1.6,height-R(0,1.4)),(-w+lean,height-R(4,6))]
            lines=[[mesh.verts.new((x+a,y+dy,b)) for a,b in points] for dy in (-1.35,1.35)]
            k=rng.choice(timber)
            triangle(k,lines[0]);triangle(k,lines[1][::-1]);quadstrip(timber[2],*lines)
            for z in [29,83]:
                if z<height-9:rod(rust,(x,y-1.25,z),(x,y-1.77,z),.58)
            for _ in range(4):
                low=R(3,height-27);high=low+R(10,22)
                a=R(-w+1.1,w-1.1)
                triangle(timber[0] if j%2 else timber[2],[mesh.verts.new((x+a+lean*zz/height+dx,y-1.39,zz))
                    for dx,zz in ((-.4,low),(.22,(high+low)*.5),(.05,high))])
        end(side,(-2 if side=='GateL' else 2,1.7,0))

    for i,kind in enumerate(('ChipA','ChipB','ChipC')):
        start()
        disc(clay,0,0,0,5.3,1.45,36,6)
        disc(glaze[i],0,0,1.45,6,.86,36,5.65)
        disc(bone,0,0,2.31,5.65,.18,36,5.46)
        disc(glaze[i],0,0,2.49,5.14,.11,36,5)
        disc(umber,0,0,2.60,3.8,.06,36,3.66)
        disc(glaze[i],0,0,2.66,3.52,.05,36,3.48)
        for j in range(8):
            a=j*tau/8
            disc(bone,4.36*cos(a),4.36*sin(a),2.6,.19,.085,8)
        end(kind,((i-1)*.164,-.7,0))

    start()
    disc(umber,0,0,0,7.15,.85,48,7.55)
    disc(brass,0,0,.85,7.55,.46,48,7.23)
    disc(graphite,0,0,1.31,6.6,.19,48)
    disc(brass,0,0,1.50,6.32,.08,48)
    disc(graphite,0,5,1.58,.74,.1,18)
    def stroke(points):
        for a,b in zip(points,points[1:]):
            rod(graphite,(*a,1.64),(*b,1.64),.54,10)
            disc(graphite,*b,1.62,.54,.27,12)
    stroke([(-3.9,1.92),(-3.24,2.66),(-1.59,2.66),(-.98,1.92),(-.98,-2.61),(-1.59,-3.3),(-3.24,-3.3),(-3.9,-2.61),(-3.9,1.92)])
    stroke([(.94,1.55),(1.72,2.66),(3.25,2.66),(4,1.95),(4,.4),(.93,-2.46),(.93,-3.29),(4,-3.29)])
    end('Token',(0,-.96,0))

    start()
    rows=[]
    for i in range(1,14):
        points=[]
        for j in range(64):
            a=j*tau/64
            r=i/13*47*(1+R(-.045,0))
            x=r*cos(a);y=r*sin(a)
            z=-.6+.34*sin(x*.31)*cos(y*.26)+R(-.35,.35)-4*max(0,(i-11)/2)
            points.append(mesh.verts.new((x,y,z)))
        if rows:quadstrip(soil if i%4 else shale,rows[-1],points)
        else:triangle(soil,points)
        rows.append(points)
    for _ in range(214):
        a=R(0,tau);r=R(30,44) if _<110 else R(0,38)
        size=R(.3,1.4)
        mat=Matrix.Translation((r*cos(a),r*sin(a),-.8+R(-.23,.04))) @ Matrix.Diagonal((size*1.6,size,size*.8,1))
        idx=slot(rng.choice((soil,shale,shale,root)))
        for v in bmesh.ops.create_icosphere(mesh,subdivisions=1,radius=1,matrix=mat)['verts']:
            for f in v.link_faces:f.material_index=idx
    for _ in range(9):
        offset=R(0,tau)
        line=[((40+2*sin(t*.71))*cos(offset+t*.062),(40+2*sin(t*.71))*sin(offset+t*.062),-.56+.27*sin(t*.8)) for t in range(6)]
        for j,(a,b) in enumerate(zip(line,line[1:])):rod(root,a,b,.56-j*.09)
    for _ in range(22):
        a=R(0,tau);r=R(35,42)
        x,y=r*cos(a),r*sin(a)
        u=R(0,tau)
        pts=[mesh.verts.new((x+i*cos(u)-j*sin(u),y+i*sin(u)+j*cos(u),z)) for i,j,z in ((-3,0,-.3),(-1,-1.23,.21),(2,-.93,.34),(3.6,0,-.28),(.3,1.3,-.08))]
        triangle(leaf if _%3 else root,pts)
    end('Patch',(0,0,0))
    (out/'dimensions.json').write_text(json.dumps(models,indent=2))
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Passage.blend'),compress=True)
