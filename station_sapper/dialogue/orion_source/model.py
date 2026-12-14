"""Blender 5.x. Run in background. All coordinates in faceplate design units."""
import bpy as b
from math import *
from mathutils import Vector
from pathlib import Path
out=Path(__file__).resolve().parent
b.ops.wm.read_factory_settings(use_empty=True)
b.context.preferences.filepaths.save_version=0
scene=b.context.scene
unit=.00026
def mat(name,code,rough=.44,metal=.08,glow=0):
    m=b.data.materials.new(name)
    if not m.use_nodes:m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    rgba=[(v/255.)**2.2 for v in bytes.fromhex(code)]+[1.]
    p.inputs['Base Color'].default_value=m.diffuse_color=rgba
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    if glow:
        p.inputs['Emission Color'].default_value=rgba
        p.inputs['Emission Strength'].default_value=glow
    return m
case=mat('Graphite ABS','373e45',.39)
shell=mat('Powder coat','222931',.52,.23)
rubber=mat('Rubber','181b20',.62)
black=mat('Recess','090e13',.7)
edge=mat('Edge trim','606974',.29,.57)
chrome=mat('Nickel','ced6dc',.22,.72)
white=mat('Silk','f2f1e9',.54,0,.24)
amber=mat('PTT','db672d')
blue=mat('LCD','6896b8',.48,.0,.38)
led=mat('Pilot','9fefff',.15,.06,1.3)
groups={}
def group(name):
    global part
    part=b.data.collections.new(name)
    groups[name]=part
    scene.collection.children.link(part)
def pt(x,y,d):
    return Vector(((x-420)*unit,-d*unit,(285-y)*unit))
def mesh(name,verts,faces,m,smooth=True):
    geo=b.data.meshes.new(name)
    geo.from_pydata(verts,[],faces)
    geo.update()
    ob=b.data.objects.new(name,geo)
    part.objects.link(ob)
    geo.materials.append(m)
    if smooth:
        for f in geo.polygons:f.use_smooth=len(f.vertices)==4
    return ob
def block(name,x,y,w,h,top,depth,r,bevel,m,rot=0):
    # Constant-radius corners, with independent front and rear fillets.
    a=min(bevel,depth*.49,r*.96)
    rings=[]
    for i in range(5):
        t=i*pi/8
        rings.append((a*(1-sin(t)),top-depth+a*(1-cos(t))))
    for i in range(5):
        t=i*pi/8
        rings.append((a*(1-cos(t)),top-a+a*sin(t)))
    vs=[];fs=[]
    n=10 if r>10 else 4
    for inset,z in rings:
        for j,(sx,sy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for k in range(n+1):
                t=(j+k/n)*pi/2
                u=sx*(w/2-r)+(r-inset)*cos(t)
                v=sy*(h/2-r)+(r-inset)*sin(t)
                vs.append(pt(x+u*cos(rot)-v*sin(rot),y-u*sin(rot)-v*cos(rot),z))
    count=4*(n+1)
    for i in range(0,len(vs)-count,count):
        for j in range(count):
            u=i+j;v=i+(j+1)%count
            fs.append((u,v,v+count,u+count))
    fs.extend([tuple(reversed(range(count))),tuple(range(len(vs)-count,len(vs)))])
    return mesh(name,vs,fs,m)
def disk(x,y,r,z,d,m,name='Ring',n=64):
    vs=[];fs=[]
    a=min(r*.2,d*.4,3.)
    for rad,dep in [(r-a,z-d),(r,z-d+a),(r,z-a),(r-a*.3,z-a*.15),(r-a,z)]:
        for i in range(n):
            t=tau*i/n
            vs.append(pt(x+rad*cos(t),y-rad*sin(t),dep))
    for j in range(4):
        for i in range(n):
            a=j*n+i;c=j*n+(i+1)%n
            fs.append((a,c,c+n,a+n))
    fs.extend([tuple(reversed(range(n))),tuple(range(4*n,5*n))])
    return mesh(name,vs,fs,m)
def wire(name,pts,r,m,steps=10):
    path=[pt(*p) for p in pts]
    vs=[];fs=[]
    norm=Vector((0,-1,0))
    for i,p in enumerate(path):
        axis=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
        norm=(norm-axis*norm.dot(axis)).normalized()
        cross=axis.cross(norm)
        for k in range(steps):
            t=k*tau/steps
            vs.append(p+(norm*cos(t)+cross*sin(t))*r*unit)
            if i:
                a=(i-1)*steps+k;c=(i-1)*steps+(k+1)%steps
                fs.append((a,c,c+steps,a+steps))
    mesh(name,vs,fs,m)
font=b.data.fonts.load('C:/Windows/Fonts/arialbd.ttf')
def text(x,y,z,body,width,m=white):
    c=b.data.curves.new('Print','FONT')
    c.body=body;c.font=font;c.align_x='CENTER';c.align_y='CENTER'
    c.shear=.13;c.resolution_u=5
    ob=b.data.objects.new(body,c);part.objects.link(ob)
    ob.location=pt(x,y,z);ob.rotation_euler.x=pi/2
    b.context.view_layer.update()
    s=unit*width/ob.dimensions.x
    ob.scale=(s,s,s)
    c.materials.append(m)
    b.context.view_layer.objects.active=ob
    ob.select_set(True);b.ops.object.convert(target='MESH');ob.select_set(False)
def dial(x,y,r):
    disk(x,y,r+8,15,20,black)
    disk(x,y,r+4,18,8,edge)
    disk(x,y,r,49,36,rubber)
    for i in range(36):
        a=i*tau/36
        disk(x+r*cos(a),y+r*sin(a),r*.049,46,26,case,n=8)
    disk(x,y,r*.92,53,9,case)
    disk(x,y,r*.8,55,5,shell)
    block('Index',x+r*.41,y-r*.35, r*.39,4,56,2,1.8,.65,white,.7)
    for j in range(13):
        t=pi*(1.21-j*.12)
        block('Scale',x+(r+16)*cos(t),y-(r+16)*sin(t),8 if j%3==0 else 4,2,8,2,.8,.4,white,t)
group('01  Enclosure')
block('Chassis',545,282,1100,537,-34,330,38,12,shell)
for i in range(11):
    block('Heat sink',545,282,1106,545,-67-i*25,12,39,4,shell)
block('Gasket',545,282,1120,561,-17,41,38,8,rubber)
block('Front housing',545,282,1120,560,5,39,36,12,case)
block('Screen seal',514,285,728,536,12,9,27,4,black)
block('Bezel',514,285,720,528,19,10,26,4,shell)
block('Recess lip',514,285,698,505,20,5,16,2,edge)
block('Glass border',514,285,694,501,21,4,15,1,black)
block('Display',514,285,680,486,22,3,11,1,blue)
group('02  Tuning and keys')
dial(67,107,49)
text(67,190,7,'ГРОМКОСТЬ',98)
for i,caption in enumerate(['СВЯЗЬ','СИГНАЛ','ЖУРНАЛ']):
    y=242+i*65
    block('Socket',68,y,120,59,9,6,14,2,black)
    block('Key '+str(i),68,y,110,49,22,17,11,5,shell)
    text(68,y,23,caption,73)
disk(68,476,57,9,8,black)
disk(68,476,51,21,17,chrome,n=8)
disk(68,476,45,24,7,shell)
disk(68,476,42,46,25,chrome)
disk(68,476,36,50,6,edge)
disk(68,476,31,76,30,rubber)
for i in range(4):disk(68,476,31-i*4,77+i*6,5,shell)
group('03  Speaker')
block('Badge trim',989,76,199,112,10,7,18,2,black)
block('Badge',989,76,192,105,14,7,14,3,shell)
text(989,63,15,'ОРИОН',144)
text(972,104,15,'РС  /  04',82)
disk(1052,104,10,17,5,black)
disk(1052,104,7,20,5,led)
dial(946,213,34)
for i,sign in enumerate([-1,1]):
    y=182+i*67
    block('Rocker seat',1050,y,66,63,9,6,14,2,black)
    block('Rocker',1050,y,54,54,22,15,11,5,shell)
    mesh('Arrow',[pt(1050+u,y+v*sign,23) for u,v in [(-9,-9),(9,-9),(0,11)]],[(0,1,2) if sign<0 else (2,1,0)],white,False)
for i in range(5):
    y=319+46*i
    block('Vent',990,y,199,37,8,4,17,1,black)
    block('Grille bar',993,y+2,186,25,15,8,12,3,case)
group('04  Hand microphone')
block('Mic back',-169,242,196,328,-18,91,65,28,shell)
block('Mic seam',-169,242,198,325,-8,18,65,6,black)
block('Mic face',-169,242,196,324,26,38,65,16,case)
block('Push to talk',-269,206,21,103,-2,49,10,7,rubber)
block('PTT insert',-274,200,11,65,0,40,5,4,amber)
block('Face inset',-169,230,167,262,29,6,49,2,black)
block('Face panel',-169,231,157,251,34,8,45,3,shell)
text(-169,149,35,'ОРИОН',105)
block('Separator',-169,177,142,5,36,3,2,1,black)
for y in [210,254,298]:
    block('Speaker slot',-169,y,132,34,36,4,16,1,black)
    block('Baffle',-169,y,119,24,41,7,11,3,case)
for i in range(5):
    block('Strain relief',-169,404+i*10,66-i*7,11,-7,42,5,3,rubber)
pivot=pt(-169,242,0)
from mathutils import Matrix
xf=Matrix.Translation(pivot) @ Matrix.Rotation(.21,4,'Y') @ Matrix.Translation(-pivot)
for ob in part.objects:ob.matrix_world=xf @ ob.matrix_world
group('05  Coiled lead')
def bez(a,b,c,d):
    return [tuple((1-t)**3*u+3*t*(1-t)**2*v+3*t*t*(1-t)*w+t**3*x for u,v,w,x in zip(a,b,c,d)) for t in (j/40 for j in range(40))]
# Follow an arc with a helical cross section.
pts=bez((-210,435,-26),(-226,509,-26),(-175,535,25),(-174,584,49))
for i in range(481):
    t=i/480;a=pi*(1-t);tw=30*tau*t
    r=119+20*sin(tw)
    pts.append((-55+r*cos(a),584+.57*r*sin(a),69-20*cos(tw)))
pts+=bez((64,583,49),(67,553,49),(70,549,117),(68,476,97))[1:]+[(68,476,95)]
wire('Coiled lead',pts,5.8,rubber,12)
# Native editable parts and material assignments. Batch by collection for runtime.
b.ops.object.select_all(action='DESELECT')
for area in b.context.screen.areas:
    if area.type=='VIEW_3D':
        rv=area.spaces.active.region_3d
        rv.view_distance=.57;rv.view_location=(0,.02,0)
        rv.view_rotation=Matrix.Rotation(radians(77),4,'X').to_quaternion()
        area.spaces.active.shading.color_type='MATERIAL'
        area.spaces.active.overlay.show_overlays=False
# Static screen insert for inspection in Blender. Godot supplies the live UI.
group('06  Display example - Blender only')
example=part
text(298,89,23,'ОРИОН   /   РС-04',177,black)
text(757,89,23,'ПРИЁМ',100,black)
for i,title in enumerate(['СВЯЗЬ','СИГНАЛ','ЖУРНАЛ']):
    block('Tab',298+216*i,153,209,55,23,1,.4,.15,shell if i==0 else edge)
    text(298+216*i,153,24,title,90,white)
block('Messages',514,346,640,303,23,1,3,.2,shell)
for y,caption,width,color in [(240,'ДОЗОР',74,led),(279,'Приём. Вы там чего пропали?',370,white),(346,'ГЕРОЙ',70,led),(385,'Да рация опять чудит.',276,white)]:
    text(226+width/2,y,24,caption,width,color)
wire('Signal',[(225+i,456+10*sin(i*.073)*cos(i*.027),24) for i in range(575)],1.35,led,6)
group('07  Studio - Blender only')
studio=part
def aim(ob,location,target):
    ob.location=location
    ob.rotation_euler=(Vector(target)-Vector(location)).to_track_quat('-Z','Y').to_euler()
cam=b.data.objects.new('Product camera',b.data.cameras.new('Orion'))
studio.objects.link(cam);scene.camera=cam
cam.data.lens=57
cam.data.clip_start=.01
aim(cam,(.185,-.645,.245),(0,.021,-.005))
def softbox(name,loc,size,power,rgb):
    lamp=b.data.lights.new(name,'AREA')
    lamp.energy=power;lamp.size=size;lamp.color=rgb
    ob=b.data.objects.new(name,lamp)
    studio.objects.link(ob)
    aim(ob,loc,(0,0,0))
softbox('Key',(-.25,-.28,.45),.32,4,(1,.93,.85))
softbox('Rim',(.1,.2,.3),.25,6,(.6,.78,1))
softbox('Fill',(.35,-.32,.08),.28,2,(.76,.86,1))
scene.world=b.data.worlds.new('Slate')
scene.world.color=(.035,.047,.063)
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.use_denoising=True
scene.render.resolution_x=1440;scene.render.resolution_y=900
scene.render.resolution_percentage=100
scene.render.filepath='//Orion.png'
b.ops.object.select_all(action='DESELECT')
b.ops.wm.save_as_mainfile(filepath=str(out/'Orion.blend'),compress=True)
for collection in (studio,example):
    for ob in list(collection.objects):b.data.objects.remove(ob,do_unlink=True)
    del groups[collection.name]
for part in groups.values():
    b.ops.object.select_all(action='DESELECT')
    for ob in part.objects:ob.select_set(True)
    b.context.view_layer.objects.active=part.objects[0]
    if len(part.objects)>1:b.ops.object.join()
    b.context.view_layer.objects.active.name=part.name
b.ops.export_scene.gltf(filepath=str(out/'Orion.glb'),export_format='GLB',export_yup=True,export_cameras=False)
