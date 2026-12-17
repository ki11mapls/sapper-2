"""Studio turntable for the Valley equipment already on disk. Run with blender -b."""
import bpy, math, mathutils
from mathutils import Vector
from pathlib import Path
src=Path(__file__).resolve().parents[1]/'Saved'
out=src/'Parallel48/UIStudio'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
S.render.engine='CYCLES'
S.cycles.samples=22
S.cycles.max_bounces=4
S.cycles.use_denoising=True
S.render.resolution_x=576
S.render.resolution_y=416
S.render.resolution_percentage=100
S.render.film_transparent=True
S.render.image_settings.file_format='PNG'
S.render.image_settings.color_mode='RGBA'
S.view_settings.view_transform='AgX'
S.view_settings.look='AgX - Medium High Contrast'
S.world=bpy.data.worlds.new('Tent')
S.world.color=(.52,.55,.57)
bpy.ops.object.camera_add(location=(3,-6,4.6))
cam=S.camera=bpy.context.object
cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO'
for v,c,p,w in [((-3,-3,4),(1,.89,.73),394,3),((2,2,2.4),(.77,.86,1),515,2.4),((1,-3,1),(.95,.90,.86),154,3)]:
    bpy.ops.object.light_add(type='AREA',location=v)
    ob=bpy.context.object
    ob.data.color=c
    ob.data.shape='DISK'
    ob.data.energy=p
    ob.data.size=w
    ob.rotation_euler=(-Vector(v)).to_track_quat('-Z','Y').to_euler()
def mesh(name,offset=(0,0,0),rot=(0,0,0),size=1.):
    bpy.ops.import_scene.gltf(filepath=str(src/('Finale' if name=='Mirror' else 'Scene')/(name+'.glb')))
    for ob in bpy.context.selected_objects:
        if ob.type=='MESH':
            ob.parent=None
            ob.animation_data_clear()
            ob.rotation_mode='XYZ'
            ob.rotation_euler=tuple(math.radians(x) for x in rot)
            ob.scale=(size,)*3
            ob.location=offset
            for mat in ob.data.materials:
                if mat and mat.use_nodes:
                    for n in mat.node_tree.nodes:
                        if n.type=='BSDF_PRINCIPLED':
                            n.inputs['Roughness'].default_value=min(.63,n.inputs['Roughness'].default_value)
                            if mat.name.lower().startswith(('steel','iron','rim','metal')):n.inputs['Metallic'].default_value=.82
def render(name):
    bpy.context.view_layer.update()
    world=[ob for ob in S.objects if ob.type=='MESH']
    inv=cam.rotation_euler.to_matrix().transposed()
    pts=[inv @ (ob.matrix_world @ v.co) for ob in world for v in ob.data.vertices]
    low,high=[Vector([op(p[i] for p in pts) for i in range(3)]) for op in (min,max)]
    ctr=inv.transposed()@((high+low)*.5)
    span=max(high.x-low.x,(high.y-low.y)*576/416)*1.045
    for ob in world:
        ob.location=(ob.location-ctr)/span
        ob.scale/=span
    cam.data.ortho_scale=1
    S.render.filepath=str(out/('View_'+name+'.png'))
    bpy.ops.render.render(write_still=True)
    for ob in world:bpy.data.objects.remove(ob,do_unlink=True)
mesh('KitCoil',(-.49,-.26,-.246),(0,-5,25))
mesh('KitStem',(0,0,.005),(26,0,-62),1.21)
mesh('KitGrip',(.48,.26,.33),(12,-32,23),1.6)
render("Coil")
for name,prop,rot in [('Flag','Kitcloth1',(4,-27,24)),('Ochre','Kitred1',(4,-27,24)),('Rope','KitGrapple',(0,-34,22)),('Receiver','Orion',(0,0,-12)),('Torch','KitTorch',(6,51,18)),('Glass','Mirror',(0,38,-6))]:
    mesh(prop,rot=rot)
    render(name)
