"""Reuse the ForestLookout nature kit, retaining the metric marsh's physical layout."""
from pathlib import Path
import bpy,sys,math,random,json,shutil,hashlib
from mathutils import Vector,Matrix
ROOT=Path(__file__).resolve().parents[1]
sys.path[:0]=[str(ROOT/'tools/lookout_kit'),str(ROOT/'tools')]
from nature_library import pine,spruce,stone,trunk,twig
from modular_helpers import Geo
from blender_mesh_utils import cylinder
SRC=ROOT/'experiments/metric_marsh'
OUT=ROOT/'experiments/metric_marsh_v02';OUT.mkdir(exist_ok=True)
RENDERS=OUT/'renders';RENDERS.mkdir(exist_ok=True)
(OUT/'.gdignore').touch()
for file in ['scene_spec.json','camera.json']:shutil.copy2(SRC/file,OUT/file)
bpy.ops.wm.open_mainfile(filepath=str(SRC/'marsh_metric.blend'))
scene=bpy.context.scene;bpy.context.preferences.filepaths.file_preview_type='NONE'
forest=bpy.data.objects['10_Forest']
# Replace the rejected vegetation; preserve reeds and original world-space trunk sites.
remove=[o for o in forest.children if not (o.name.startswith('Marsh reed') or o.name.startswith('Cattail head'))]
for ob in remove:bpy.data.objects.remove(ob,do_unlink=True)
for ob in list(scene.objects):
    if ob.name.startswith('Scattered stone'):bpy.data.objects.remove(ob,do_unlink=True)
M=bpy.data.materials
slots=[M[n] for n in ['Timber','BarkScar','Pine','PineTip','Leaf','Pine','PineTip','Bark','Leaf','LeafOchre','Stone']]
rng=random.Random(57123)
def ground(x,y):
    coast=-7.1+.7*math.sin(y*.23)+.035*y;bank=x-coast
    if bank<-.55:return -.35
    if bank<.35:return -.35+(bank+.55)/.90*.35
    return .015*math.sin(x*2.7)*math.sin(y*3.1)+.012*math.sin(y*.9)
def put(name,geo,x,y,z,yaw=0):
    mesh=geo.mesh(name,slots)
    mesh.transform(Matrix.Rotation(yaw,4,'Z'))
    ob=bpy.data.objects.new(name,mesh);scene.collection.objects.link(ob)
    ob.location=(x,y,z);ob.parent=forest
    ob['source_workflow']='ForestLookout nature_library.py: connected trunk, branches, foliage masses'
    for face in mesh.polygons:face.use_smooth=True
    return ob
trees=[]
def birch(height,width,seed):
    # Keep the kit's connected branching, but use actual folded leaf shapes;
    # its broad aspen placeholder masses are too coarse at this camera distance.
    r=random.Random(seed);g=Geo();stem=trunk(g,height,height*.017,(.22,-.14),seed,7)
    for j in range(18):
        t=.35+j*.034;p=stem(t);a=j*2.399+seed
        d=Vector((math.cos(a),math.sin(a),0));side=Vector((-d.y,d.x,0))
        L=width*.5*(.5+.5*math.sin(j*math.pi/20))*r.uniform(.8,1.15)
        end=p+d*L+Vector((0,0,.32*L))
        twig(g,[p,p+d*L*.6+Vector((0,0,.28*L)),end],.036*(1-t*.65),7,8)
        for k in range(7):
            f=.27+k*.105;q=p.lerp(end,f)
            for sign in (-1,1):
                tip=q+d*.24+side*sign*r.uniform(.22,.50)+Vector((0,0,r.uniform(-.25,.12)))
                twig(g,[q,tip],.007,1,5)
                for n in range(9):
                    centre=q.lerp(tip,(n+1)/10)+Vector((r.uniform(-.07,.07),r.uniform(-.07,.07),r.uniform(-.05,.05)))
                    axis=(tip-q).normalized()*r.uniform(.035,.062)
                    cross=side*r.uniform(.022,.042);fold=centre+Vector((0,0,.009))
                    g.add([centre-axis,centre+cross,centre+axis,centre-cross,fold],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],9 if r.random()<.65 else 8)
    # Broad irregular dark bark markings wrap the pale trunk.
    for j in range(18):
        p=stem(.05+j*.047);g.cylinder(p,height*.017*(1-j*.047)*1.015,.025,1,12,radius_top=height*.017*(1-j*.047))
    return g
birches=[(-7.2,-4.5,8.2),(-6.5,.1,8.8),(-5.8,8.2,8.5),(-.2,9.8,7.6),(7.2,8.,8.),(10.,-4.,9.)]
conifers=[(-11,9,8),(-9,11,10),(-6,12,9),(-2,12,10),(3,12,9),(8,11,10),(11,7,10),(12,2,9),(11,-5,10),(10,-10,10)]
for i,(x,y,h) in enumerate(birches+conifers):
    z=ground(x,y)
    if i<6:
        geo=birch(h,2.7+(i%3)*.25,83+i*13);kind='Birch with folded leaves'
    elif i%3==0:
        geo=pine(h,3.5,17+i*13,'open');kind='Mature open pine'
    else:
        geo=spruce(h,3.4+(i%2)*.4,71+i*13);kind='Dense spruce'
    ob=put('%s %02d'%(kind,i+1),geo,x,y,z-.08,rng.random()*math.tau)
    ob['nature_kit']=True
    # The collision uses the same grounded trunk location, not the entire canopy.
    cylinder('Tree trunk collider %02d'%i,(x,y,z),(x,y,z+1.8),.14 if i<6 else .20,M['Bark'] if i<6 else M['Timber'],forest,12,collision=True)
    trees.append({'name':ob.name,'position':[x,y,z],'height':h,'faces':len(ob.data.polygons)})
# Natural clustered rocks, partly buried, away from the circulation corridor.
for i,(x,y) in enumerate([(-6.1,-4.8),(-5.5,-1.5),(-5.4,1.6),(6.9,-4.8),(8.6,2.1),(-.2,9),(7.4,8)]):
    for j in range(3):
        xx=x+rng.uniform(-.6,.6);yy=y+rng.uniform(-.5,.5);s=rng.uniform(.18,.48)
        put('Granite cluster %02d %d'%(i,j),stone((s*1.5,s,s*.7),97+i*13+j),xx,yy,ground(xx,yy)-s*.12,rng.random()*math.tau)
# Ground cover is grouped and kept outside the walkable centre and building/truck.
grass=Geo()
for i in range(480):
    x,y=rng.uniform(-6.3,10),rng.uniform(-10,11)
    if (-7<x<-.9 and 2.2<y<7) or (2<x<6.6 and 1.5<y<9):continue
    if -3.1<x<2.4 and -10<y<3:continue
    z=ground(x,y)
    for j in range(5):
        a=rng.random()*math.tau;h=rng.uniform(.12,.36);w=.018;p=Vector((x+rng.uniform(-.10,.10),y+rng.uniform(-.10,.10),z))
        d=Vector((math.cos(a)*w,math.sin(a)*w,0));tip=p+Vector((rng.uniform(-.08,.08),rng.uniform(-.08,.08),h))
        grass.add([p-d,p+d,tip],[(0,1,2)],8 if i%3 else 9)
put('Grouped meadow groundcover',grass,0,0,0)
# Improve material scale in the modelling preview. Shapes remain real meshes;
# the colour export keeps the original base palette, and the drawn layer carries texture.
for name,scale,strength in [('Concrete',7,.18),('RoofSteel',28,.08),('Timber',12,.12),('Olive',14,.08),('Mud',35,.23),('Earth',28,.18),('Stone',15,.15),('Bark',9,.15)]:
    mat=M[name];nodes=mat.node_tree.nodes;links=mat.node_tree.links
    shader=nodes.get('Principled BSDF');noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=scale;noise.inputs['Detail'].default_value=3
    bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=strength;bump.inputs['Distance'].default_value=.035
    links.new(noise.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],shader.inputs['Normal'])
camera=scene.camera;original=camera.matrix_world.copy()
scene.cycles.samples=48
scene.render.resolution_percentage=100
scene.render.filepath=str(RENDERS/'01_perspective.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.render.render(write_still=True)
camera.location=(20,-12,13);camera.rotation_euler=(Vector((0,2,1))-camera.location).to_track_quat('-Z','Y').to_euler()
scene.render.resolution_percentage=75;scene.render.filepath=str(RENDERS/'02_inspection.png');bpy.ops.render.render(write_still=True)
camera.matrix_world=original;scene.render.resolution_percentage=100
scene.render.filepath=str(RENDERS/'01_perspective.png')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'marsh_metric.blend'))
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'environment.glb'),export_format='GLB',use_selection=True,export_apply=True,export_extras=True,export_cameras=False,export_lights=False)
report={'source_project':'ForestLookout','source_workflow':json.loads((ROOT/'tools/lookout_kit/source.json').read_text()),'trees':trees,'tree_count':len(trees),'collision_meshes':sum(bool(o.get('collision')) for o in scene.objects if o.type=='MESH'),'mesh_count':sum(o.type=='MESH' for o in scene.objects),'geometry_fitted_to_image':False,'previous_scene_unchanged':True}
(OUT/'build_report.json').write_text(json.dumps(report,indent=2)+'\n')
print('LOOKOUT_MARSH_READY '+str(OUT))
