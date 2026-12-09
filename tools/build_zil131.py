"""ZIL-131 inspired six-wheel army truck; native geometry before any overpainting."""
from pathlib import Path
import bpy,sys,math,json,shutil
from mathutils import Vector,Matrix
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'tools'))
from blender_mesh_utils import box,beam,cylinder,mesh_obj,bevel,ring
SRC=ROOT/'experiments/metric_marsh_v02';OUT=ROOT/'experiments/metric_marsh_v03'
OUT.mkdir(exist_ok=True);(OUT/'.gdignore').touch();RENDERS=OUT/'renders';RENDERS.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(SRC/'marsh_metric.blend'))
bpy.context.preferences.filepaths.file_preview_type='NONE'
scene=bpy.context.scene;truck=bpy.data.objects['03_Truck']
for ob in list(truck.children_recursive):bpy.data.objects.remove(ob,do_unlink=True)
M=bpy.data.materials
olive=M['Olive'];dark=M['DarkOlive'];iron=M['Iron'];rubber=M['Rubber'];glass=M['Glass'];wood=M['Timber']
def B(n,p,d,m=olive,r=.012,col=False):return box(n,p,d,m,truck,r,col)
def C(n,a,b,r,m=iron,nv=16,rt=None,col=False):return cylinder(n,a,b,r,m,truck,nv,rt,col)
def E(n,a,b,w,m=iron):return beam(n,a,b,w,m,truck)
def mesh(n,v,f,m=olive,col=False,r=0):
    o=mesh_obj(n,v,f,m,truck,col)
    if r:bevel(o,r,4)
    return o
def loft(n,sections,col=False):
    # Each section: longitudinal y, half width, bottom, crown shoulder and crown ridge.
    v=[]
    for y,w,lo,shoulder,hi in sections:
        v.extend([(-w,y,lo),(w,y,lo),(w,y,shoulder),(w*.8,y,hi),(-w*.8,y,hi),(-w,y,shoulder)])
    f=[tuple(reversed(range(6))),tuple(range((len(sections)-1)*6,len(sections)*6))]
    for k in range(len(sections)-1):
        for i in range(6):f.append((k*6+i,k*6+(i+1)%6,(k+1)*6+(i+1)%6,(k+1)*6+i))
    return mesh(n,v,f,olive,col,.045)

# 6x6 running gear: the characteristic rear tandem is essential to the silhouette.
AXLES=[-2.28,1.07,2.32];R=.56
for x in [-.54,.54]:B('ZIL chassis channel',(x,.05,.79),(.12,6.65,.24),iron,.012,True)
for y in [-2.7,-1.7,-.3,1.1,2.3,3.2]:B('Frame cross member',(0,y,.76),(1.2,.1,.14),iron)
for y in AXLES:
    C('Driven axle',(-.98,y,R),(.98,y,R),.085)
    C('Differential housing',(-.18,y,R),(.18,y,R),.20,iron,24)
    for x in [-.58,.58]:
        for j in range(3):B('Leaf spring',(x,y,.70+j*.027),(.08,1.0-j*.16,.025),iron,.006)
for a,b in zip(AXLES,AXLES[1:]):C('Propeller shaft',(0,a,.63),(0,b,.63),.045)
for side in [-1,1]:
    for axle in AXLES:
        x=side*.91
        v=[];f=[];steps=64
        profile=[(-.18,.30),(-.20,.40),(-.185,.49),(-.13,.55),(-.06,.56),(.06,.56),(.13,.55),(.185,.49),(.20,.40),(.18,.30)]
        for dx,rad in profile:
            v.extend((x+dx,axle+rad*math.cos(i*math.tau/steps),R+rad*math.sin(i*math.tau/steps)) for i in range(steps))
        for j in range(len(profile)):
            for i in range(steps):f.append((j*steps+i,j*steps+(i+1)%steps,((j+1)%len(profile))*steps+(i+1)%steps,((j+1)%len(profile))*steps+i))
        tyre=mesh('Tyre ZIL 12.00-20',v,f,rubber,True)
        for p in tyre.data.polygons:p.use_smooth=True
        for i in range(32):
            a=i*math.tau/32
            for sign in [-1,1]:
                centre=Vector((x+sign*.085,axle+.552*math.cos(a),R+.552*math.sin(a)))
                tread=B('Chevron tyre tread',centre,(.17,.085,.042),rubber,.008)
                tread.rotation_euler=(a-math.pi/2,sign*.30,0)
        C('Pressed steel wheel',(x,axle,R),(x+side*.21,axle,R),.31,olive,32)
        C('Wheel dish',(x+side*.215,axle,R),(x+side*.25,axle,R),.245,iron,32)
        C('Axle hub',(x+side*.255,axle,R),(x+side*.32,axle,R),.115,olive,24)
        for j in range(8):
            a=j*math.tau/8;p=(x+side*.26,axle+.177*math.cos(a),R+.177*math.sin(a))
            C('Wheel stud',p,(p[0]+side*.023,p[1],p[2]),.019,iron,6)
        if axle!=-2.28:B('Rear mud flap',(side*.91,axle+.62,.48),(.44,.035,.54),rubber,.005)

# Cab: rounded stampings and real gaps around glazing, rather than a square cube.
B('Cab lower shell',(0,-1.05,1.29),(2.18,1.50,.64),olive,.105,True)
loft('Rounded pressed cab roof',[(-1.77,.91,2.31,2.41,2.46),(-1.59,1.06,2.34,2.45,2.48),(-.42,1.06,2.33,2.44,2.47),(-.28,.96,2.29,2.39,2.43)],True)
B('Cab rear wall',(0,-.31,1.98),(2.12,.10,.80),olive,.07,True)
B('Rear cab window',(0,-.249,2.04),(.79,.014,.31),glass,.045)
for side in [-1,1]:
    # Door glass is trapezoidal, with a quarterlight and separate pillars.
    pts=[(side*1.065,-1.72,1.72),(side*1.09,-.38,1.72),(side*1.03,-.39,2.32),(side*1.015,-1.52,2.33)]
    mesh('Door window glass',pts,[(0,1,2,3)],glass)
    for j in range(4):E('Door window frame',pts[j],pts[(j+1)%4],.045,olive)
    E('Quarterlight division',(side*1.06,-1.36,1.73),(side*1.025,-1.25,2.33),.025,olive)
    B('Door shut line',(side*1.094,-1.0,1.39),(.012,1.24,.47),dark,.045)
    B('Pressed door skin',(side*1.105,-1.,1.4),(.02,1.19,.43),olive,.045)
    B('Door handle',(side*1.13,-.56,1.62),(.035,.14,.026),iron,.008)
    B('Entry step',(side*1.13,-.71,.89),(.27,.65,.08),iron,.015,True)
    E('Mirror stay',(side*1.06,-1.49,1.9),(side*1.39,-1.75,2.04),.025)
    E('Mirror upper stay',(side*1.06,-1.48,2.25),(side*1.39,-1.75,2.04),.02)
    B('Rectangular mirror',(side*1.4,-1.75,2.12),(.15,.06,.24),iron,.025)
    # Wrap-around windscreens meet centre bar and curve into the A-pillars.
    w=[(side*.025,-1.91,1.75),(side*.84,-1.91,1.75),(side*1.04,-1.72,1.76),(side*.99,-1.53,2.32),(side*.81,-1.70,2.35),(side*.025,-1.70,2.35)]
    mesh('Panoramic windscreen half',w,[(0,1,4,5),(1,2,3,4)],glass)
    for j in range(6):E('Windshield rubber seal',w[j],w[(j+1)%6],.027,rubber)
    E('Windscreen wiper arm',(side*.52,-1.93,1.77),(side*.42,-1.85,2.02),.013)
    E('Windscreen wiper blade',(side*.25,-1.85,2.03),(side*.62,-1.85,2.03),.018,rubber)
E('Windscreen centre bar',(0,-1.93,1.73),(0,-1.71,2.37),.038,olive)
loft('Rounded cowl',[(-1.99,.89,1.49,1.69,1.79),(-1.78,1.04,1.50,1.70,1.81)],True)

# Bonnet: narrow, crowned, with pressed flanks; separate squared military fenders.
loft('ZIL crowned bonnet',[(-3.13,.73,1.21,1.57,1.66),(-2.95,.77,1.22,1.63,1.73),(-2.06,.83,1.29,1.69,1.80),(-1.96,.84,1.30,1.70,1.81)],True)
E('Bonnet central hinge',(0,-3.08,1.68),(0,-2.0,1.82),.012,olive)
for side in [-1,1]:
    for j in range(8):B('Bonnet side ventilation',(side*(.785+j*.004),-2.82+j*.085,1.48),(.012,.025,.135),dark,.007)
    for y in [-2.95,-2.12]:B('Bonnet latch',(side*.84,y,1.40),(.025,.055,.09),iron,.008)
    # Steel fender upper band follows the front wheel without filling the arch.
    vs=[];fs=[];n=24
    for x in [side*.78,side*1.25]:
        for i in range(n+1):
            a=math.radians(4+172*i/n);vs.append((x,AXLES[0]+.68*math.cos(a),R+.68*math.sin(a)))
    for i in range(n):fs.append((i,i+1,n+2+i,n+1+i))
    arch=mesh('ZIL front fender arch',vs,fs);sol=arch.modifiers.new('Stamped steel','SOLIDIFY');sol.thickness=.035
    B('Squared headlight wing',(side*1.02,-2.94,1.15),(.47,.46,.39),olive,.035,True)
    C('Round headlamp rim',(side*1.02,-3.19,1.20),(side*1.02,-3.225,1.20),.145,iron,40)
    C('Headlamp glass',(side*1.02,-3.23,1.20),(side*1.02,-3.24,1.20),.126,M['LampGlass'],40)
    for dx in [-.075,0,.075]:E('Headlight guard',(side*1.02+dx,-3.26,1.09),(side*1.02+dx,-3.26,1.31),.009)
    C('Wing indicator',(side*1.08,-3.18,1.40),(side*1.08,-3.20,1.40),.055,M['Rust'],20)
    B('Rear tandem mudguard',(side*.92,1.68,1.25),(.58,2.74,.06),olive,.018)
B('Flat radiator surround',(0,-3.13,1.20),(1.53,.10,.89),olive,.045,True)
B('Dark radiator opening',(0,-3.192,1.20),(1.27,.015,.68),rubber,.035)
for i in range(11):B('ZIL vertical grille slat',(-.58+i*.116,-3.215,1.20),(.035,.025,.64),olive,.01)
B('Grille badge',(0,-3.235,1.51),(.17,.018,.065),iron,.008)
B('Channel front bumper',(0,-3.42,.70),(2.5,.20,.18),iron,.008,True)
for x in [-.78,.78]:
    E('Tow hook upright',(x,-3.54,.68),(x,-3.54,.8),.048)
    E('Tow hook return',(x,-3.54,.68),(x,-3.60,.7),.048)
C('Winch drum',(-.31,-3.23,.81),(.31,-3.23,.81),.14,iron,24)
for x in [-.54,.54]:B('Winch fairlead',(x,-3.4,.84),(.1,.14,.18),iron)

# Wooden army bed, twin fuel tanks, toolboxes and rear hardware.
B('Platform subframe',(0,1.67,1.25),(2.48,3.6,.18),dark,.015,True)
for i in range(14):B('Bed floor board',(-1.16+i*.178,1.67,1.38),(.167,3.56,.075),wood,.005)
for side in [-1,1]:
    for j in range(4):B('Army bed plank',(side*1.22,1.67,1.52+j*.18),(.065,3.60,.148),olive,.006)
    for y in [-.10,1.07,2.25,3.44]:
        B('Bed steel upright',(side*1.255,y,1.80),(.055,.075,.94),iron,.006)
        for z in [1.50,1.87,2.16]:C('Bed rivet',(side*1.28,y,z),(side*1.295,y,z),.015,iron,8)
    B('Fuel tank',(side*.83,.18,.88),(.53,.82,.39),dark,.05,True)
    for y in [-.07,.42]:B('Tank strap',(side*1.10,y,.88),(.025,.05,.4),iron)
    B('Rear reflector',(side*1.0,3.51,1.25),(.14,.035,.07),M['Red'],.008)
for y in [-.13,3.47]:
    for j in range(4):B('Bed end plank',(0,y,1.52+j*.18),(2.44,.065,.148),olive,.006)
    for x in [-.86,0,.86]:B('Tailgate steel strap',(x,y-.05 if y<0 else y+.05,1.82),(.07,.025,.86),iron,.005)
for x in [-.80,.80]:B('Tailgate hinge',(x,3.53,1.45),(.20,.04,.055),iron,.006)
B('Rear crossbar',(0,3.43,.78),(1.90,.12,.12),iron,.01,True)
# Interior readable through dark glass, and genuine cab roof details.
for x in [-.56,.56]:B('Cab seat',(x,-.65,1.52),(.54,.55,.13),rubber,.06)
C('Air cleaner pipe',(.85,-.35,1.4),(.85,-.35,2.47),.065,iron)
C('Intake cap',(.85,-.35,2.47),(.85,-.35,2.54),.12,olive,24)
B('Roof hatch',(0,-.89,2.49),(.65,.60,.025),olive,.045)
truck['vehicle']='ZIL-131 inspired, 6x6, native model';truck['axle_positions_m']=AXLES
bpy.context.view_layer.update()
spec=json.loads((SRC/'scene_spec.json').read_text());spec['truck'].update(model='ZIL-131',width=2.5,length=7.04,cab_height=2.48,wheel_radius=R,wheelbase=3.35,rear_tandem=1.25,axle_positions=AXLES)
(OUT/'scene_spec.json').write_text(json.dumps(spec,indent=2));shutil.copy2(SRC/'camera.json',OUT/'camera.json')
prefs=bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type='OPTIX';prefs.get_devices()
for device in prefs.devices:device.use=device.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.cycles.samples=48;cam=scene.camera;original=cam.matrix_world.copy();lens=cam.data.lens
scene.render.resolution_percentage=100;scene.render.filepath=str(RENDERS/'01_perspective.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'));bpy.ops.render.render(write_still=True)
target=truck.matrix_world@Vector((0,-.1,1.3))
hidden=[]
for ob in scene.objects:
    if ob.type=='MESH' and ob not in truck.children_recursive and not ob.name.startswith('Continuous sculpted terrain'):
        hidden.append((ob,ob.hide_render));ob.hide_render=True
for name,local in [('02_truck_front',(7,-10,5.5)),('03_truck_rear',(7,10,5.5))]:
    cam.location=truck.matrix_world@Vector(local);cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.lens=62
    scene.render.resolution_percentage=80;scene.render.filepath=str(RENDERS/(name+'.png'));bpy.ops.render.render(write_still=True)
for ob,was_hidden in hidden:ob.hide_render=was_hidden
cam.matrix_world=original;cam.data.lens=lens;scene.render.resolution_percentage=100;scene.render.filepath=str(RENDERS/'01_perspective.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
(OUT/'build_report.json').write_text(json.dumps({'vehicle':'ZIL-131 inspired','reference':'https://zil131.net/zil/131','axles':AXLES,'wheels':6,'collision_meshes':sum(bool(o.get('collision')) for o in scene.objects if o.type=='MESH')},indent=2))
print('ZIL131_READY '+str(OUT))
