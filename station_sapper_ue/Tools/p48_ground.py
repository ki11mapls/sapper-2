"""Valley-only ground. Generate T_RoadChannels from routes before running with editor rendering."""
import unreal as u
import json
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
assert (root/'Station.uproject').is_file()
folder='/Game/Environment/ValleyArt/Ground'
a=u.EditorAssetLibrary
tools=u.AssetToolsHelpers.get_asset_tools()
lib=u.MaterialEditingLibrary
table=json.loads((root/'Content/Data/assets.json').read_text())
def create(name,cls,factory):
    path=folder+'/'+name
    return a.load_asset(path) if a.does_asset_exist(path) else tools.create_asset(name,folder,cls,factory())
roads=folder+'/T_RoadChannels'
if not a.does_asset_exist(roads):
    task=u.AssetImportTask()
    task.filename=str(root/'Art/Parallel48/T_RoadChannels.png')
    task.automated=True
    task.destination_path=folder
    task.save=True
    tools.import_asset_tasks([task])
r=a.load_asset(roads)
r.set_editor_property('srgb',False)
r.set_editor_property('compression_settings',u.TextureCompressionSettings.TC_MASKS)
assert a.save_loaded_asset(r,False)
soil='/Game/Fab/Megascans/Surfaces/Soil_pjut20/High/pjut20_tier_1/Textures/T_pjut20_4K_'
mat=create('M_November',u.Material,u.MaterialFactoryNew)
lib.delete_all_material_expressions(mat)
def expr(cls,x,y,**props):
    obj=lib.create_material_expression(mat,cls,x,y)
    for k,v in props.items():obj.set_editor_property(k,v)
    return obj
def scalar(name,v,y):
    return expr(u.MaterialExpressionScalarParameter,-1480,y,parameter_name=name,default_value=v)
def custom(pins,body,kind,x,y):
    ps=[]
    for key in pins:
        p=u.CustomInput();p.set_editor_property('input_name',key);ps.append(p)
    n=expr(u.MaterialExpressionCustom,x,y,inputs=ps,output_type=kind,code=body)
    for key,p in pins.items():assert lib.connect_material_expressions(p,'',n,key),key
    return n
def output(n,prop):
    assert lib.connect_material_property(n,'',getattr(u.MaterialProperty,'MP_'+prop))
def mask(n,y,rgba):
    m=expr(u.MaterialExpressionComponentMask,-250,y,**dict(zip('rgba',rgba)))
    assert lib.connect_material_expressions(n,'',m,'')
    return m
params={'Pos':expr(u.MaterialExpressionWorldPosition,-1850,-1440),
 'Eye':expr(u.MaterialExpressionCameraPositionWS,-1850,-1200),
 'ViewDir':expr(u.MaterialExpressionCameraVectorWS,-1850,-1000)}
for i,name in enumerate('Grass Dirt Mud Gravel Moss Concrete'.split()):
    params['W'+str(i)]=expr(u.MaterialExpressionLandscapeLayerSample,-1720,-700+190*i,parameter_name=name,preview_weight=float(i==0))
tex={'RoadMap':r,'Loam':a.load_asset(soil+'B'),'Elev':a.load_asset(soil+'H'),'Bumps':a.load_asset(soil+'N'),'Pack':a.load_asset(soil+'ORM')}
for key,s in [('Field','grass_BaseColor'),('Chaff','floor_BaseColor'),('Shingle','road_Albedo'),('Slab','slate_BaseColor')]:
    tex[key]=a.load_asset(table['Ground/'+s]['Texture2D'][0])
for i,(k,t) in enumerate(tex.items()):
    assert t,k
    u.log('P48 tex '+k+' srgb='+str(t.get_editor_property('srgb'))+' '+str(t.get_editor_property('compression_settings')))
    props=dict(texture=t,parameter_name=k)
    if k=='Bumps':props['sampler_type']=u.MaterialSamplerType.SAMPLERTYPE_NORMAL
    elif k=='Elev':props['sampler_type']=u.MaterialSamplerType.SAMPLERTYPE_ALPHA
    elif not t.get_editor_property('srgb'):props['sampler_type']=u.MaterialSamplerType.SAMPLERTYPE_MASKS if 'MASK' in str(t.get_editor_property('compression_settings')) else u.MaterialSamplerType.SAMPLERTYPE_LINEAR_COLOR
    params[k]=expr(u.MaterialExpressionTextureObjectParameter,-2100,550+300*i,**props)
for i,(name,value) in enumerate(dict(Metres=2.1,Wetness=.72,Relief=.76,ParallaxCm=1.65,Brightness=1.12,Chroma=.86).items()):
    params[name]=scalar(name,value,490+i*190)
params['Earth']=expr(u.MaterialExpressionVectorParameter,-1460,1760,parameter_name='ClayTint',default_value=u.LinearColor(1.07,.90,.76,1))
shared="""
float2 xy=Pos.xy;
float2 uv=xy/max(50.,100.*Metres);
float3 track=Texture2DSample(RoadMap,RoadMapSampler,xy/float2(14000.,20000.)).rgb;
float rut=track.g;
float blotch=Texture2DSample(Elev,ElevSampler,xy/315.).r;
float wet=smoothstep(.32,.94,track.b*Wetness+blotch*.32);
float2 dx=ddx(uv),dy=ddy(uv);
float depth=ParallaxCm*saturate(1.-smoothstep(5300.,7200.,length(Pos-Eye)))*saturate(track.r+W2+W3*.46);
if(depth>.02){
    float2 offset=ViewDir.xy/max(.48,abs(ViewDir.z))*depth/(Metres*100.);
    float ray=1.;
    float2 q=uv+offset*.44;
    [unroll] for(int j=0;j<6;j++){
        float l=Texture2DSampleGrad(Elev,ElevSampler,q,dx,dy).r;
        float s=saturate(6.*(ray-l));
        q-=offset*s/6.;
        ray-=s/6.;
    }
    uv=lerp(q,uv,wet);
}
"""
body=shared+"""
float3 earth=Texture2DSampleGrad(Loam,LoamSampler,uv,dx,dy).rgb*Earth.rgb;
float3 pack=Texture2DSampleGrad(Pack,PackSampler,uv,dx,dy).rgb;
float h=Texture2DSampleGrad(Elev,ElevSampler,uv,dx,dy).r;
float macro=Texture2DSample(Loam,LoamSampler,xy/1633.).g;
float fine=Texture2DSample(Chaff,ChaffSampler,xy/122.).g;
float sh=saturate(.31+macro*2.7+fine*.52);
float3 field=Texture2DSample(Field,FieldSampler,xy/129.).rgb*float3(1.19,1.02,.76);
float3 litter=Texture2DSample(Chaff,ChaffSampler,xy/208.).rgb*float3(.88,.81,.76);
float3 gravel=Texture2DSample(Shingle,ShingleSampler,xy/186.).rgb;
float3 cement=Texture2DSample(Slab,SlabSampler,xy/275.).rgb;
float slope=1.-abs(normalize(cross(ddx(Pos),ddy(Pos))).z);
float cut=smoothstep(.07,.38,slope);
float3 meadow=lerp(litter,field,sh);
float3 road=lerp(earth*float3(.76,.71,.67),gravel*.83,.09+fine*.47);
float3 under=meadow*W0+road*W1+earth*.57*W2+lerp(gravel,earth,.61)*W3+field*float3(.68,.81,.58)*W4+cement*W5;
float w=W0+W1+W2+W3+W4+W5;
under=lerp(meadow,under/max(.001,w),saturate(w*8.));
float3 base=lerp(under,earth*float3(1.38,1.03,.86),cut*.73);
float edge=smoothstep(.08,.93,track.r+(h-.48)*.35);
base=lerp(base,road,edge*.84);
base*=.78+.39*sh;
base*=lerp(1.,.43+.58*h,rut);
base=lerp(base,float3(.071,.061,.048),wet*.46);
float gray=dot(base,float3(.28,.6,.12));
float damp=saturate((.27*edge+rut*.62+W2*.9+.17*(1.-smoothstep(200.,1200.,Pos.z)))*Wetness);
float rough=lerp(lerp(.9,.53+.26*pack.g,edge)-damp*.38,.195,wet);
return float4(max(.008,lerp(gray.xxx,base,Chroma)*Brightness),saturate(rough));
"""
# Component masking keeps color and roughness in one material expression.
bumps=params.pop('Bumps')
n=custom(params,body,u.CustomMaterialOutputType.CMOT_FLOAT4,-770,-640)
output(mask(n,-550,[True,True,True,False]),'BASE_COLOR')
output(mask(n,-290,[False,False,False,True]),'ROUGHNESS')
other={k:params[k] for k in ('Pos','Eye','ViewDir','W2','W3','Metres','Wetness','RoadMap','Elev','ParallaxCm','Relief','Pack')}
other['Bumps']=bumps
normal=custom(other,shared+"""
float2 slope=Texture2DSampleGrad(Bumps,BumpsSampler,uv,dx,dy).rg*2.-1.;
float ao=Texture2DSampleGrad(Pack,PackSampler,uv,dx,dy).r;
float3 normal=normalize(float3(slope*Relief*(.56+.51*track.r)*(1.-wet),1.));
return float4(normal,lerp(1.,ao,.68));
""",u.CustomMaterialOutputType.CMOT_FLOAT4,-740,815)
output(mask(normal,862,[True,True,True,False]),'NORMAL')
output(mask(normal,1100,[False,False,False,True]),'AMBIENT_OCCLUSION')
lib.recompile_material(mat)
assert a.save_loaded_asset(mat,False)
mi=create('MI_ValleyNovember',u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew)
lib.set_material_instance_parent(mi,mat)
lib.update_material_instance(mi)
assert a.save_loaded_asset(mi,False)
u.log('P48 master authored')
