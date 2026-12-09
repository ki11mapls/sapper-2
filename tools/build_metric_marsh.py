"""Build a physically consistent Blender scene first; frame it only after modelling.
No source-image coordinates, screen-space warps or image-landmark fitting are used.
"""
from pathlib import Path
import bpy, math, random, json, sys
from mathutils import Vector, Matrix
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from blender_mesh_utils import box,beam,cylinder,ring,mesh_obj
OUT=ROOT/'experiments/metric_marsh'
RENDERS=OUT/'renders';RENDERS.mkdir(parents=True,exist_ok=True)
SPEC=json.loads((OUT/'scene_spec.json').read_text())
R=random.Random(SPEC['seed'])
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
scene=bpy.context.scene
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1
scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=True
cycles_prefs=bpy.context.preferences.addons['cycles'].preferences
cycles_prefs.compute_device_type='OPTIX'
cycles_prefs.get_devices()
gpu_available=False
for device in cycles_prefs.devices:
    device.use=device.type=='OPTIX'
    gpu_available=gpu_available or device.use
if gpu_available:scene.cycles.device='GPU'
scene.render.resolution_x,scene.render.resolution_y=SPEC['resolution'];scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG';scene.view_settings.view_transform='AgX'

def material(name,hexcolor,rough=.8,metal=0):
    values=[int(hexcolor[i:i+2],16)/255 for i in (0,2,4)]
    linear=[v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in values]
    m=bpy.data.materials.new(name);m.diffuse_color=(*linear,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*linear,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m

M={k:material(k,c,rough,metal) for k,c,rough,metal in [
 ('Concrete','68716b',.94,0),('ConcreteEdge','899088',.9,0),('RoofSteel','687171',.68,.45),('Rust','79513a',.92,.1),
 ('Timber','66553c',.89,0),('TimberLight','8b7550',.86,0),('Iron','394344',.56,.7),('Olive','596044',.72,.25),('DarkOlive','3e4a34',.84,.15),
 ('Rubber','202729',.94,0),('Glass','233941',.2,.25),('LampGlass','a2aea4',.21,.15),
 ('Earth','444b38',.98,0),('Mud','5b5140',.85,0),('WetMud','3c3c33',.48,0),('Stone','686c62',.96,0),('Water','243e45',.12,.2),
 ('Bark','babdab',.95,0),('BarkScar','3b453d',.95,0),('Pine','2e4836',.96,0),('PineTip','40563a',.97,0),
 ('Leaf','727343',.96,0),('LeafOchre','9c8146',.96,0),('Reed','7e7750',.96,0),('Red','914237',.88,0),('White','d1c8a4',.92,0)]}

def group(name,pos=(0,0,0),yaw=0):
    ob=bpy.data.objects.new(name,None);scene.collection.objects.link(ob);ob.location=pos;ob.rotation_euler.z=math.radians(yaw)
    ob['construction']='metric local coordinates; rigid transform only';return ob

def coast(y):return -7.1+.7*math.sin(y*.23)+.035*y

route=[Vector((0,-12)),Vector((-.6,-8)),Vector((-1.2,-4)),Vector((-.9,-1)),Vector((-1.8,1.8)),Vector((-3.7,2.2))]
def path_distance(x,y):
    p=Vector((x,y));distance=100
    for a,b in zip(route,route[1:]):
        t=max(0,min(1,(p-a).dot(b-a)/(b-a).length_squared));distance=min(distance,(p-a.lerp(b,t)).length)
    courtyard=(x/4.1)**2+((y-.3)/3.0)**2
    return distance,courtyard

def ground_z(x,y):
    bank=x-coast(y)
    if bank<-.55:return -.35
    if bank<.35:return -.35+(bank+.55)/.90*.35
    return .015*math.sin(x*2.7)*math.sin(y*3.1)+.012*math.sin(y*.9)

# 1. Real terrain and a depressed water basin, all in metres.
land=group('01_Terrain')
verts=[];faces=[];indices=[];n=150
for j in range(n+1):
    y=-20+40*j/n
    for i in range(n+1):
        x=-20+40*i/n;verts.append((x,y,ground_z(x,y)))
for j in range(n):
    for i in range(n):
        k=j*(n+1)+i;faces.append((k,k+1,k+n+2,k+n+1))
        x=-20+40*(i+.5)/n;y=-20+40*(j+.5)/n;dist,courtyard=path_distance(x,y)
        indices.append(1 if dist<1.35 or courtyard<1 else 0)
terrain=mesh_obj('Continuous sculpted terrain',verts,faces,M['Earth'],land,True);terrain.data.materials.append(M['Mud'])
for p,idx in zip(terrain.data.polygons,indices):p.material_index=idx;p.use_smooth=True
box('Marsh water',(-15,0,-.155),(25,46,.02),M['Water'],land,0)
for i in range(18):
    x=R.uniform(-2.4,2.2);y=R.uniform(-10,2.7)
    dist,c=path_distance(x,y)
    if dist>1.3 and c>1:continue
    points=[(x+math.cos(k*math.tau/16)*R.uniform(.25,.55),y+math.sin(k*math.tau/16)*.20,ground_z(x,y)+.012) for k in range(16)]
    mesh_obj('Shallow road puddle',points,[tuple(range(16))],M['Water'],land)

# 2. Rectangular pump station. Every wall shares the same perpendicular local axes.
s=SPEC['station'];station=group('02_Pump_station',s['position'],s['yaw_degrees'])
half=s['width']/2-.09;depth=s['depth']/2-.09;base=.12;high=s['wall_height']
box('Concrete foundation',(0,0,.04),(s['width']+.14,s['depth']+.14,.16),M['ConcreteEdge'],station,.03,True)
box('Back wall',(0,depth,base+high/2),(s['width'],.18,high),M['Concrete'],station,.025,True)
for side in [-1,1]:box('Side wall',(side*half,0,base+high/2),(.18,s['depth'],high),M['Concrete'],station,.025,True)
wl,wr=-1.95,-.75;dl,dr=.20,1.40;wlo,whi=1.15,2.15
def front_piece(name,l,r,z,h):return box(name,((l+r)/2,-depth,base+z+h/2),(r-l,.18,h),M['Concrete'],station,.018,True)
for i,(l,r) in enumerate([(-half,wl),(wr,dl),(dr,half)]):front_piece('Facade full-height pier %d'%i,l,r,0,high)
front_piece('Window sill masonry',wl,wr,0,wlo);front_piece('Window head masonry',wl,wr,whi,high-whi)
front_piece('Door lintel',dl,dr,s['door_height'],high-s['door_height'])
for x in [wl,wr]:box('Window jamb',(x,-depth-.12,base+(wlo+whi)/2),(.065,.07,whi-wlo+.10),M['Iron'],station)
for z in [wlo,whi]:box('Window horizontal frame',((wl+wr)/2,-depth-.12,base+z),(wr-wl+.1,.07,.065),M['Iron'],station)
for x in [wl+(wr-wl)/3,wl+2*(wr-wl)/3]:box('Window mullion',(x,-depth-.14,base+(wlo+whi)/2),(.035,.05,whi-wlo),M['Iron'],station)
box('Window transom',((wl+wr)/2,-depth-.14,base+(wlo+whi)/2),(wr-wl,.05,.035),M['Iron'],station)
for i in range(3):
    for j in range(2):
        if (i,j)==(1,1):continue
        x=wl+(i+.5)*(wr-wl)/3;z=base+wlo+(j+.5)*(whi-wlo)/2
        box('Surviving glass pane',(x,-depth-.10,z),((wr-wl)/3-.04,.012,(whi-wlo)/2-.035),M['Glass'],station,0)
for x in [dl,dr]:box('Door jamb',(x,-depth-.12,base+s['door_height']/2),(.075,.09,s['door_height']),M['Iron'],station)
box('Door frame header',((dl+dr)/2,-depth-.12,base+s['door_height']),(s['door_width']+.08,.09,.075),M['Iron'],station)
door=group('Open steel door');door.parent=station;door.location=(dr,-depth,base);door.rotation_euler.z=math.radians(-70)
box('Open door leaf',(-s['door_width']/2,0,s['door_height']/2),(s['door_width'],.05,s['door_height']),M['DarkOlive'],door,.025,True)
box('Entrance threshold',((dl+dr)/2,-depth-.15,.08),(1.35,.40,.16),M['ConcreteEdge'],station,.02,True)
# Corrugated roof is a rectangle on one sloped plane, with parallel edges.
roof_width=s['width']+.44;roof_depth=s['depth']+.44
for sheet in range(7):
    v=[];f=[];segments=30
    for y in [-roof_depth/2,roof_depth/2]:
        for i in range(segments+1):
            x=-roof_width/2+roof_width*(sheet+i/segments)/7
            z=base+high+.10+.045*y+.028*math.sin(i/segments*math.tau*4)
            v.append((x,y,z))
    for i in range(segments):f.append((i,i+1,segments+2+i,segments+1+i))
    roof=mesh_obj('Parallel corrugated roof sheet %d'%sheet,v,f,M['Rust'] if sheet<2 else M['RoofSteel'],station,True)
    mod=roof.modifiers.new('Sheet thickness','SOLIDIFY');mod.thickness=.025
for y in [-roof_depth/2,roof_depth/2]:beam('Straight roof fascia',(-roof_width/2,y,base+high+.1+.045*y),(roof_width/2,y,base+high+.1+.045*y),.07,M['Iron'],station)
cylinder('Pump riser',(-1,.75,base),(-1,.75,2.2),.16,M['Iron'],station,20,collision=True)
cylinder('Pump pipe elbow',(-1,.75,2.2),(-1,1.8,2.2),.16,M['Iron'],station,20)
ring('Valve handwheel',(-1,.50,1.25),(0,1,0),.26,.025,M['Rust'],station)
for i in range(5):
    t=i*math.tau/5;cylinder('Valve handwheel spoke',(-1,.5,1.25),(-1+math.cos(t)*.26,.5,1.25+math.sin(t)*.26),.014,M['Iron'],station,6)

# 3. A metric vehicle, constructed independently of any drawing or camera.
t=SPEC['truck'];truck=group('03_Truck',t['position'],t['yaw_degrees']);tw=t['width'];rr=t['wheel_radius']
box('Truck frame',(0,.0,.72),(1.8,6.3,.20),M['Iron'],truck,.025,True)
for x in [-.73,.73]:box('Longitudinal frame rail',(x,0,.60),(.14,6.3,.22),M['Iron'],truck,.015)
for y in [-1.85,1.95]:cylinder('Axle',(-1.25,y,rr),(1.25,y,rr),.09,M['Iron'],truck,12)
# Open bed with actual boards and attached corner posts.
box('Cargo bed frame',(0,1.85,1.02),(tw,3.1,.18),M['DarkOlive'],truck,.02,True)
for i in range(10):box('Cargo floor plank',(-tw/2+(i+.5)*tw/10,1.85,1.13),(tw/10-.012,3.05,.10),M['Timber'],truck,.008)
for side in [-1,1]:
    for j in range(3):box('Cargo side board',(side*(tw/2-.03),1.85,1.35+j*.24),(.09,3.12,.19),M['Olive'],truck,.012)
    for y in [.30,1.85,3.40]:box('Cargo structural upright',(side*(tw/2+.015),y,1.52),(.12,.13,1.05),M['Iron'],truck,.012)
for y in [.30,3.40]:
    for j in range(3):box('Cargo end board',(0,y,1.35+j*.24),(tw,.09,.19),M['Olive'],truck,.012)
box('Cab floor',(0,-.65,.92),(tw,1.82,.18),M['Iron'],truck,.025,True)
box('Cab lower body',(0,-.65,1.30),(tw,1.82,.72),M['Olive'],truck,.055,True)
box('Cab roof',(0,-.53,2.63),(tw+.04,1.72,.14),M['Olive'],truck,.065,True)
# Sloping windscreen: its sides meet the roof and the body, with real frame members.
wind=[Vector((-1.05,-1.57,1.66)),Vector((1.05,-1.57,1.66)),Vector((1.05,-1.30,2.55)),Vector((-1.05,-1.30,2.55))]
mesh_obj('Sloping windscreen',wind,[(0,1,2,3)],M['Glass'],truck)
for i in range(4):beam('Windscreen perimeter',wind[i],wind[(i+1)%4],.08,M['Olive'],truck)
beam('Windscreen centre bar',(0,-1.58,1.66),(0,-1.31,2.55),.045,M['Iron'],truck)
for side in [-1,1]:
    x=side*1.14
    side_pts=[(x,-1.52,1.66),(x,.30,1.66),(x,.30,2.55),(x,-1.28,2.55)]
    mesh_obj('Cab side glass',side_pts,[(0,1,2,3)],M['Glass'],truck)
    for i in [0,1,3]:beam('Cab pillar',side_pts[i],side_pts[(i+1)%4],.09,M['Olive'],truck)
    box('Cab rear pillar',(x,.31,2.12),(.11,.11,.95),M['Olive'],truck,.02)
    box('Door seam',(side*1.182,-.65,1.28),(.01,1.66,.60),M['DarkOlive'],truck,.012)
    box('Door outer panel',(side*1.19,-.65,1.29),(.025,1.59,.54),M['Olive'],truck,.02)
    box('Door handle',(side*1.22,-.15,1.52),(.04,.18,.04),M['Iron'],truck,.012)
    box('Entry step',(side*1.24,-.65,.79),(.35,1.42,.12),M['Iron'],truck,.025,True)
    cylinder('Mirror stalk',(x,-1.33,1.95),(side*1.5,-1.4,2.14),.022,M['Iron'],truck,8)
    box('Mirror casing',(side*1.5,-1.4,2.27),(.14,.09,.30),M['Iron'],truck,.025)
box('Cab rear panel',(0,.35,2.08),(tw,.12,.96),M['Olive'],truck,.02,True)
# Bonnet is a connected wedge, not a tall cube or a stretched image-shaped prism.
hood_v=[(-1.12,-3.13,.82),(1.12,-3.13,.82),(1.12,-1.57,.82),(-1.12,-1.57,.82),(-1.12,-3.13,1.48),(1.12,-3.13,1.48),(1.12,-1.57,1.64),(-1.12,-1.57,1.64)]
hood=mesh_obj('Bonnet wedge',hood_v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],M['Olive'],truck,True)
mod=hood.modifiers.new('Bonnet rounded edges','BEVEL');mod.width=.05;mod.segments=3
beam('Bonnet centre seam',(0,-3.1,1.49),(0,-1.6,1.65),.018,M['Iron'],truck)
box('Radiator recess',(0,-3.16,1.06),(1.64,.07,.68),M['Rubber'],truck,.02)
for i in range(7):box('Radiator upright',(-.73+i*.243,-3.21,1.06),(.045,.035,.62),M['Iron'],truck,.008)
for z in [.80,1.03,1.27]:box('Radiator cross member',(0,-3.23,z),(1.64,.03,.035),M['Iron'],truck,.008)
box('Front bumper',(0,-3.40,.55),(2.52,.22,.17),M['Iron'],truck,.035,True)
for side in [-1,1]:
    cylinder('Headlamp', (side*.98,-3.16,1.15),(side*.98,-3.26,1.15),.15,M['LampGlass'],truck,24)
    for axle in [-1.85,1.95]:
        x=side*1.18
        cylinder('Tyre',(x-.19,axle,rr),(x+.19,axle,rr),rr,M['Rubber'],truck,32,collision=True)
        cylinder('Wheel rim',(x+side*.20,axle,rr),(x+side*.235,axle,rr),.29,M['Iron'],truck,24)
        cylinder('Wheel hub',(x+side*.24,axle,rr),(x+side*.32,axle,rr),.13,M['Iron'],truck,16)
        for i in range(8):
            a=i*math.tau/8
            cylinder('Wheel lug',(x+side*.24,axle+math.cos(a)*.21,rr+math.sin(a)*.21),(x+side*.28,axle+math.cos(a)*.21,rr+math.sin(a)*.21),.025,M['Iron'],truck,6)
        # Semi-annular wheel arch, concentric with the actual tyre.
        va=[];fa=[];segments=18
        for edge_x in [x-.24,x+.24]:
            for i in range(segments+1):
                angle=math.radians(15)+math.radians(150)*i/segments
                va.append((edge_x,axle+math.cos(angle)*.69,rr+math.sin(angle)*.69))
        for i in range(segments):fa.append((i,i+1,segments+2+i,segments+1+i))
        fender=mesh_obj('Concentric wheel arch',va,fa,M['Olive'],truck)
        sol=fender.modifiers.new('Fender steel thickness','SOLIDIFY');sol.thickness=.035

# 4. Human-scale furniture and props with grounded legs, parallel boards and real joints.
b=SPEC['bench'];bench=group('04_Bench',b['position'],b['yaw_degrees'])
for x in [-.72,.72]:
    for y in [-.22,.22]:box('Bench foot',(x,y,.23),(.10,.10,.46),M['Timber'],bench,.012,True)
    box('Bench transverse bearer',(x,0,.40),(.12,.64,.12),M['Timber'],bench,.012)
for i in range(4):box('Bench seat slat',(0,-.225+i*.15,.46),(1.9,.13,.075),M['TimberLight'],bench,.012,True)
for x in [-.72,.72]:box('Bench back upright',(x,.26,.69),(.09,.09,.68),M['Timber'],bench,.012,True)
for z in [.75,.94]:box('Bench back slat',(0,.28,z),(1.9,.08,.15),M['TimberLight'],bench,.012,True)
props=group('05_Crates_barrels_and_pallet')
for i,(x,y,zsize) in enumerate([(-4.7,2.0,.8),(-1.15,2.7,.95),(1.5,4.9,.90),(1.15,3.7,.55)]):
    z=ground_z(x,y)
    box('Crate body %d'%i,(x,y,z+zsize/2),(zsize,zsize*.85,zsize),M['DarkOlive'],props,.025,True)
    for side in [-1,1]:
        box('Crate upright strap',(x+side*zsize*.37,y-zsize*.435,z+zsize/2),(.055,.04,zsize*.95),M['TimberLight'],props,.008)
    for zoff in [.10,zsize-.10]:box('Crate cross strap',(x,y-zsize*.435,z+zoff),(zsize*.95,.04,.055),M['TimberLight'],props,.008)
for i,(x,y) in enumerate([(-5.5,1.65),(-1.2,4.7)]):
    z=ground_z(x,y)
    cylinder('Oil drum %d'%i,(x,y,z),(x,y,z+.91),.29,M['Rust'],props,28,collision=True)
    for off in [.08,.30,.62,.84]:ring('Drum rolled rib',(x,y,z+off),(0,0,1),.29,.018,M['Iron'],props)
    cylinder('Drum bung',(x+.11,y,z+.91),(x+.11,y,z+.935),.035,M['Iron'],props,10)
pallet=group('06_Leaning_pallet',(-6.3,2.45,ground_z(-6.3,2.45)+.015),-5);pallet.rotation_euler.x=math.radians(-12)
for x in [-.42,.42]:box('Pallet bearer',(x,0,.58),(.10,.13,1.16),M['Timber'],pallet,.01,True)
for i in range(6):box('Pallet face plank',(0,-.08,.10+i*.19),(1.1,.08,.14),M['TimberLight'],pallet,.01,True)
fence=group('07_Fence_and_warning_board')
fence_points=[Vector((6.8,-6.0,0)),Vector((7.6,-3.6,0)),Vector((8.3,-1.1,0)),Vector((8.8,1.5,0))]
for i,p in enumerate(fence_points):
    z=ground_z(p.x,p.y);p.z=z
    box('Fence post',(p.x,p.y,z+.8),(.13,.13,1.6),M['Timber'],fence,.015,True)
    if i:
        for h in [.5,.95,1.4]:beam('Fence timber rail',fence_points[i-1]+Vector((0,0,h)),p+Vector((0,0,h)),.10,M['TimberLight'],fence,.14,True)
board=group('08_Warning_sign',(6.5,-4.3,ground_z(6.5,-4.3)),-8)
for x in [-.43,.43]:box('Sign post',(x,0,.85),(.09,.09,1.7),M['Timber'],board,.01,True)
box('Warning steel board',(0,-.06,1.25),(1.25,.05,.75),M['Red'],board,.02,True)
for x in [-.55,.55]:box('Sign side frame',(x,-.10,1.25),(.055,.04,.72),M['Iron'],board,.008)
for z in [.9,1.6]:box('Sign top bottom frame',(0,-.10,z),(1.15,.04,.045),M['Iron'],board,.008)
markers=group('09_Route_markers')
flagpoints=[Vector((1.3,-8,0)),Vector((1.3,-5.4,0)),Vector((1.9,-2.9,0)),Vector((2.6,-.5,0)),Vector((3.2,1.6,0))]
for i,p in enumerate(flagpoints):
    p.z=ground_z(p.x,p.y);cylinder('Marker stake',p,p+Vector((0,0,.95)),.016,M['TimberLight'],markers,8)
    a=p+Vector((0,0,.88));v=[a,a+Vector((.24,0,-.03)),a+Vector((.22,0,-.19)),a+Vector((0,0,-.17))]
    mesh_obj('Marker cloth',v,[(0,1,2,3)],M['Red'] if i%2==0 else M['White'],markers)
    if i:cylinder('Marking cord',flagpoints[i-1]+Vector((0,0,.72)),p+Vector((0,0,.72)),.008,M['Red'],markers,6)
cylinder('Fallen tree on the bank',(-8,-6.2,.02),(-5.9,-5.2,.16),.15,M['Bark'],props,14,collision=True)

# 5. Trees grow from world-space ground positions; every crown has supporting branches.
forest=group('10_Forest')
lv=[];lf=[];lm=[]
def leaf(p,axis,side,size,mat):
    p=Vector(p);a=Vector(axis).normalized()*size;b=Vector(side).normalized()*size*.42;k=len(lv)
    lv.extend([p-a,p+b,p+a,p-b]);lf.append((k,k+1,k+2,k+3));lm.append(mat)

birches=[(-7.2,-4.5,8.2),(-6.5,0.1,8.8),(-5.8,8.2,8.5),(-.2,9.8,7.6),(7.2,8.0,8.0),(10.0,-4,9.0)]
for index,(x,y,h) in enumerate(birches):
    root=Vector((x,y,ground_z(x,y)));top=root+Vector((R.uniform(-.3,.3),R.uniform(-.3,.3),h))
    cylinder('Birch trunk %d'%index,root,top,.14,M['Bark'],forest,12,.055,True)
    for j in range(15):
        p=root.lerp(top,(j+.6)/16)
        cylinder('Bark scar',p+Vector((-.12,-.02,0)),p+Vector((-.12,-.02,.035)),.025,M['BarkScar'],forest,5)
    for j in range(9):
        start=root.lerp(top,.48+j*.055);angle=j*2.4+index
        end=start+Vector((math.cos(angle)*1.7,math.sin(angle)*1.7,.8))
        cylinder('Main birch branch',start,end,.04,M['Bark'],forest,7,.009)
        for k in range(7):
            t=(k+1)/8;p=start.lerp(end,t)
            twig=p+Vector((R.uniform(-.45,.45),R.uniform(-.45,.45),R.uniform(.15,.5)))
            cylinder('Terminal twig',p,twig,.009,M['BarkScar'],forest,5,.003)
            for n in range(5):
                q=p.lerp(twig,(n+1)/6);side=Vector((math.cos(angle+math.pi/2),math.sin(angle+math.pi/2),.3))
                q+=side*(.04 if n%2 else -.04)
                leaf(q,twig-p,side,R.uniform(.045,.085),n%5==0)
for i,(x,y,h) in enumerate([(-11,9,8),(-9,11,10),(-6,12,9),(-2,12,10),(3,12,9),(8,11,10),(11,7,10),(12,2,9),(11,-5,10),(10,-10,10)]):
    root=Vector((x,y,ground_z(x,y)));top=root+Vector((0,0,h))
    cylinder('Fir trunk',root,top,.20,M['Timber'],forest,12,.05,True)
    for level in range(13):
        t=.16+level*.061;start=root.lerp(top,t);spread=2.2*(1-t)+.15
        for j in range(9):
            a=j*math.tau/9+level*.38;direction=Vector((math.cos(a),math.sin(a),-.16))
            end=start+direction*spread
            cylinder('Fir supporting bough',start,end,.022,M['Timber'],forest,6,.004)
            side=Vector((-math.sin(a),math.cos(a),.12))
            for k in range(9):
                p=start.lerp(end,(k+1)/10)
                for sign in [-1,1]:leaf(p+side*.12*sign,direction+side*.65*sign,side,.19*(1-k/14),2 if k%3 else 3)
leaves=mesh_obj('Connected leaf and needle clusters',lv,lf,M['Leaf'],forest)
for key in ['LeafOchre','Pine','PineTip']:leaves.data.materials.append(M[key])
for poly,idx in zip(leaves.data.polygons,lm):poly.material_index=int(idx)
for i in range(280):
    y=R.uniform(-12,10);x=coast(y)+R.uniform(-.15,.50);z=ground_z(x,y)
    for j in range(3):
        a=Vector((x+R.uniform(-.12,.12),y+R.uniform(-.12,.12),z))
        b=a+Vector((R.uniform(-.1,.1),R.uniform(-.1,.1),R.uniform(.65,1.4)))
        cylinder('Marsh reed',a,b,.009,M['Reed'],forest,4,.004)
        if j==0:cylinder('Cattail head',b-Vector((0,0,.14)),b,.024,M['Timber'],forest,6)
for i in range(100):
    x,y=R.uniform(-6.5,9),R.uniform(-10,9)
    dist,c=path_distance(x,y)
    if x<coast(y)+.6:continue
    if dist<1.0 and i%4:continue
    z=ground_z(x,y);size=R.uniform(.045,.13)
    ob=box('Scattered stone',(x,y,z+size*.32),(size*1.4,size,size*.65),M['Stone'],land,.025)
    ob.rotation_euler.z=R.random()*math.tau

# The scene is complete before camera choice. All objects keep their metric geometry.
cam_spec=SPEC['camera'];cam_data=bpy.data.cameras.new('Physical perspective lens')
camera=bpy.data.objects.new('Camera_MAIN_PERSPECTIVE',cam_data);scene.collection.objects.link(camera)
camera.location=cam_spec['position'];target=Vector(cam_spec['target'])
camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
cam_data.type='PERSP';cam_data.lens=cam_spec['lens_mm'];cam_data.sensor_width=cam_spec['sensor_width_mm'];cam_data.sensor_fit='HORIZONTAL'
cam_data.clip_start=cam_spec['near'];cam_data.clip_end=cam_spec['far'];scene.camera=camera
scene.world.use_nodes=True
world_bg=scene.world.node_tree.nodes.get('Background');world_bg.inputs['Color'].default_value=(.22,.29,.38,1);world_bg.inputs['Strength'].default_value=.55
area_data=bpy.data.lights.new('Cloudy sky key','AREA');area_data.energy=3000;area_data.shape='DISK';area_data.size=15
area=bpy.data.objects.new('Cloudy sky key',area_data);scene.collection.objects.link(area);area.location=(-5,-8,15);area.rotation_euler=(Vector((0,2,0))-area.location).to_track_quat('-Z','Y').to_euler()
fill_data=bpy.data.lights.new('Soft sky fill','AREA');fill_data.energy=1400;fill_data.size=10
fill=bpy.data.objects.new('Soft sky fill',fill_data);scene.collection.objects.link(fill);fill.location=(8,6,11);fill.rotation_euler=(Vector((0,2,0))-fill.location).to_track_quat('-Z','Y').to_euler()
scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=.5
scene.render.image_settings.color_mode='RGBA'
# Store one authoritative camera and GLB-axis conversion for future engine light passes.
bpy.context.view_layer.update()
conversion=Matrix(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))
godot_camera=conversion@camera.matrix_world
vertical_fov=2*math.atan(cam_data.sensor_width*SPEC['resolution'][1]/SPEC['resolution'][0]/(2*cam_data.lens))
metadata={'projection':'perspective','units':'metres','resolution':SPEC['resolution'],'lens_mm':cam_data.lens,'sensor_width_mm':cam_data.sensor_width,'vertical_fov_degrees':math.degrees(vertical_fov),'near':cam_data.clip_start,'far':cam_data.clip_end,'blender_camera_world':[list(row) for row in camera.matrix_world],'godot_camera_world_rows':[list(row) for row in godot_camera],'workflow':'metric scene first; camera second; no image-space fitting'}
(OUT/'camera.json').write_text(json.dumps(metadata,indent=2)+'\n')
scene.render.filepath=str(RENDERS/'01_perspective.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.render.render(write_still=True)
original_matrix=camera.matrix_world.copy()
camera.location=(20,-12,13);camera.rotation_euler=(Vector((0,2,1))-camera.location).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_percentage=65;scene.render.filepath=str(RENDERS/'02_inspection.png');bpy.ops.render.render(write_still=True)
camera.location=(0,1,32);camera.rotation_euler=(0,0,0);camera.data.type='ORTHO';camera.data.ortho_scale=28
scene.render.filepath=str(RENDERS/'03_top_plan.png');bpy.ops.render.render(write_still=True)
camera.data.type='PERSP';camera.matrix_world=original_matrix;scene.render.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
report={'blender':bpy.app.version_string,'mesh_objects':sum(o.type=='MESH' for o in scene.objects),'metric_spec':'scene_spec.json','camera':'camera.json','source_images_used_for_geometry':False,'image_fitting_used':False,'geometry_warping_used':False,'tyres':4,'station_dimensions':[SPEC['station'][k] for k in ['width','depth','wall_height']],'truck_dimensions':[SPEC['truck'][k] for k in ['width','length','cab_height']]}
(OUT/'build_report.json').write_text(json.dumps(report,indent=2)+'\n')
print('METRIC_MARSH_READY '+str(OUT))
