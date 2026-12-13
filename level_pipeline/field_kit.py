from pathlib import Path
src=Path('level_pipeline/station_art.py').read_text(encoding='utf8')
exec(src[:src.index('# Pressed body')])
for key,h in dict(red='cf412e',cloth='ede6cc',resin='303734',steel='878a80',paint='c18b3b',blue='415e61',light='fff4c4').items():
    m=mats[key]=mats['iron'].copy()
    m.name=key
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=[(v/255)**2.2 for v in bytes.fromhex(h)]+[1]
    bs.inputs['Metallic'].default_value=.49 if key=='steel' else .04
    bs.inputs['Roughness'].default_value=.62 if key=='steel' else .84

def tube(k,points,r,n=9):
    layers=[]
    for i,p in enumerate(points):
        tangent=V(points[min(i+1,len(points)-1)])-V(points[max(i-1,0)])
        mat=tangent.to_track_quat('Z','Y').to_matrix()
        layers.append([V(p)+mat@V((r*cos(tau*j/n),r*sin(tau*j/n),0)) for j in range(n)])
    loft(k,layers)
def ring(k,x,y,z,w,d,r):
    tube(k,[(x+w*cos(tau*i/48),y+d*sin(tau*i/48),z) for i in range(49)],r)
def barrel(k,profile,n=24):
    loft(k,[[(r*cos(tau*j/n),r*sin(tau*j/n),h) for j in range(n)] for h,r in profile])

# The probe shaft runs along Blender +Y, local -Z in Godot.
for s in [-1,1]:
    ring('resin',s*.095,0,0,.135,.173,.024)
    rod('steel',(s*.09,0,0),(0,0,.044),.019)
box('paint',0,0,.039,.096,.11,.053)
save('Coil',.004)
rod('steel',(0,-.5,0),(0,.5,0),.016)
rod('resin',(0,-.5,0),(0,.051,0),.024)
for y in [-.45,-.08,.06,.42]:
    rod('paint',(0,y,0),(0,y+.024,0),.029)
tube('rubber',[(.026*cos(i*.37),-.44+i*.009,.026*sin(i*.37)) for i in range(104)],.005)
save('Stem',.002)
rod('rubber',(0,-.04,.061),(0,.061,-.085),.028)
box('enamel',0,.103,.071,.165,.099,.094,-.28)
box('pane',0,.079,.12,.113,.053,.009,-.28)
for i in [-1,0,1]:box('paint',i*.039,.043,.096,.019,.012,.01)
rod('steel',(0,-.04,.053),(0,-.2,.09),.014)
tube('resin',[(.079*cos(i*pi/20),-.2,.152-.067*sin(i*pi/20)) for i in range(21)],.024)
save('Grip',.006)
barrel('steel',[(-.156,.04),(-.116,.056),(.086,.024),(.118,.031)])
for i in range(4):
    frame(yaw=i*pi/2)
    tube('steel',[(.023,0,-.102),(.092,0,-.154),(.147,0,-.132),(.18,0,-.068),(.161,0,.013)],.024)
    rod('iron',(.16,0,.012),(.136,0,.044),.025,.007)
frame()
tube('paint',[(.048*cos(i*tau/32),0,.146+.05*sin(i*tau/32)) for i in range(33)],.014)
save('Grapple',.003)
for kind in ['red','cloth']:
    for v in range(2):
        rod('wood',(0,0,-.06),(.053*v,0,1.21),.02,.014)
        for z in [.887,1.15]:rod('steel',(.05*v,0,z),(.05*v,0,z+.035),.025)
        for i in range(16):
            def point(t,s):
                return (.05*v+.48*t,.044*sin(t*9+s*.61+v)*t,.88+.304*s-.07*t*t+.029*sin(7*t+v)*t)
            piece(kind,[point(i/16,0),point((i+1)/16,0),point((i+1)/16,1),point(i/16,1)],[(0,1,2,3)])
        save(kind+str(v))
# Fictional industrial debris, each with a distinct outline.
for v,k in enumerate(['enamel','blue','oxide']):
    frame((0,0,[.01,.05,.22][v]))
    if v==2:rot=Euler((0,-.87,0)).to_matrix()
    h=[.31,.55,.88][v];r=[.46,.32,.231][v]
    barrel(k,[(-.13,r*.68),(.07,r),(.63*h,r),(.96*h,.78*r),(h,.59*r)],8+v*3)
    for z,b in [(.09,1.02),(.67*h,.97)]:
        barrel('iron',[(z,b*r),(z+.026,b*r)])
    ring('steel',0,0,h,.52*r,.52*r,.013)
    for i in range(6):
        a=tau*i/6
        rod('rim',(r*cos(a),r*sin(a),.11),(.77*r*cos(a),.77*r*sin(a),h*.95),.02)
    box('iron',0,0,h+.025,.196,.078,.049)
    save('Relic'+str(v),.009)
barrel('resin',[(-.113,.036),(-.09,.043),(.043,.043),(.097,.068),(.139,.068)])
for z in [-.09,-.07,-.05,-.03,.024,.052,.11,.13]:
    r=.046 if z<.1 else .071
    barrel('paint' if z in [.052,.13] else 'rubber',[(z,r),(z+.01,r)])
barrel('light',[(.14,.059),(.145,.055)])
box('paint',0,.043,.011,.029,.013,.028)
save('Torch',.003)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('level_pipeline/field_kit.blend'))
bpy.ops.export_scene.gltf(filepath=os.path.abspath('station_sapper/FieldKit.glb'),export_apply=True)
scene=bpy.context.scene
for i,o in enumerate(list(scene.objects)):
    o.location=((i%4-1.5)*1.6,(i//4-1.5)*1.8,0)
bpy.ops.object.camera_add()
cam=scene.camera=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=9
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='MATERIAL'
for m in mats.values():m.diffuse_color=m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value
scene.display.shading.show_cavity=True
scene.render.resolution_x=1200
scene.render.resolution_y=1000
for i,p in enumerate([(2,-12,9),(-6,13,7)]):
    cam.location=p
    cam.rotation_euler=(-V(p)).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=os.path.abspath('level_pipeline/dusk/studio%d.png'%i)
    bpy.ops.render.render(write_still=True)
