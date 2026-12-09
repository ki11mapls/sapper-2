"""Original painterly RPG protagonist: low-poly anatomy, UVs, rig and real clips."""
from pathlib import Path
import bpy,math,json
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'experiments/painterly_hero';OUT.mkdir(exist_ok=True);(OUT/'.gdignore').touch()
bpy.ops.wm.read_factory_settings(use_empty=True);scene=bpy.context.scene
bpy.context.preferences.filepaths.file_preview_type='NONE';scene.unit_settings.system='METRIC'
V=[];F=[];BONES=[];COLORS=[]
palette={'coat':(.20,.24,.21,1),'trouser':(.23,.22,.20,1),'boot':(.095,.075,.062,1),'skin':(.48,.35,.27,1),'hair':(.11,.085,.068,1),'shirt':(.43,.39,.30,1),'leather':(.20,.12,.075,1)}
def add(v,f,bone,mat):
    off=len(V);V.extend(tuple(p) for p in v);F.extend(tuple(off+i for i in p) for p in f);BONES.extend([bone]*len(v));COLORS.extend([mat]*len(f))
def rings(name,rows,bone,mat,sides=12):
    verts=[];faces=[]
    for x,y,z,rx,ry in rows:
        verts.extend((x+rx*math.cos(i*math.tau/sides),y+ry*math.sin(i*math.tau/sides),z) for i in range(sides))
    faces.append(tuple(reversed(range(sides))))
    for j in range(len(rows)-1):
        for i in range(sides):faces.append((j*sides+i,j*sides+(i+1)%sides,(j+1)*sides+(i+1)%sides,(j+1)*sides+i))
    faces.append(tuple(range((len(rows)-1)*sides,len(rows)*sides)))
    add(verts,faces,bone,mat)
def patch(v,mat,bone='Chest'):add(v,[tuple(range(len(v)))],bone,mat)
# Clothing has shaped sections, human shoulders, tapered waist, irregular hem.
rings('coat torso',[(0,0,.84,.242,.160),(0,0,.94,.230,.155),(0,.008,1.08,.177,.125),(0,.012,1.25,.192,.137),(0,.018,1.39,.225,.13),(0,.018,1.46,.209,.112),(0,.01,1.49,.12,.09)],'Chest','coat',16)
rings('shirt neck',[(0,0,1.43,.10,.08),(0,0,1.52,.075,.068),(0,-.005,1.57,.065,.060)],'Chest','shirt')
# Neck, jaw, cheek planes and forehead; face is not a sphere or oversized head.
rings('head',[(0,-.014,1.51,.055,.052),(0,-.018,1.55,.064,.071),(0,-.014,1.59,.079,.084),(0,0,1.65,.083,.086),(0,.004,1.71,.078,.081),(0,.009,1.75,.066,.070),(0,.013,1.78,.036,.047)],'Head','skin',16)
# A projecting nose, small ears and chin silhouette, with painted facial features later.
add([(-.016,-.075,1.68),(.016,-.075,1.68),(-.019,-.118,1.625),(.019,-.118,1.625),(-.023,-.082,1.61),(.023,-.082,1.61)],[(0,1,3,2),(2,3,5,4),(0,2,4),(1,5,3),(0,4,5,1)],'Head','skin')
for s in [-1,1]:rings('ear',[(s*.083,.006,1.607,.010,.020),(s*.088,.005,1.642,.014,.024),(s*.082,.007,1.666,.009,.017)],'Head','skin',8)
rings('hair',[(0,.017,1.697,.079,.077),(0,.015,1.737,.077,.078),(0,.015,1.773,.056,.060),(0,.015,1.788,.018,.024)],'Head','hair',16)
# Short collar and lapels protrude a little; painted seams carry the fine detail.
for s in [-1,1]:
    patch([(s*.058,-.084,1.48),(s*.135,-.11,1.44),(s*.104,-.151,1.27),(s*.020,-.143,1.37)],'coat')
    patch([(s*.10,-.13,1.13),(s*.16,-.117,1.13),(s*.16,-.120,1.04),(s*.10,-.133,1.04)],'coat')
for s,side in [(-1,'L'),(1,'R')]:
    rings('upper trouser',[(s*.103,0,.96,.095,.105),(s*.115,0,.87,.10,.109),(s*.121,-.004,.69,.082,.094),(s*.12,-.014,.54,.070,.084),(s*.116,.006,.42,.071,.077),(s*.113,.013,.26,.061,.066),(s*.113,.006,.18,.063,.065)],'Thigh.'+side,'trouser',12)
    # Boot with a forward toe and narrow ankle, not a featureless cylinder.
    rings('boot',[(s*.113,-.055,.025,.080,.158),(s*.113,-.055,.065,.080,.158),(s*.113,-.042,.115,.076,.143),(s*.113,.007,.16,.066,.075),(s*.113,.01,.26,.068,.071)],'Foot.'+side,'boot',12)
    rings('upper sleeve',[(s*.205,.015,1.44,.079,.086),(s*.253,.012,1.39,.079,.086),(s*.305,.003,1.28,.070,.078),(s*.34,-.012,1.20,.062,.07),(s*.363,-.023,1.10,.058,.065),(s*.389,-.036,1.00,.050,.057),(s*.393,-.038,.975,.049,.054)],'UpperArm.'+side,'coat',12)
    rings('hand',[(s*.395,-.04,.985,.036,.035),(s*.402,-.055,.945,.041,.039),(s*.405,-.061,.898,.037,.036),(s*.402,-.061,.881,.025,.026)],'Hand.'+side,'skin',10)
    rings('thumb',[(s*.363,-.065,.954,.016,.018),(s*.365,-.092,.928,.018,.018),(s*.372,-.096,.910,.012,.013)],'Hand.'+side,'skin',8)
# Compact worn leather document pouch on the hip, attached to the pelvis.
rings('field pouch',[(.214,.025,.83,.07,.07),(.218,.025,.94,.078,.075),(.215,.025,1.04,.07,.07)],'Pelvis','leather',8)
mesh=bpy.data.meshes.new('FieldworkerGeometry');mesh.from_pydata(V,[],F);mesh.update()
body=bpy.data.objects.new('Fieldworker',mesh);scene.collection.objects.link(body)
materials={}
for name,color in palette.items():
    mat=bpy.data.materials.new(name);mat.diffuse_color=color;mat.use_nodes=True
    shader=mat.node_tree.nodes.get('Principled BSDF');shader.inputs['Base Color'].default_value=color;shader.inputs['Roughness'].default_value=.97
    materials[name]=mat;mesh.materials.append(mat)
names=list(palette)
for p,mat in zip(mesh.polygons,COLORS):p.material_index=names.index(mat);p.use_smooth=True
# Two orthographic reference panels become a stable front/back UV projection.
uv=mesh.uv_layers.new(name='PaintedFrontBack')
for p in mesh.polygons:
    front=p.normal.y<=0
    for loop in p.loop_indices:
        v=mesh.vertices[mesh.loops[loop].vertex_index].co
        uv.data[loop].uv=((.25+v.x/4.4) if front else (.75-v.x/4.4),.5+(v.z-.92)/2.2)
# A real deforming skeleton, so paint remains attached while the character moves.
armdata=bpy.data.armatures.new('FieldworkerRig');rig=bpy.data.objects.new('FieldworkerRig',armdata);scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
spec=[('Root',(0,0,0),(0,0,.15),None),('Pelvis',(0,0,.88),(0,0,1.05),'Root'),('Chest',(0,0,1.05),(0,.015,1.47),'Pelvis'),('Head',(0,0,1.47),(0,0,1.78),'Chest')]
for s,side in [(-1,'L'),(1,'R')]:
    spec.extend([('Thigh.'+side,(s*.103,0,.94),(s*.12,-.014,.52),'Pelvis'),('Shin.'+side,(s*.12,-.014,.52),(s*.113,.01,.17),'Thigh.'+side),('Foot.'+side,(s*.113,.01,.17),(s*.113,-.13,.06),'Shin.'+side),('UpperArm.'+side,(s*.205,.015,1.44),(s*.34,-.012,1.19),'Chest'),('Forearm.'+side,(s*.34,-.012,1.19),(s*.393,-.038,.975),'UpperArm.'+side),('Hand.'+side,(s*.393,-.038,.975),(s*.403,-.06,.89),'Forearm.'+side)])
for name,head,tail,parent in spec:
    bone=armdata.edit_bones.new(name);bone.head=head;bone.tail=tail
    if parent:bone.parent=armdata.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
for name,_,_,_ in spec:body.vertex_groups.new(name=name)
for i,bone in enumerate(BONES):
    z=mesh.vertices[i].co.z
    if bone.startswith('Thigh.'):
        w=max(0,min(1,(z-.46)/.14));other=bone.replace('Thigh.','Shin.')
    elif bone.startswith('UpperArm.'):
        w=max(0,min(1,(z-1.14)/.11));other=bone.replace('UpperArm.','Forearm.')
    else:w=1;other=bone
    if w>0:body.vertex_groups[bone].add([i],w,'REPLACE')
    if w<1:body.vertex_groups[other].add([i],1-w,'REPLACE')
body.parent=rig;mod=body.modifiers.new('Deforming skeleton','ARMATURE');mod.object=rig
rig.animation_data_create()
for name,length in [('Idle',60),('Walk',30)]:
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    for frame in range(length+1):
        phase=frame/length*math.tau
        for bone in rig.pose.bones:bone.rotation_mode='XYZ';bone.rotation_euler=(0,0,0);bone.location=(0,0,0)
        rig.pose.bones['Chest'].rotation_euler.x=.055+(.012*math.sin(phase) if name=='Idle' else .012*math.cos(phase*2))
        rig.pose.bones['Head'].rotation_euler.x=-.04
        if name=='Walk':
            for side,sign in [('L',1),('R',-1)]:
                t=phase+(0 if sign==1 else math.pi)
                rig.pose.bones['Thigh.'+side].rotation_euler.x=.36*math.sin(t)
                rig.pose.bones['Shin.'+side].rotation_euler.x=-.42*max(0,-math.sin(t))
                rig.pose.bones['Foot.'+side].rotation_euler.x=.08*math.sin(t)
                rig.pose.bones['UpperArm.'+side].rotation_euler.x=-.22*math.sin(t)
                rig.pose.bones['Forearm.'+side].rotation_euler.x=-.08-.04*math.sin(t)
            rig.pose.bones['Pelvis'].location.y=.012*(1-math.cos(phase*2))
        for bone in rig.pose.bones:
            bone.keyframe_insert('rotation_euler',frame=frame);bone.keyframe_insert('location',frame=frame)
    track=rig.animation_data.nla_tracks.new();track.name=name;track.strips.new(name,0,action);track.mute=True
    rig.animation_data.action=None
scene.frame_set(0)
for bone in rig.pose.bones:bone.rotation_euler=(0,0,0);bone.location=(0,0,0)
# Native reference: front at left, back at right. No old soldier art is involved.
rig.location.x=-1.1
back=body.copy();back.data=body.data;scene.collection.objects.link(back);back.parent=None;back.modifiers.clear();back.location=(1.1,0,0);back.rotation_euler.z=math.pi
world=bpy.data.worlds.new('Studio');world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.24,.24,.24,1);world.node_tree.nodes['Background'].inputs[1].default_value=.8;scene.world=world
lightdata=bpy.data.lights.new('Softbox','AREA');lightdata.energy=250;lightdata.size=5;light=bpy.data.objects.new('Softbox',lightdata);scene.collection.objects.link(light);light.location=(0,-4,4);light.rotation_euler=(Vector((0,0,1))-light.location).to_track_quat('-Z','Y').to_euler()
camera_data=bpy.data.cameras.new('Camera');camera=bpy.data.objects.new('Camera',camera_data);scene.collection.objects.link(camera);scene.camera=camera
camera.location=(0,-5,.92);camera.rotation_euler=(math.pi/2,0,0);camera_data.type='ORTHO';camera_data.ortho_scale=4.4
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.render.resolution_x=2048;scene.render.resolution_y=1024;scene.render.resolution_percentage=100
prefs=bpy.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.get_devices()
for device in prefs.devices:device.use=device.type=='OPTIX'
scene.cycles.device='GPU' if any(d.use for d in prefs.devices) else 'CPU'
scene.view_settings.view_transform='Standard';scene.render.image_settings.file_format='PNG';scene.render.filepath=str(OUT/'paint_guide.png')
bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(back,do_unlink=True);rig.location=(0,0,0)
camera.location=(2.8,-4,2.1);camera.rotation_euler=(Vector((0,0,.92))-camera.location).to_track_quat('-Z','Y').to_euler();camera_data.ortho_scale=2.15
scene.render.resolution_x=900;scene.render.resolution_y=1000
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'fieldworker_base.blend'))
mesh.calc_loop_triangles();report={'height_m':max(v.co.z for v in mesh.vertices)-min(v.co.z for v in mesh.vertices),'triangles':len(mesh.loop_triangles),'bones':len(armdata.bones),'vertices':len(mesh.vertices),'actions':['Idle','Walk'],'old_soldier_reference_used':False}
(OUT/'base_report.json').write_text(json.dumps(report,indent=2));print('PAINTERLY_HERO_BASE_READY '+json.dumps(report))
