"""One-time material authoring. Existing editor assets are deliberately preserved."""
from pathlib import Path
import json
import unreal as u
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
table=json.loads((root/"Content/Data/assets.json").read_text())
lib=u.MaterialEditingLibrary
assets=u.EditorAssetLibrary
dest="/Game/Environment"
tools=u.AssetToolsHelpers.get_asset_tools()
def build():
    if assets.does_asset_exist(dest+"/MI_Valley_Landscape"):return
    mat=tools.create_asset("M_Landscape_Master",dest,u.Material,u.MaterialFactoryNew())
    def node(cls,x,y):
        return lib.create_material_expression(mat,cls,x,y)
    def param(cls,name,y,default):
        obj=node(cls,-1450,y)
        obj.set_editor_property("parameter_name",name)
        obj.set_editor_property("default_value",default)
        return obj
    values={"Loc":node(u.MaterialExpressionWorldPosition,-1450,-480)}
    rough={}
    expressions=[]
    for i,(name,tex,tiling,c,gloss) in enumerate([
        ("Grass","grass_BaseColor",110,(.94,1,.95),.89),
        ("Dirt","path_BaseColor",255,(.93,1.08,1.19),.86),
        ("Mud","floor_BaseColor",240,(.48,.46,.39),.53),
        ("Gravel","road_Albedo",185,(.94,.97,.99),.84),
        ("Moss","grass_BaseColor",74,(.52,.72,.48),.76),
        ("Concrete","slate_BaseColor",305,(.88,.89,.92),.82)]):
        y=i*980
        layer=node(u.MaterialExpressionLandscapeLayerSample,-1450,y)
        layer.set_editor_property("parameter_name",name)
        layer.set_editor_property("preview_weight",float(i==0))
        values["W"+str(i)]=rough["W"+str(i)]=layer
        t=node(u.MaterialExpressionTextureObjectParameter,-1450,y+140)
        t.set_editor_property("parameter_name",name+"_Albedo")
        t.set_editor_property("texture",assets.load_asset(table["Ground/"+tex]["Texture2D"][0]))
        values["Tex"+str(i)]=t
        values["Tint"+str(i)]=param(u.MaterialExpressionVectorParameter,name+"_Tint",y+470,u.LinearColor(*c,1))
        values["Size"+str(i)]=param(u.MaterialExpressionScalarParameter,name+"_Centimeters",y+690,tiling)
        rough["R"+str(i)]=param(u.MaterialExpressionScalarParameter,name+"_Roughness",y+820,gloss)
        expressions.append(f"W{i}*Tint{i}.rgb*Texture2DSample(Tex{i},Tex{i}Sampler,p/max(1.,Size{i})).rgb")
    def custom(inputs,body,kind,prop,y):
        m=node(u.MaterialExpressionCustom,-480,y)
        pins=[]
        for k in inputs:
            a=u.CustomInput()
            a.set_editor_property("input_name",k)
            pins.append(a)
        m.set_editor_property("inputs",pins)
        m.set_editor_property("output_type",kind)
        m.set_editor_property("code",body)
        for k,v in inputs.items():assert lib.connect_material_expressions(v,"",m,k),k
        assert lib.connect_material_property(m,"",prop)
    custom(values,"float2 p=float2(Loc.y,-Loc.x); float3 c="+"+".join(expressions)+"; float macro=Texture2DSample(Tex5,Tex5Sampler,p/1430).r; return c*clamp(.88+macro*.54,.83,1.23);",u.CustomMaterialOutputType.CMOT_FLOAT3,u.MaterialProperty.MP_BASE_COLOR,-580)
    custom(rough,"return saturate("+"+".join(f"W{i}*R{i}" for i in range(6))+");",u.CustomMaterialOutputType.CMOT_FLOAT1,u.MaterialProperty.MP_ROUGHNESS,1800)
    lib.recompile_material(mat)
    assert assets.save_loaded_asset(mat,False)
    mi=tools.create_asset("MI_Valley_Landscape",dest,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew())
    lib.set_material_instance_parent(mi,mat)
    assert assets.save_loaded_asset(mi,False)
build()
u.log("VALLEY material ready")
