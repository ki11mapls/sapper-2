"""Run with UnrealEditor-Cmd -run=pythonscript after the Blender build."""
import unreal as u
import json, math, wave, struct, random
from pathlib import Path
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
src=root/'Saved/Finale'
data=root/'Content/Data'
files=json.loads((data/'assets.json').read_text())
dest='/Game/Station/Finale'
lib=u.MaterialEditingLibrary
assets=u.EditorAssetLibrary
registry=u.AssetToolsHelpers.get_asset_tools()
def make(name,cls,factory):
    path=dest+'/'+name
    return assets.load_asset(path) if assets.does_asset_exist(path) else registry.create_asset(name,dest,cls,factory())
def save(obj):
    assert assets.save_loaded_asset(obj,False)
def material(name):
    global mat
    mat=make(name,u.Material,u.MaterialFactoryNew)
    lib.delete_all_material_expressions(mat)
    mat.set_editor_property('two_sided',True)
    return mat
def node(cls,x,y,**props):
    obj=lib.create_material_expression(mat,cls,x,y)
    for k,v in props.items():obj.set_editor_property(k,v)
    return obj
def prop(obj,k):
    assert lib.connect_material_property(obj,'',getattr(u.MaterialProperty,'MP_'+k))
def custom(code,pins,y,rgb=False):
    items=[]
    for key in pins:
        p=u.CustomInput();p.set_editor_property('input_name',key);items.append(p)
    n=node(u.MaterialExpressionCustom,-450,y,code=code,inputs=items,output_type=u.CustomMaterialOutputType.CMOT_FLOAT3 if rgb else u.CustomMaterialOutputType.CMOT_FLOAT1)
    for k,v in pins.items():assert lib.connect_material_expressions(v,'',n,k)
    return n
def scalar(k,y,d):
    return node(u.MaterialExpressionScalarParameter,-960,y,parameter_name=k,default_value=d)
def uv():return node(u.MaterialExpressionTextureCoordinate,-1000,-100)
grain=assets.load_asset(files['Ground/slate_BaseColor']['Texture2D'][0])
master=material('M_Workshop')
tex=node(u.MaterialExpressionTextureObject,-940,-510,texture=grain)
col=node(u.MaterialExpressionVectorParameter,-940,-320,parameter_name='Enamel',default_value=u.LinearColor(.3,.3,.3,1))
noise=custom("""float a=Texture2DSample(Stone, StoneSampler, UV*1.7).r;
float b=Texture2DSample(Stone, StoneSampler, UV*9.3).g;
float c=Texture2DSample(Stone, StoneSampler, UV*float2(5.,1.4)).r;
return saturate(.72*a+.63*b+.57*c);""",dict(Stone=tex,UV=uv()),-520)
prop(custom("""float edge=smoothstep(.35,.68,N)*Wear;
return lerp(Tint.rgb*clamp(.74+N,.73,1.35),float3(.19,.071,.036),edge);""",
            dict(Tint=col,N=noise,Wear=scalar('Age',130,.2)),-220,True),'BASE_COLOR')
prop(custom('return saturate(R+.36*(N-.28));',dict(N=noise,R=scalar('Finish',290,.55)),50),'ROUGHNESS')
prop(scalar('Metal',470,.14),'METALLIC')
prop(custom('return Tint.rgb*Power;',dict(Tint=col,Power=scalar('Light',630,0)),360,True),'EMISSIVE_COLOR')
save(mat)
materials={}
for key,(rgb,r,m,a,e) in json.loads((src/'palette.json').read_text()).items():
    if key in ['GlassRT','DustFX']:continue
    mi=make('MI_'+key,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew)
    lib.set_material_instance_parent(mi,master)
    lib.set_material_instance_vector_parameter_value(mi,'Enamel',u.LinearColor(*rgb,1))
    for k,v in dict(Finish=r,Metal=m,Age=a,Light=e).items():lib.set_material_instance_scalar_parameter_value(mi,k,v)
    lib.update_material_instance(mi)
    save(mi);materials[key]=mi
materials['GlassRT']=material('M_Silver')
mat.set_editor_property('shading_model',u.MaterialShadingModel.MSM_UNLIT)
sample=node(u.MaterialExpressionTextureSampleParameter2D,-450,0,texture=grain,parameter_name='Reflection')
prop(sample,'EMISSIVE_COLOR')
save(mat)
materials['DustFX']=material('M_Silt')
mat.set_editor_property('blend_mode',u.BlendMode.BLEND_TRANSLUCENT)
mat.set_editor_property('shading_model',u.MaterialShadingModel.MSM_UNLIT)
cloud_uv=uv()
cloud_tex=node(u.MaterialExpressionTextureObject,-980,450,texture=grain)
prop(custom("""float2 p=frac(UV+.5)-.5;
float fleck=Texture2DSample(Stone,StoneSampler,p*2.9).g;
float soft=sin(21.*p.x+sin(25.*p.y))+sin(19.*p.y-9.*p.x);
float tint=clamp(.65+.78*fleck+.13*soft-.76*p.y,.4,1.52);
return float3(.235,.176,.124)*tint;""",dict(UV=cloud_uv,Stone=cloud_tex),-350,True),'EMISSIVE_COLOR')
prop(custom("""float grain=Texture2DSample(Stone,StoneSampler,UV*3.1).r;
float2 p=frac(UV+.5)-.5;
float2 swirl=float2(sin(22.*p.y+sin(22.*p.x)),sin(23.*p.x+sin(10.*p.y)));
float rim=saturate(1.-length(p+.046*swirl)*(2.54-.25*grain));
return rim*rim*Alpha*(.145+.62*grain);""",
    dict(UV=cloud_uv,Alpha=scalar('Density',210,.8),Stone=cloud_tex),40),'OPACITY')
save(mat)
for path in files['Cutaway']['MaterialInstanceConstant']:
    name=path.split('.')[-1]
    i={'glass':8,'paper':13,'paper2':14}.get(name)
    if i is None:i=int(name.split('_')[-1])
    materials['Shell_%02d'%i]=assets.load_asset(path)
manifest={}
def bring(p,cls):
    folder=dest+'/Import/'+p.stem
    if not assets.does_directory_exist(folder):
        task=u.AssetImportTask();task.filename=str(p);task.destination_path=folder;task.automated=True;task.save=True
        registry.import_asset_tasks([task])
    candidates=[assets.load_asset(a) for a in assets.list_assets(folder,True,False)]
    obj,=[a for a in candidates if isinstance(a,cls)]
    manifest[p.stem]=obj.get_path_name()
    return obj
for key in json.loads((src/'models.json').read_text()):
    path=src/(key+'.glb')
    existing=assets.does_directory_exist(dest+'/Import/'+path.stem)
    mesh=bring(path,u.StaticMesh)
    if existing and (data/'finale_assets.json').exists():continue
    opts=mesh.get_editor_property('nanite_settings')
    opts.set_editor_property('enabled',False)
    mesh.set_editor_property('nanite_settings',opts)
    names=[str(s.get_editor_property('material_slot_name')) for s in mesh.get_editor_property('static_materials')]
    u.log(f'FINAL_MESH {path.stem} {mesh.get_bounds().origin} {mesh.get_bounds().box_extent} {names}')
    slots=mesh.get_editor_property('static_materials')
    for slot,k in zip(slots,names):slot.set_editor_property('material_interface',materials[k])
    mesh.set_editor_property('static_materials',slots)
    save(mesh)
# Filtered noise, short tonal transients, and room reflections. Mono 32 kHz.
random.seed(64)
for name,length in [('Inhale',3.3),('Resonance',4.1),('After',2.4),('Snip',.32)]:
    path=src/(name+'.wav')
    buf=[];low=slow=0
    for i in range(round(32000*length)):
        t=i/32000
        low=.86*low+.14*random.uniform(-1,1);slow=.96*slow+.04*low
        if name=='Snip':
            y=(low-slow)*1.6*math.exp(-t*18)+(.28*math.sin(14900*t)+.18*math.sin(8190*t))*math.exp(-43*abs(t-.09))
        elif name=='Inhale':
            y=(low-slow)*(.46*math.sin(1.9*t)**2)
        elif name=='Resonance':
            y=.18*math.sin(2*math.pi*(73*t+2*t*t))*(.6+.4*math.cos(10*t))+.08*math.sin(2*math.pi*152*t)+.21*slow
        else:
            y=slow*3*math.exp(-t*1.55)
            for d in [0,.16,.34,.58]:
                if t>=d:y+=.19*math.exp(-7*(t-d)-2*d)*math.sin((t-d)*572)
        buf.append(round(30500*max(-1,min(1,y))*min(1,t*45,(length-t)*5)))
    with wave.open(str(path),'wb') as f:
        f.setparams((1,2,32000,len(buf),'NONE',''));f.writeframes(struct.pack('<%dh'%len(buf),*buf))
    bring(path,u.SoundWave)
(data/'finale_assets.json').write_text(json.dumps(manifest,indent=2))
u.log('FINALE_IMPORT_OK')
