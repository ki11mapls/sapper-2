"""World-scale painted finishes for opaque station meshes and the van."""
from pathlib import Path
import struct
import json
import unreal as u

root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
table=json.loads((root/"Content/Data/assets.json").read_text())
lib=u.MaterialEditingLibrary
assets=u.EditorAssetLibrary
dest="/Game/Station/Surfaces"
path=dest+"/M_Patina"
mat=assets.load_asset(path) if assets.does_asset_exist(path) else u.AssetToolsHelpers.get_asset_tools().create_asset("M_Patina",dest,u.Material,u.MaterialFactoryNew())
mat.set_editor_property("two_sided",True)
lib.delete_all_material_expressions(mat)
def expr(cls,x,y):
    return lib.create_material_expression(mat,cls,x,y)
def parameter(cls,name,y,default):
    e=expr(cls,-1200,y)
    e.set_editor_property("parameter_name",name)
    e.set_editor_property("default_value",default)
    return e
node=expr(u.MaterialExpressionCustom,-600,-100)
inputs={"Loc":expr(u.MaterialExpressionWorldPosition,-1200,-560),
        "Slope":expr(u.MaterialExpressionVertexNormalWS,-1200,-400),
        "Paint":parameter(u.MaterialExpressionVectorParameter,"Paint",-230,u.LinearColor(.3,.3,.3,1)),
        "Wear":parameter(u.MaterialExpressionScalarParameter,"Wear",10,.45)}
for name,key,y in [("Mineral","slate",230),("Grain","floor",470)]:
    sample=expr(u.MaterialExpressionTextureObject,-1200,y)
    sample.set_editor_property("texture",assets.load_asset(table["Ground/"+key+"_BaseColor"]["Texture2D"][0]))
    inputs[name]=sample
pins=[]
for name in inputs:
    pin=u.CustomInput()
    pin.set_editor_property("input_name",name)
    pins.append(pin)
node.set_editor_property("inputs",pins)
node.set_editor_property("output_type",u.CustomMaterialOutputType.CMOT_FLOAT3)
node.set_editor_property("code","""
float3 p=Loc*.01;
float3 normal=abs(normalize(Slope));
float2 uv=normal.z>.65?p.xy:float2(normal.x>normal.y?p.y:p.x,p.z);
float2 wall=float2(uv.x,uv.y*.42);
float fine=Texture2DSample(Grain,GrainSampler,uv/2.5).r;
float mottling=Texture2DSample(Mineral,MineralSampler,uv/2).r;
float broad=Texture2DSample(Mineral,MineralSampler,wall/8).g;
float drip=Texture2DSample(Grain,GrainSampler,wall*float2(2.6,.6)).r;
float3 base=Paint.rgb*clamp(.8+.55*fine+.42*mottling+.36*broad,.73,1.43);
float chips=smoothstep(.35,.52,drip*.36+fine*.55+mottling*.65+broad*.33);
float3 oxide=float3(.155,.074,.042);
float3 rubbed=lerp(base,oxide,chips*Wear);
return rubbed*lerp(1.,.72+min(.28,max(0.,p.z-1.)*.22),Wear);
""")
for name,source in inputs.items():
    assert lib.connect_material_expressions(source,"",node,name)
lib.connect_material_property(node,"",u.MaterialProperty.MP_BASE_COLOR)
rough=parameter(u.MaterialExpressionScalarParameter,"Roughness",700,.85)
lib.connect_material_property(rough,"",u.MaterialProperty.MP_ROUGHNESS)
assets.save_loaded_asset(mat,False)
count=0
for key in ["Vehicles","Station","StationArt","Cutaway","Ruins","Terraces"]:
    with (root/"Saved/Scene"/(key+".glb")).open("rb") as stream:
        stream.seek(12)
        length,kind=struct.unpack("<II",stream.read(8))
        data=json.loads(stream.read(length))
    paths={p.split(".")[-1]:p for p in table[key]["MaterialInstanceConstant"]}
    for index,m in enumerate(data["materials"]):
        name=m.get("name",key+"_material_"+str(index))
        if name not in paths or name in ("glass","pane","lamp","signal","rubber","paper"):continue
        pbr=m["pbrMetallicRoughness"]
        if "baseColorTexture" in pbr:continue
        mi=assets.load_asset(paths[name])
        lib.set_material_instance_parent(mi,mat)
        lib.set_material_instance_vector_parameter_value(mi,"Paint",u.LinearColor(*pbr["baseColorFactor"]))
        lib.set_material_instance_scalar_parameter_value(mi,"Wear",.94 if key=="Vehicles" else .42)
        assets.save_loaded_asset(mi,False)
        count+=1
u.log("PATINA_COMPLETE "+str(count))
