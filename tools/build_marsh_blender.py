"""Native Blender environment. Run with Blender --background --python this_file.

The supplied composition defines the orthographic camera and image-space anchors.
All visible scenery is editable geometry; the source picture is only a camera guide.
"""
from pathlib import Path
import json, math, random, hashlib, sys
import bpy
import numpy as np
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'experiments/modelled_map/blender'
RENDERS = OUT / 'renders'
OUT.mkdir(parents=True, exist_ok=True)
RENDERS.mkdir(exist_ok=True)
LAYOUT = json.loads((ROOT/'experiments/modelled_map/layout.json').read_text())
W, H = 1672, 941
CW, CH = 24.0, 24.0*H/W
YAW = .22
RNG = random.Random(58102)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x = W
scene.render.resolution_y = H
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.film_transparent = False
scene.world.color = (.12,.14,.16)
scene.view_settings.view_transform = 'AgX'

def rgb(s):
    return tuple(int(s[i:i+2],16)/255 for i in (0,2,4))

def material(name, color, rough=.8, metal=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb(color),1)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*rgb(color),1)
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    return m

MAT = {
 'concrete':material('Damp gray concrete','525d60'),
 'concrete_edge':material('Chipped concrete edges','67716d'),
 'roof':material('Oxidized corrugated steel','515b5f',.78,.35),
 'rust':material('Rust islands','70513e',.95,.1),
 'wood':material('Wet old timber','504b39'),
 'wood_light':material('Cut timber grain','6a6048'),
 'iron':material('Blackened iron','303c3e',.62,.65),
 'olive':material('Faded olive paint','4b5543',.72,.25),
 'olive_dark':material('Dark olive hardware','303e32',.83,.2),
 'rubber':material('Aged tyre rubber','192326',.96),
 'glass':material('Dirty dark glass','172b36',.23,.25),
 'earth':material('Wet peat','373c32'),
 'mud':material('Rutted road mud','4a473a',.72),
 'water':material('Cold marsh water','213a40',.16,.25),
 'reed':material('Reed stems','666343'),
 'leaf':material('Muted birch leaves','6c6940'),
 'leaf_gold':material('Sparse ochre leaves','887243'),
 'pine':material('Cold pine needles','263e32'),
 'bark':material('Old birch bark','afb4a6'),
 'bark_dark':material('Birch bark scars','343f3b'),
 'red':material('Faded warning red','8b3d31'),
 'white':material('Dirty route-marker cloth','c2bea0'),
 'lamp':material('Unlit headlamp glass','a9b7ae',.2,.15),
}

def group(name):
    obj = bpy.data.objects.new(name,None)
    scene.collection.objects.link(obj)
    return obj

def mesh_obj(name, vertices, faces, mat, parent=None, collision=False):
    mesh = bpy.data.meshes.new(name+'_mesh')
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    obj = bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = parent
    obj['collision'] = collision
    obj['source'] = 'Blender model; approved image composition'
    return obj

def bevel(obj, amount=.02, segments=2):
    mod = obj.modifiers.new('Small physical edge bevel','BEVEL')
    mod.width = amount
    mod.segments = segments
    return obj

def box(name, loc, size, mat, parent=None, bevel_size=.015, collision=False):
    x,y,z = (v*.5 for v in size)
    verts=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    faces=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    obj=mesh_obj(name,verts,faces,mat,parent,collision)
    obj.location=loc
    if bevel_size: bevel(obj,bevel_size)
    return obj

def beam(name, a, b, width, mat, parent=None, height=None, collision=False):
    a,b=Vector(a),Vector(b)
    obj=box(name,(a+b)*.5,((b-a).length,width,width if height is None else height),mat,parent,collision=collision)
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('X','Z')
    return obj

def cylinder(name, a, b, radius, mat, parent=None, sides=12, tip=None, collision=False):
    a,b=Vector(a),Vector(b)
    length=(b-a).length
    tip=radius if tip is None else tip
    verts=[]
    for z,r in [(-length*.5,radius),(length*.5,tip)]:
        verts.extend((r*math.cos(i*math.tau/sides),r*math.sin(i*math.tau/sides),z) for i in range(sides))
    faces=[tuple(reversed(range(sides))),tuple(range(sides,sides*2))]
    faces += [(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
    obj=mesh_obj(name,verts,faces,mat,parent,collision)
    obj.location=(a+b)*.5
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('Z','Y')
    return obj

def ring(name, center, normal, radius, tube, mat, parent=None):
    bpy.ops.mesh.primitive_torus_add(major_segments=24,minor_segments=6,location=center,major_radius=radius,minor_radius=tube)
    obj=bpy.context.object; obj.name=name; obj.parent=parent
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=Vector(normal).to_track_quat('Z','Y')
    obj.data.materials.append(mat)
    obj['collision']=False
    return obj

cam_pos=Vector((math.sin(YAW)*16,-math.cos(YAW)*16,19.5))
focus=Vector((0,0,.5))
cam_q=(focus-cam_pos).to_track_quat('-Z','Y')
CB=cam_q.to_matrix()
RIGHT,UP,BACK=(CB.col[i].copy() for i in range(3))

def image_point(uv, height=0):
    p=cam_pos+RIGHT*((uv[0]-.5)*CW)+UP*((.5-uv[1])*CH)
    return p-BACK*((p.z-height)/BACK.z)

def projected(p):
    d=Vector(p)-cam_pos
    return np.array([(.5+d.dot(RIGHT)/CW)*W,(.5-d.dot(UP)/CH)*H])

def roof_points(name):
    spec=next(p for p in LAYOUT['proxies'] if p['name']==name)
    return [image_point(p,spec['height']) for p in spec['roof_uv']]

def horizontal_wall(name,a,b,bottom,height,thickness,mat,parent,collision=True):
    a,b=Vector(a),Vector(b);a.z=b.z=bottom+height*.5
    return beam(name,a,b,thickness,mat,parent,height,collision)

def polygon(name, uvs, z, mat, parent=None, collision=False):
    from mathutils.geometry import tessellate_polygon
    verts=[image_point(uv,z) for uv in uvs]
    triangles=tessellate_polygon([verts])
    faces=[tuple(p if isinstance(p,int) else min(range(len(verts)),key=lambda i:(verts[i]-p).length_squared) for p in tri) for tri in triangles]
    return mesh_obj(name,verts,faces,mat,parent,collision)

terrain=group('01_Terrain_and_water')
box('Ground foundation',(0,0,-.17),(32,28,.3),MAT['earth'],terrain,0,True)
polygon('Measured marsh shoreline',LAYOUT['water_collision_uv'],.0,MAT['water'],terrain)
road_uv=[(.39,1),(.49,1),(.49,.82),(.62,.65),(.78,.48),(.75,.34),(.47,.34),(.29,.39),(.28,.46),(.38,.52),(.45,.65),(.45,.76)]
polygon('Continuous muddy path',road_uv,.006,MAT['mud'],terrain)
for i,(u,v,rx,ry) in enumerate([(.46,.90,.018,.025),(.43,.76,.012,.03),(.55,.44,.045,.012),(.59,.40,.018,.015),(.42,.57,.014,.022)]):
    points=[(u+math.cos(t*math.tau/16)*rx,v+math.sin(t*math.tau/16)*ry) for t in range(16)]
    polygon('Road puddle %02d'%i,points,.012,MAT['water'],terrain)

station=group('02_Pump_station')
top=roof_points('Shelter');bottom=[Vector((p.x,p.y,0)) for p in top]
spec=LAYOUT['proxies'][0]
for i in [0,1,3]:
    j=(i+1)%4
    if i==3: continue
    horizontal_wall('Concrete side wall %d'%i,bottom[i],bottom[j],0,spec['height'],.18,MAT['concrete'],station)
# The remaining long facade contains true window and door openings.
d,c=bottom[3],bottom[2]
horizontal_wall('Rear return wall',bottom[0],bottom[3],0,spec['height'],.18,MAT['concrete'],station)
win_l,win_r=.055,.29;door_l,door_r=spec['door_interval'];win_bottom,win_top=2.35,3.95
for i,(l,r) in enumerate([(0,win_l),(win_r,door_l),(door_r,1)]):
    horizontal_wall('Facade pier %d'%i,d.lerp(c,l),d.lerp(c,r),0,spec['height'],.18,MAT['concrete'],station)
horizontal_wall('Window sill wall',d.lerp(c,win_l),d.lerp(c,win_r),0,win_bottom,.18,MAT['concrete'],station)
horizontal_wall('Window lintel',d.lerp(c,win_l),d.lerp(c,win_r),win_top,spec['height']-win_top,.18,MAT['concrete'],station)
horizontal_wall('Door lintel',d.lerp(c,door_l),d.lerp(c,door_r),spec['door_height'],spec['height']-spec['door_height'],.18,MAT['concrete'],station)
outward=Vector(((c-d).y,-(c-d).x,0)).normalized()
if outward.dot((c+d)*.5-sum(top,Vector())*.25)<0:outward=-outward
floor=mesh_obj('Pump-house floor',bottom,[(0,1,2,3)],MAT['concrete_edge'],station,True)
for l,r in [(win_l,win_r),(door_l,door_r)]:
    for t in [l,r]:
        p=d.lerp(c,t)+outward*.12
        cylinder('Door/window jamb',p+Vector((0,0,win_bottom if l==win_l else 0)),p+Vector((0,0,win_top if l==win_l else spec['door_height'])),.035,MAT['iron'],station,8)
for i in range(4):
    a=d.lerp(c,win_l+(win_r-win_l)*i/3)+outward*.12
    cylinder('Window vertical bar',a+Vector((0,0,win_bottom)),a+Vector((0,0,win_top)),.023,MAT['iron'],station,8)
horizontal_wall('Window crossbar',d.lerp(c,win_l)+outward*.12,d.lerp(c,win_r)+outward*.12,3.10,.045,.045,MAT['iron'],station,False)
for i in range(3):
    a=d.lerp(c,win_l+(win_r-win_l)*i/3)+outward*.06
    b=d.lerp(c,win_l+(win_r-win_l)*(i+1)/3)+outward*.06
    for row in range(2):
        lo=win_bottom+row*.8;hi=lo+.76
        if (i,row)==(1,1):continue
        mesh_obj('Broken dark window pane',[a+Vector((0,0,lo)),b+Vector((0,0,lo)),b+Vector((0,0,hi)),a+Vector((0,0,hi))],[(0,1,2,3)],MAT['glass'],station)
# Corrugation is actual roof geometry, with edge thickness and separate steel sheets.
for sheet in range(8):
    vertices=[];n=40
    for end in range(2):
        for i in range(n+1):
            t=(sheet+i/n)/8
            p=top[0].lerp(top[1],t) if end==0 else top[3].lerp(top[2],t)
            p.z+=.045*math.sin(i/n*math.tau*5)
            vertices.append(p)
    faces=[(i,i+1,n+2+i,n+1+i) for i in range(n)]
    obj=mesh_obj('Corrugated roof sheet %02d'%sheet,vertices,faces,MAT['rust'] if sheet<3 else MAT['roof'],station,True)
    solid=obj.modifiers.new('Steel thickness','SOLIDIFY');solid.thickness=.035
for i in range(4):cylinder('Roof edge flashing',top[i],top[(i+1)%4],.045,MAT['iron'],station,10)
pipe=d.lerp(c,.61)-outward*.55
cylinder('Pump vertical pipe',pipe+Vector((0,0,.1)),pipe+Vector((0,0,2.7)),.16,MAT['iron'],station,16)
cylinder('Pump return pipe',pipe+Vector((0,0,2.7)),pipe-outward*1.0+Vector((0,0,2.7)),.16,MAT['iron'],station,16)
valve=pipe+Vector((0,0,1.4))+outward*.22
ring('Valve wheel',valve,outward,.29,.025,MAT['rust'],station)
for i in range(4):
    e=valve+Vector((0,0,math.sin(i*math.pi/2)*.29))+(c-d).normalized()*math.cos(i*math.pi/2)*.29
    cylinder('Valve spoke',valve,e,.016,MAT['iron'],station,6)

# A connected, physically consistent vehicle is fitted to the image landmarks.
targets=np.array([[uv[0]*W,uv[1]*H] for name in ['TruckCargo','TruckCab','TruckHood'] for uv in next(v for v in LAYOUT['proxies'] if v['name']==name)['roof_uv']]+[[1208,262],[1358,289]])
initial=image_point((.795,.245),1.1)
# cx,cy,angle,width,bed length,cab length,hood length,bed height,cab height,hood height,wheel radius
p=np.array([initial.x,initial.y,-1.93,2.3,2.9,1.7,1.6,2.4,3.0,1.8,.58],float)
lo=np.array([-20,-20,-3.0,2.0,1.8,1.1,.9,1.5,2.8,1.3,.55])
hi=np.array([20,20,-.8,3.2,4.0,2.7,2.8,3.0,3.8,2.0,.75])
prior=p.copy()

def truck_points(p):
    cx,cy,theta,w,bed,cab,hood,hb,hc,hh,r=p
    back=-(bed+cab+hood)*.5
    levels=[(back,back+bed,hb),(back+bed,back+bed+cab,hc),(back+bed+cab,back+bed+cab+hood,hh)]
    local=[]
    for a,b,h in levels:local.extend([(w/2,a,h),(-w/2,a,h),(-w/2,b,h),(w/2,b,h)])
    local.extend([(w*.55,back+bed*.48,r),(w*.55,back+bed+cab*.91,r)])
    co,si=math.cos(theta),math.sin(theta)
    return [Vector((cx+co*x-si*y,cy+si*x+co*y,z)) for x,y,z in local]

def residual(p):
    pixels=np.array([projected(v) for v in truck_points(p)])
    reg=(p-prior)*np.array([0,0,0,5,3,3,3,3,3,3,5])
    return np.r_[(pixels-targets).ravel(),reg]

damping=1.0
for iteration in range(100):
    r=residual(p);J=np.column_stack([(residual(p+np.eye(len(p))[i]*1e-4)-r)/1e-4 for i in range(len(p))])
    step=np.linalg.solve(J.T@J+np.eye(len(p))*damping,-J.T@r)
    trial=np.clip(p+step,lo,hi)
    if np.linalg.norm(residual(trial))<np.linalg.norm(r):p=trial;damping=max(.001,damping*.6)
    else:damping=min(1e7,damping*4)

truck=group('03_Connected_military_truck')
truck.location=(p[0],p[1],0);truck.rotation_euler.z=p[2]
_,_,_,tw,bed,cab,hood,hb,hc,hh,r=p
back=-(bed+cab+hood)*.5;bed_front=back+bed;cab_front=bed_front+cab;front=cab_front+hood
box('Truck chassis',(0,(back+front)/2,.68),(tw*.83,bed+cab+hood,.22),MAT['iron'],truck,collision=True)
for x in [-tw*.35,tw*.35]:box('Chassis longitudinal rail',(x,(back+front)/2,.55),(.14,bed+cab+hood,.2),MAT['iron'],truck)
box('Cargo deck',(0,(back+bed_front)/2,1.08),(tw,bed,.18),MAT['wood'],truck,collision=True)
for side in [-1,1]:
    for j in range(4):box('Cargo side plank',(side*tw*.49,(back+bed_front)/2,1.25+j*(hb-1.25)/3),(.10,bed,.20),MAT['olive'],truck)
    for j in range(4):box('Cargo upright',(side*tw*.51,back+bed*j/3,(1.05+hb)*.5),(.12,.12,hb-1.05+.16),MAT['iron'],truck)
for y in [back,bed_front]:
    for j in range(4):box('Cargo end plank',(0,y,1.25+j*(hb-1.25)/3),(tw,.10,.20),MAT['olive'],truck)
# Cab is built around actual window openings and a floor, with connected corner pillars.
box('Cab lower shell',(0,(bed_front+cab_front)/2,1.28),(tw,cab,1.16),MAT['olive'],truck,.05,True)
box('Cab roof',(0,(bed_front+cab_front)/2,hc),(tw*1.02,cab*1.04,.15),MAT['olive'],truck,.06,True)
for x in [-tw*.47,tw*.47]:
    for y in [bed_front+.07,cab_front-.07]:box('Cab window pillar',(x,y,(hc+1.86)/2),(.12,.13,hc-1.86),MAT['olive'],truck,.03)
box('Front windscreen',(0,cab_front-.035,(hc+1.93)/2),(tw*.88,.045,hc-2.04),MAT['glass'],truck,.01)
box('Windscreen centre mullion',(0,cab_front+.005,(hc+1.93)/2),(.065,.07,hc-1.95),MAT['iron'],truck)
for side in [-1,1]:
    box('Cab side window',(side*tw*.475,(bed_front+cab_front)/2,(hc+1.93)/2),(.035,cab*.80,hc-2.04),MAT['glass'],truck,.01)
    box('Door handle',(side*tw*.51,bed_front+cab*.38,1.70),(.05,.22,.045),MAT['iron'],truck)
    box('Cab step',(side*tw*.53,(bed_front+cab_front)/2,.75),(.35,cab*.85,.12),MAT['iron'],truck,collision=True)
    cylinder('Mirror arm',(side*tw*.5,cab_front-.12,2.1),(side*(tw*.5+.35),cab_front+.12,2.2),.025,MAT['iron'],truck,8)
    box('Side mirror',(side*(tw*.5+.35),cab_front+.12,2.3),(.14,.08,.26),MAT['iron'],truck,.025)
box('Hood engine volume',(0,(cab_front+front)/2,(.82+hh)/2),(tw*.96,hood,hh-.82),MAT['olive'],truck,.05,True)
box('Hood top seam',(0,(cab_front+front)/2,hh+.025),(.035,hood*.93,.035),MAT['iron'],truck)
box('Dark recessed radiator',(0,front+.025,1.12),(tw*.73,.09,.72),MAT['rubber'],truck)
for i in range(5):box('Radiator grille slat',(0,front+.08,.85+i*.13),(tw*.77,.055,.055),MAT['iron'],truck)
box('Front bumper',(0,front+.19,.57),(tw*1.1,.24,.18),MAT['iron'],truck,.03,True)
for side in [-1,1]:
    cylinder('Headlamp',(side*tw*.40,front+.05,1.2),(side*tw*.40,front+.14,1.2),.15,MAT['lamp'],truck,20)
    for axle_y in [back+bed*.48,back+bed+cab*.91]:
        x=side*tw*.55
        cylinder('Tyre',(x-.20,axle_y,r),(x+.20,axle_y,r),r,MAT['rubber'],truck,24,collision=True)
        cylinder('Wheel hub',(x+side*.21,axle_y,r),(x+side*.24,axle_y,r),r*.47,MAT['iron'],truck,16)
        for j in range(8):
            ang=j*math.tau/8
            loc=(x+side*.25,axle_y+math.sin(ang)*r*.30,r+math.cos(ang)*r*.30)
            cylinder('Wheel lug',loc,(loc[0]+side*.035,loc[1],loc[2]),.026,MAT['iron'],truck,6)
        # A connected wheel arch above each axle.
        box('Wheel-arch top',(x,axle_y,r*1.9),(.46,r*1.75,.12),MAT['olive_dark'],truck,.04)

props=group('04_Props_bench_fence_and_markers')
for i,item in enumerate(LAYOUT['crates']):
    corners=[image_point(uv,item['height']) for uv in item['roof_uv']]
    center=sum(corners,Vector())*.25;center.z=item['height']*.5
    ax=corners[1]-corners[0];ay=corners[3]-corners[0]
    ob=box('Crate %02d'%i,center,(ax.length,ay.length,item['height']),MAT['olive_dark'],props,.025,True)
    ob.rotation_euler.z=math.atan2(ax.y,ax.x)
    for j in range(4):
        a=corners[j];b=corners[(j+1)%4]
        beam('Crate rim',a,b,.045,MAT['wood_light'],props)
        cylinder('Crate corner reinforcement',(a.x,a.y,0),a,.03,MAT['iron'],props,6)
for i,uv in enumerate(LAYOUT['barrels']):
    p0=image_point(uv);p1=p0+Vector((0,0,1.3))
    cylinder('Oil drum %d'%i,p0,p1,.34,MAT['rust'],props,24,collision=True)
    for z in [.14,.46,.89,1.17]:ring('Rolled drum rib',p0+Vector((0,0,z)),(0,0,1),.34,.025,MAT['iron'],props)
    cylinder('Drum bung',p1+Vector((.13,0,0)),p1+Vector((.13,0,.04)),.055,MAT['iron'],props,12)
# Pallet's base, tilt and width follow the measured source panel.
pan=next(v for v in LAYOUT['panels'] if v['name']=='Pallet')
pa=image_point(pan['a']);pb=image_point(pan['b']);axis=(pb-pa).normalized()
for t in [.12,.88]:
    p0=pa.lerp(pb,t)
    beam('Pallet rear bearer',p0,p0+Vector((0,0,1.8)),.12,MAT['wood'],props,collision=True)
for z in [.14,.45,.76,1.07,1.38,1.69]:beam('Pallet slat',pa+Vector((0,0,z)),pb+Vector((0,0,z)),.11,MAT['wood_light'],props,.19)
seat=roof_points('BenchSeat')
for i in range(4):
    t=(i+.5)/4
    beam('Bench seat plank',seat[0].lerp(seat[3],t),seat[1].lerp(seat[2],t),.18,MAT['wood_light'],props,.09,True)
for u in [.14,.86]:
    for v in [.14,.86]:
        p0=seat[0].lerp(seat[1],u).lerp(seat[3].lerp(seat[2],u),v)
        beam('Bench leg',(p0.x,p0.y,0),p0,.11,MAT['wood'],props,collision=True)
backspec=next(v for v in LAYOUT['panels'] if v['name']=='BenchBack')
ba,bb=image_point(backspec['a']),image_point(backspec['b'])
for z in [.90,1.20]:beam('Bench back plank',ba+Vector((0,0,z)),bb+Vector((0,0,z)),.10,MAT['wood_light'],props,.22,True)
for p0 in [ba,bb]:beam('Bench back upright',p0,p0+Vector((0,0,1.43)),.09,MAT['wood'],props,collision=True)
for i,uv in enumerate(LAYOUT['fence_uv']):
    p0=image_point(uv)
    beam('Fence post %d'%i,p0,p0+Vector((0,0,1.9)),.12,MAT['wood'],props,collision=True)
    if i:
        prev=image_point(LAYOUT['fence_uv'][i-1])
        for z in [.6,1.15,1.7]:beam('Fence rail',prev+Vector((0,0,z)),p0+Vector((0,0,z)),.10,MAT['wood_light'],props,.14,True)
warning=next(v for v in LAYOUT['panels'] if v['name']=='WarningSign')
wa,wb=image_point(warning['a']),image_point(warning['b'])
horizontal_wall('Warning sign board',wa,wb,warning['bottom'],warning['height'],.1,MAT['red'],props,True)
for t in [.15,.85]:
    p0=wa.lerp(wb,t);beam('Warning board support',p0,p0+Vector((0,0,2.5)),.09,MAT['wood'],props,collision=True)
route_uv=[(.533,.839),(.626,.718),(.714,.641),(.815,.550),(.879,.450),(.886,.376)]
for i,uv in enumerate(route_uv):
    p0=image_point(uv)
    cylinder('Route flag pole',p0,p0+Vector((0,0,1.6)),.022,MAT['wood_light'],props,8)
    a=p0+Vector((0,0,1.48));b=a+RIGHT*.32
    mesh_obj('Route cloth flag',[a,b,b+Vector((0,0,-.24)),a+Vector((0,0,-.24))],[(0,1,2,3)],MAT['red'] if i%2==0 else MAT['white'],props)
    if i:cylinder('Route marking cord',image_point(route_uv[i-1])+Vector((0,0,1.15)),p0+Vector((0,0,1.15)),.012,MAT['red'],props,6)
for log in LAYOUT['logs']:
    a=image_point(log['a'])+Vector((0,0,log['radius']));b=image_point(log['b'])+Vector((0,0,log['radius']))
    cylinder('Fallen birch trunk',a,b,log['radius'],MAT['bark'],props,12,collision=True)

forest=group('05_Forest_reeds_and_groundcover')
leaf_verts=[];leaf_faces=[];leaf_mats=[]
def leaf(p,size,angle,mat_index=0):
    p=Vector(p);x=Vector((math.cos(angle),math.sin(angle),.15))*size;y=Vector((-math.sin(angle),math.cos(angle),-.1))*size*.48
    i=len(leaf_verts);leaf_verts.extend([p-x,p+y,p+x,p-y]);leaf_faces.append((i,i+1,i+2,i+3));leaf_mats.append(mat_index)

trees=[((.077,.648),(.10,-.03),14.0),((.463,.318),(.470,-.03),7.0),((.632,.218),(.622,-.04),5.3),((.987,.866),(.990,.15),15.0)]
for ti,(uv,tipuv,height) in enumerate(trees):
    a=image_point(uv);b=image_point(tipuv,height)
    if ti==3:
        cylinder('Foreground pine trunk',a,b,.20,MAT['wood'],forest,12,.055,True)
        pv=[];pf=[]
        for level in range(12):
            t=.20+level*.062
            base=a.lerp(b,t);spread=1.9*(1-t)+.25
            for j in range(9):
                angle=j*math.tau/9+level*.37
                direction=Vector((math.cos(angle),math.sin(angle),0))
                lateral=Vector((-math.sin(angle),math.cos(angle),0))
                end=base+direction*spread-Vector((0,0,.25))
                cylinder('Pine supporting branch',base,end,.024,MAT['wood'],forest,6,.006)
                k=len(pv)
                pv.extend([base+Vector((0,0,.16)),base.lerp(end,.35)+lateral*.38,end,base.lerp(end,.35)-lateral*.38,base-Vector((0,0,.15))])
                pf.extend([(k,k+1,k+2),(k,k+2,k+3),(k+4,k+2,k+1),(k+4,k+3,k+2)])
        mesh_obj('Layered pine boughs',pv,pf,MAT['pine'],forest)
        continue
    cylinder('Birch %d trunk'%ti,a,b,.15,MAT['bark'],forest,12,.065,True)
    for j in range(18):
        p0=a.lerp(b,(j+.3)/19)
        cylinder('Birch bark scar',p0+RIGHT*.13,p0+RIGHT*.14+Vector((0,0,.045)),.035,MAT['bark_dark'],forest,5)
    for j in range(8):
        start=a.lerp(b,.48+j*.06);ang=RNG.random()*math.tau
        end=start+Vector((math.cos(ang)*1.7,math.sin(ang)*1.7,1.0))
        cylinder('Birch tapered branch',start,end,.045,MAT['bark'],forest,7,.012)
        for k in range(95):
            p0=end+Vector((RNG.gauss(0,.7),RNG.gauss(0,.65),RNG.gauss(0,.28)))
            leaf(p0,RNG.uniform(.035,.085),RNG.random()*math.tau,1 if k%5==0 else 0)
# Dense forest volumes occupy the original border masses, leaving the central path open.
for uv in [(.02,.03),(.18,.02),(.4,.01),(.54,.03),(.72,.01),(.91,.03),(.99,.25),(.99,.55),(.99,.79),(.975,.98)]:
    center=image_point(uv,3)
    root=Vector((center.x,center.y,0))
    cylinder('Border tree supporting trunk',root,center,.10,MAT['wood'],forest,8,.04,True)
    for k in range(450):
        p0=center+Vector((RNG.gauss(0,1),RNG.gauss(0,.8),RNG.gauss(0,.42)))
        leaf(p0,RNG.uniform(.06,.12),RNG.random()*math.tau,2)
leaves=mesh_obj('Individual canopy leaf clusters',leaf_verts,leaf_faces,MAT['leaf'],forest)
leaves.data.materials.append(MAT['leaf_gold']);leaves.data.materials.append(MAT['pine'])
for poly,idx in zip(leaves.data.polygons,leaf_mats):poly.material_index=idx
for i in range(240):
    t=i/239;uv=(.105+.16*t+RNG.uniform(-.025,.01),.36+.60*t+RNG.uniform(-.02,.02))
    p0=image_point(uv)
    for j in range(3):
        q=p0+Vector((RNG.uniform(-.12,.12),RNG.uniform(-.12,.12),0))
        end=q+Vector((RNG.uniform(-.12,.12),RNG.uniform(-.12,.12),RNG.uniform(.8,1.9)))
        cylinder('Bank reed',q,end,.011,MAT['reed'],forest,4,.006)
        if j==0:cylinder('Cattail seed head',end-Vector((0,0,.15)),end,.035,MAT['wood'],forest,6)
for i in range(240):
    uv=(RNG.uniform(.29,.93),RNG.uniform(.32,.98));p0=image_point(uv)
    if .40<uv[0]<.60 and .50<uv[1]<.92 and i%4:continue
    leaf(p0+Vector((0,0,.02)),RNG.uniform(.025,.06),RNG.random()*math.tau,i%2)

camera_data=bpy.data.cameras.new('Matched orthographic camera')
camera=bpy.data.objects.new('Camera_MATCH_REFERENCE',camera_data);scene.collection.objects.link(camera)
camera.location=cam_pos;camera.rotation_mode='QUATERNION';camera.rotation_quaternion=cam_q
camera_data.type='ORTHO';camera_data.ortho_scale=CW
camera_data.lens=50;camera_data.clip_end=150
scene.camera=camera
camera_data.show_background_images=True
bg=camera_data.background_images.new();bg.image=bpy.data.images.load(str(ROOT/'experiments/modelled_map/reference/composition.png'));bg.alpha=.35;bg.display_depth='BACK'
world=scene.world;world.use_nodes=True
world.node_tree.nodes['Background'].inputs['Color'].default_value=(.30,.38,.45,1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value=.5
light_data=bpy.data.lights.new('Overcast softbox','AREA');light_data.energy=1800;light_data.shape='DISK';light_data.size=14
light=bpy.data.objects.new('Overcast softbox',light_data);scene.collection.objects.link(light)
light.location=(-4,-6,15);light.rotation_euler=(Vector((0,0,0))-light.location).to_track_quat('-Z','Y').to_euler()
sun_data=bpy.data.lights.new('Soft cool sky rim','SUN');sun_data.energy=.55;sun_data.angle=math.radians(20)
sun=bpy.data.objects.new('Soft cool sky rim',sun_data);scene.collection.objects.link(sun);sun.rotation_euler=(.35,-.4,-.3)

report={'blender':bpy.app.version_string,'reference_sha256':hashlib.sha256((ROOT/'experiments/modelled_map/reference/composition.png').read_bytes()).hexdigest(),'resolution':[W,H],'coverage':[CW,CH],'camera_location':list(cam_pos),'camera_rotation_quaternion':list(cam_q),'truck_parameters':p.tolist(),'truck_landmark_rms_pixels':float(np.sqrt(np.mean((np.array([projected(v) for v in truck_points(p)])-targets)**2))),'mesh_objects':len([o for o in scene.objects if o.type=='MESH']),'materials':len(bpy.data.materials),'workflow':'approved composition -> native Blender geometry -> inspected renders -> generated overpaint'}
(OUT/'build_report.json').write_text(json.dumps(report,indent=2)+'\n')
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_environment.blend'))
scene.render.filepath=str(RENDERS/'model_reference.png')
bpy.ops.render.render(write_still=True)
# Inspect a second angle to reveal contacts and connections.
camera.location=Vector((14,-19,16));camera.rotation_quaternion=(Vector((0,0,2))-camera.location).to_track_quat('-Z','Y')
scene.render.resolution_percentage=60
scene.render.filepath=str(RENDERS/'inspection_angle.png')
bpy.ops.render.render(write_still=True)
camera.location=cam_pos;camera.rotation_quaternion=cam_q;scene.render.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_environment.blend'))
bpy.ops.object.select_all(action='DESELECT')
for obj in scene.objects:
    if obj.type in {'MESH','EMPTY'}:obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
print('BLENDER_ENVIRONMENT_READY '+str(OUT))
