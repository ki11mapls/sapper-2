"""Build the watershed master and its level instance using the live vertex masks."""
import unreal as u
from pathlib import Path
import json

root = Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
files = json.loads((root/"Content/Data/assets.json").read_text())
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
assert level.load_level("/Game/Station/Valley")
actors=u.get_editor_subsystem(u.EditorActorSubsystem).get_all_level_actors()
assert not any(isinstance(a,u.Landscape) for a in actors), "Preserving native Valley"
for actor in actors:
    if isinstance(actor,u.StaticMeshActor) and actor.get_actor_label() in files and not actor.get_actor_label().startswith("Collision"):
        actor.modify()
        actor.set_actor_enable_collision(False)
        actor.static_mesh_component.set_collision_profile_name("NoCollision")
assert level.save_current_level()
assets = u.EditorAssetLibrary
tools = u.AssetToolsHelpers.get_asset_tools()
lib = u.MaterialEditingLibrary
dest = "/Game/Station/Ground"
def make(name, cls, factory):
    path = dest+"/"+name
    return assets.load_asset(path) if assets.does_asset_exist(path) else tools.create_asset(name,dest,cls,factory())

mat = make("M_Watershed",u.Material,u.MaterialFactoryNew)
lib.delete_all_material_expressions(mat)
def expr(cls,x,y):
    return lib.create_material_expression(mat,cls,x,y)
code = expr(u.MaterialExpressionCustom,-600,-200)
sources = {"Loc":expr(u.MaterialExpressionWorldPosition,-1200,-660),
           "MaskRGB":expr(u.MaterialExpressionVertexColor,-1200,-490),
           "Slope":expr(u.MaterialExpressionVertexNormalWS,-1200,-280)}
for i,name in enumerate(["grass_BaseColor","floor_BaseColor","slate_BaseColor","path_BaseColor","road_Albedo"]):
    tex = expr(u.MaterialExpressionTextureObjectParameter,-1200,i*280)
    tex.set_editor_property("parameter_name",name)
    tex.set_editor_property("texture",assets.load_asset(files["Ground/"+name]["Texture2D"][0]))
    sources["Layer"+str(i)]=tex
inputs=[]
for name in sources:
    pin=u.CustomInput()
    pin.set_editor_property("input_name",name)
    inputs.append(pin)
code.set_editor_property("inputs",inputs)
code.set_editor_property("output_type",u.CustomMaterialOutputType.CMOT_FLOAT3)
code.set_editor_property("code","""
float2 p=float2(Loc.y,-Loc.x)*.01;
float2 uv=p/float2(2,4);
uv.y=abs(frac(uv.y*.5)*2-1);
float3 grass=Texture2DSample(Layer0,Layer0Sampler,p/.89).rgb;
float3 soil=Texture2DSample(Layer1,Layer1Sampler,p/3).rgb;
float3 rock=Texture2DSample(Layer2,Layer2Sampler,p/2).rgb;
float3 trail=Texture2DSample(Layer3,Layer3Sampler,uv).rgb;
float3 gravel=Texture2DSample(Layer4,Layer4Sampler,p/2).rgb;
float variation=(soil.r-.18)*1.25+(Texture2DSample(Layer2,Layer2Sampler,p/14).r-.23);
float3 palette=pow(max(MaskRGB.rgb,0),1./2.2);
float ratio=palette.r/max(palette.g,.01);
float path=smoothstep(1.14,1.245,ratio)*smoothstep(.30,.43,palette.g);
float rut=1-smoothstep(.45,.56,palette.g);
float g=saturate(.23+.7*(1-smoothstep(1.045,1.135,ratio))+.18*variation);
float wet=1-smoothstep(-36,62,Loc.z+variation*29);
float3 base=lerp(soil,grass,g)*lerp(float3(.88,1,.94),float3(.54,.65,.59),wet);
float3 track=lerp(trail*float3(1,1.26,1.39),gravel,clamp(.46+.41*rut+.27*variation,.1,.97));
return lerp(lerp(base,rock,smoothstep(.14,.39,1-abs(Slope.z))),lerp(track,base,.18)*(1-rut*.22),smoothstep(.08,.94,path+variation*.33));
""")
for name,node in sources.items():
    assert lib.connect_material_expressions(node,"",code,name),name
assert lib.connect_material_property(code,"",u.MaterialProperty.MP_BASE_COLOR)
rough=expr(u.MaterialExpressionScalarParameter,-380,200)
rough.set_editor_property("parameter_name","Roughness")
rough.set_editor_property("default_value",.87)
lib.connect_material_property(rough,"",u.MaterialProperty.MP_ROUGHNESS)
assets.save_loaded_asset(mat,False)
mi=make("MI_Valley",u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew)
lib.set_material_instance_parent(mi,mat)
assets.save_loaded_asset(mi,False)
terrain=assets.load_asset(files["Terrain"]["StaticMesh"][0])
terrain.set_material(0,mi)
assets.save_loaded_asset(terrain,False)
u.log("GROUND_COMPLETE")
