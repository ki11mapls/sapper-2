"""UE 5.9. Only the player writes CustomDepth. Reveal occluded parts in the traversal camera."""
import unreal as u
from pathlib import Path
assert (Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))/'Station.uproject').is_file()
folder='/Game/Environment/ValleyArt/Finishes'
path=folder+'/M_ClearView'
a=u.EditorAssetLibrary
lib=u.MaterialEditingLibrary
def member(t,name):
    return next(getattr(t,k) for k in dir(t) if k.replace('_','').lower()==name.replace('_','').lower())
mat=a.load_asset(path) if a.does_asset_exist(path) else u.AssetToolsHelpers.get_asset_tools().create_asset('M_ClearView',folder,u.Material,u.MaterialFactoryNew())
assert mat
lib.delete_all_material_expressions(mat)
mat.set_editor_property('material_domain',u.MaterialDomain.MD_POST_PROCESS)
mat.set_editor_property('blendable_location',member(u.BlendableLocation,'BL_SCENE_COLOR_AFTER_TONEMAPPING'))
scene=u.SceneTextureId
inputs={'ScreenColor':member(scene,'PPI_POST_PROCESS_INPUT0'),'Foreground':member(scene,'PPI_SCENE_DEPTH'),'Body':member(scene,'PPI_CUSTOM_DEPTH')}
node=lib.create_material_expression(mat,u.MaterialExpressionCustom,-400,0)
pins=[]
for name in inputs:
    s=u.CustomInput();s.set_editor_property('input_name',name);pins.append(s)
node.set_editor_property('inputs',pins)
node.set_editor_property('output_type',u.CustomMaterialOutputType.CMOT_FLOAT3)
node.set_editor_property('code',"""
float3 base=ScreenColor.rgb;
// Ignore far/empty depth and the player's own surface.
float hidden=smoothstep(3.,16.,Body.r-Foreground.r)*step(1.,Body.r)*step(Body.r,7200.);
float3 flax=float3(.83,.69,.478);
return lerp(base,max(base,flax),hidden*.47);
""")
for i,(k,t) in enumerate(inputs.items()):
    sample=lib.create_material_expression(mat,u.MaterialExpressionSceneTexture,-870,-225+i*230)
    sample.set_editor_property('scene_texture_id',t)
    assert lib.connect_material_expressions(sample,'',node,k)
assert lib.connect_material_property(node,'',u.MaterialProperty.MP_EMISSIVE_COLOR)
lib.recompile_material(mat)
assert a.save_loaded_asset(mat,False)
u.log('P48 view saved')
