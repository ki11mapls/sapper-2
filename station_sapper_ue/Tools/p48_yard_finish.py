"""Local finishes for Valley's two exterior shells and forecourt, in centimetres."""
import unreal as u
from pathlib import Path
import json

def finish(root, actors):
    folder='/Game/Environment/ValleyArt/FabPass'
    assets=u.EditorAssetLibrary
    lib=u.MaterialEditingLibrary
    def create(name,cls,factory):
        dst=folder+'/'+name
        if assets.does_asset_exist(dst):return assets.load_asset(dst)
        return u.AssetToolsHelpers.get_asset_tools().create_asset(name,folder,cls,factory())
    mat=create('M_ServiceYard',u.Material,u.MaterialFactoryNew)
    lib.delete_all_material_expressions(mat)
    mat.set_editor_property('two_sided',True)
    def node(cls,x,y,**kwargs):
        o=lib.create_material_expression(mat,cls,x,y)
        for k,v in kwargs.items():o.set_editor_property(k,v)
        return o
    def scalar(name,y,v):
        return node(u.MaterialExpressionScalarParameter,-1080,y,parameter_name=name,default_value=v)
    def output(o,name):
        assert lib.connect_material_property(o,'',getattr(u.MaterialProperty,'MP_'+name))
    table=json.loads((root/'Content/Data/assets.json').read_text())
    tex=assets.load_asset(table['Ground/slate_BaseColor']['Texture2D'][0])
    pins=dict(Pos=node(u.MaterialExpressionWorldPosition,-1070,-830),
              Face=node(u.MaterialExpressionVertexNormalWS,-1070,-640),
              Tint=node(u.MaterialExpressionVectorParameter,-1070,-460,parameter_name='Finish',default_value=u.LinearColor(.3,.31,.27,1)),
              Kind=scalar('Surface',-200,0),NoiseTex=node(u.MaterialExpressionTextureObject,-1070,15,texture=tex))
    ins=[]
    for name in pins:
        p=u.CustomInput();p.set_editor_property('input_name',name);ins.append(p)
    body=r"""
    // Variation in deposited grime is locked to the yard, including across panel joints.
    struct Weather48 {
        float h(float2 p){
            float3 q=frac(p.xyx*float3(.1031,.1030,.0973));
            q+=dot(q,q.yzx+33.33);
            return frac((q.x+q.y)*q.z);
        }
        float n(float2 p) {
            float2 i=floor(p),f=frac(p);
            f=f*f*(3.-2.*f);
            return lerp(lerp(h(i),h(i+float2(1,0)),f.x),lerp(h(i+float2(0,1)),h(i+1.),f.x),f.y);
        }
    };
    Weather48 w;
    float3 f=abs(Face);
    float3 p=Pos-float3(10400,15300,3006);
    float2 uv=(f.z>.68 ? p.xy:float2(f.x>f.y?p.y:p.x,p.z));
    float a=w.n(uv/110.), b=w.n(uv/33.+4.0), c=w.n(uv/9.+11.), d=w.n(uv/2.5);
    float speck=Texture2DSample(NoiseTex,NoiseTexSampler,uv/85.).r;
    float g=0.36*a+0.29*b+0.2*c+0.15*d;
    float blotch=saturate(g+.19*(speck-.23));
    float run=w.n(uv/float2(4.,140.))*.48+w.n(uv/float2(19.,72.))*.36+.16*d;
    float3 albedo=Tint.rgb;
    float rough=.82;
    if(Kind<.5) {
        float border=abs(frac((uv.x+24.)/64.)-.5)*2.;
        float sill=1.-smoothstep(80.,160.,p.z);
        float seep=smoothstep(.44,.75,run+.14*(a-.5))*
                   (smoothstep(275.,402.,p.z)+sill);
        float salts=smoothstep(.53,.71,blotch+run*.11)*saturate(.53+sill*.35);
        float cap=smoothstep(352.,423.,p.z);
        float damp=1.-smoothstep(40.,105.+g*55.,p.z);
        float damage=saturate(.53*seep+.58*salts+.22*cap+.29*damp+.06*border);
        albedo*=clamp(.65+.55*g+.37*speck,.57,1.33);
        albedo=lerp(albedo,albedo*float3(.32,.33,.265),damage);
        albedo=lerp(albedo,float3(.145,.116,.078),.53*smoothstep(.68,.76,blotch+.08*run));
        rough=.85-damp*.16;
    } else if(Kind<1.5) {
        float water=1.-smoothstep(.325,.38,blotch+.04*d);
        float grime=smoothstep(.51,.68,blotch+.09*a);
        float track=1.-smoothstep(6.,20.,abs(abs(p.y+958.+.13*p.x)-74.));
        float splash=1.-smoothstep(40.,240.,abs(p.x));
        albedo*=clamp(.60+.54*g+.68*speck,.45,1.32);
        albedo*=1.-.39*grime-.27*water-.16*track-.13*splash;
        albedo=lerp(albedo,float3(.064,.052,.034),saturate(grime*.29+track*b*.3));
        rough=lerp(.83-.15*grime,.24,water);
    } else if(Kind<2.5) {
        float patch=smoothstep(.53,.73,blotch+.19*(run-.45));
        float seam=1.-smoothstep(0.,3.2,abs(frac((p.z+12.)/115.)-.5)*115.);
        float rust=saturate(.92*patch+.27*seam*run+.36*smoothstep(.59,.82,run));
        albedo=lerp(albedo*(.60+.56*g+speck*.56),float3(.146,.051,.022)*(.45+g),rust);
        rough=.43+.31*rust+.08*c;
    } else {
        float frost=smoothstep(.45,.82,run+.14*(b-.45));
        float sky=smoothstep(162.,347.,p.z);
        albedo=lerp(Tint.rgb,float3(.114,.162,.178),sky*(.52+.42*a));
        albedo*=.77+.22*b+.35*frost;
        albedo+=float3(.026,.028,.022)*smoothstep(.62,.85,run);
        rough=.16+.18*frost;
    }
    return float4(max(albedo,.004),rough);
    """
    custom=node(u.MaterialExpressionCustom,-575,-210,code=body,inputs=ins,output_type=u.CustomMaterialOutputType.CMOT_FLOAT4)
    for k,obj in pins.items():assert lib.connect_material_expressions(obj,'',custom,k)
    for n,y,rgb in [('BASE_COLOR',-245,True),('ROUGHNESS',-50,False)]:
        m=node(u.MaterialExpressionComponentMask,-215,y,r=rgb,g=rgb,b=rgb,a=not rgb)
        assert lib.connect_material_expressions(custom,'',m,'')
        output(m,n)
    output(scalar('Metal',330,.04),'METALLIC')
    lib.recompile_material(mat)
    assert assets.save_loaded_asset(mat,False)
    palette={}
    def mi(name,kind,rgb,metal=.025):
        x=create('MI_Yard_'+name,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew)
        lib.set_material_instance_parent(x,mat)
        lib.set_material_instance_vector_parameter_value(x,'Finish',u.LinearColor(*rgb,1))
        for k,v in [('Surface',kind),('Metal',metal)]:lib.set_material_instance_scalar_parameter_value(x,k,float(v))
        lib.update_material_instance(x)
        assert assets.save_loaded_asset(x,False)
        palette[name]=x
    mi('Lime',0,(.59,.526,.387))
    mi('Band',0,(.19,.176,.143))
    mi('Sill',0,(.48,.46,.38))
    mi('Slate',1,(.22,.209,.179))
    mi('Slab',1,(.286,.274,.224))
    mi('Patch',1,(.258,.244,.203))
    mi('Walk',1,(.34,.32,.256))
    mi('Steel',2,(.084,.119,.126),.37)
    mi('Tank',2,(.202,.258,.242),.32)
    mi('Oxide',2,(.242,.077,.034),.22)
    mi('Green',2,(.065,.144,.123),.26)
    mi('Pipe',2,(.047,.098,.132),.28)
    mi('Pane',3,(.012,.025,.023),.11)
    def part(label):
        a=actors[label]
        c=a.static_mesh_component
        assert c.static_mesh.get_name()==label
        c.modify()
        return c
    station=part('Station')
    for i,name in {1:'Band',2:'Sill',5:'Green',8:'Tank',9:'Steel',11:'Steel',13:'Oxide',14:'Tank',15:'Pipe',23:'Slate',25:'Slab',26:'Patch',27:'Walk'}.items():
        station.set_material(i,palette[name])
    # This map's existing exterior-only static shell. No change to door, lettering, collision or transforms.
    path=json.loads((root/'Content/Data/finale_assets.json').read_text())['HallShell']
    assert path=='/Game/Station/Finale/Import/HallShell/HallShell/StaticMeshes/HallShell.HallShell'
    assert (root/'Saved/Parallel48/BeforeFab/HallShell.uasset').is_file()
    shell=assets.load_asset(path)
    shell.modify()
    facade=part('Cutaway')
    for i,name in {1:'Steel',2:'Lime',3:'Band',4:'Band',6:'Tank',7:'Sill',8:'Pane',9:'Green',10:'Sill',11:'Steel',17:'Oxide'}.items():
        assert shell.get_material(i).get_name() in ('Cutaway_material_'+str(i),'glass','MI_Yard_'+name)
        facade.set_material(i,palette[name])
        shell.set_material(i,palette[name])
    assert assets.save_loaded_asset(shell,False)
    u.log('P48 Fab yard surfaces '+str(len(palette)))
