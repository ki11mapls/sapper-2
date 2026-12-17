"""Prepare the supplied van for Station without modifying the source FBX or its maps."""
from pathlib import Path
import bpy,shutil
root=Path(__file__).resolve().parents[1]
src=root/'Saved/Parallel48/Leha/van'
out=root/'Art/Parallel48/Cast/Bukhanka'
out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
p=next(src.glob('**/*.fbx'))
bpy.ops.import_scene.fbx(filepath=str(p), use_image_search=False)
o,=[o for o in bpy.context.scene.objects if o.type=='MESH']
o.name=o.data.name='Bukhanka'
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active=o
o.select_set(True)
o.data.materials.clear()
assert len(o.data.uv_layers)==1
# Mirrors are on the -X side. Centre the wheels on the existing track and preserve a 4.45 m body.
o.location=(0,0,1.203)
o.scale=(2.34,2.34,2.34)
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
count=len(o.data.polygons)
mod=o.modifiers.new('Vehicle LOD0','DECIMATE')
mod.decimate_type='COLLAPSE'
mod.ratio=.084
mod.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.shade_smooth_by_angle(angle=.94)
print('CAST VAN',count,len(o.data.polygons),o.dimensions,len(o.data.uv_layers),flush=True)
bpy.ops.export_scene.gltf(filepath=str(out/'Bukhanka.glb'),export_format='GLB',use_selection=True,
 export_animations=False, export_texcoords=True, export_materials='NONE',export_normals=True)
for k,s in [('BaseColor',''),('Normal','_normal'),('Metallic','_metallic'),('Roughness','_roughness')]:
 shutil.copyfile(p.with_name(p.stem+s+'.png'),out/('T_Bukhanka_'+k+'.png'))
