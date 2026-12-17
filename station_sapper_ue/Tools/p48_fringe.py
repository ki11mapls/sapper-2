"""Blender background. Keep only the timber/trees of the original mixed forest.
Also create utility spans between existing supports, using their exported transforms."""
from pathlib import Path
import bpy,bmesh,json,sys
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'Tools'))
import prototype_props as p
bpy.ops.import_scene.gltf(filepath=str(root/'Art/Parallel48/Source/Background1.glb'))
ob,=[v for v in bpy.context.scene.objects if v.type=='MESH']
slots=[m.name for m in ob.data.materials]
print('P48 slots',slots)
assert {'dark','ash','stone'}<=set(slots)
bm=bmesh.new()
bm.from_mesh(ob.data)
remove=[v for v in bm.faces if slots[v.material_index] in ('dark','ash','stone','lichen2')]
print('P48 removed rock faces',len(remove))
assert len(remove)>10000
bmesh.ops.delete(bm,geom=remove,context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.to_mesh(ob.data)
bm.free()
bpy.context.view_layer.objects.active=ob
bpy.ops.object.material_slot_remove_unused()
for m in ob.data.materials:m.name='P48_Belt_'+m.name
ob.name=ob.data.name='ForestBelt'
bpy.ops.object.select_all(action='DESELECT')
ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(p.out/'ForestBelt.glb'),export_format='GLB',use_selection=True,export_yup=True,export_animations=False)
p.start()
wire=p.paint('Cable','262422',.65,.32)
posts=json.loads((root/'Content/Data/world.json').read_text())['instances']['Batch18']
def anchor(i,side):
    pos,x,y,z=posts[i]
    point=Vector(pos)+Vector(y)*side*78+Vector(z)*623
    return Vector((point.y,point.x,point.z))
for i,j in [(5,6),(6,1),(4,0)]:
    for side in (-1,1):
        a,b=anchor(i,side),anchor(j,side)
        pt=a
        for n in range(1,21):
            t=n/20
            q=a.lerp(b,t)-Vector((0,0,(b-a).length*.14*t*(1-t)))
            p.rod(wire,pt,q,1.02,6)
            pt=q
p.end('WireSpans',(0,0,0))
# Under-eave collection of folded steel, patched gutters and drip pipes, in local cm.
p.start()
zinc=p.paint('Zinc','626D69',.55,.47)
oxide=p.paint('Oxide','864D32',.67,.31)
stain=p.paint('Faded','565444')
for x in [-553,552]:
    p.rod(zinc,(x,-3,31),(x,-3,289),5.4,16)
    p.rod(zinc,(x,-3,289),(x,-14,315),5.5,16)
    p.rod(zinc,(x,-3,31),(x,-19,16),5.5,16)
    for z in [37,93,169,244,286]:
        p.disc(oxide,x,-3,z,5.96,2,16)
        p.prism(zinc,(x,3,z),(7,12,2))
    for j in range(31):
        p.prism(stain,(x+p.R(-27,27),p.R(-18,-5),p.R(1,3)),(p.R(2,7),p.R(2,6),p.R(1,4)),p.R(-.3,.3))
p.rod(zinc,(-576,-14,315),(576,-14,315),6.2,16)
for x in range(-564,575,68):
    p.rod(oxide,(x,-14,315),(x+3.5,-14,315),6.75,16)
p.end('Gutter',(3,5,0))
bpy.ops.wm.save_as_mainfile(filepath=str(p.out/'Fringe.blend'),compress=True)
