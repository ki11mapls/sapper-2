"""Local finishes for Valley hero set, in centimetres."""
import unreal as u
from pathlib import Path
import json

def finish(root):
    folder='/Game/Environment/ValleyArt/Hero'
    assets=u.EditorAssetLibrary
    lib=u.MaterialEditingLibrary
    def create(name,cls,factory):
        dst=folder+'/'+name
        if assets.does_asset_exist(dst):return assets.load_asset(dst)
        return u.AssetToolsHelpers.get_asset_tools().create_asset(name,folder,cls,factory())
    mat=create('M_Works',u.Material,u.MaterialFactoryNew)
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
    if(Kind<1.6){
        float row=floor(uv.y/7.6);
        float2 bond=float2(uv.x/25.+row*.5,uv.y/7.6)+.012*float2(d,g);
        float2 seam=abs(frac(bond)-.5)*float2(25.,7.6);
        float depth=min(12.5-seam.x,3.8-seam.y);
        float individuality=w.h(floor(bond));
        float grout=1.-smoothstep(.15,.83,depth-.36*d);
        float3 burnt=lerp(float3(.105,.047,.03),float3(.39,.149,.063),individuality)*(.48+g*.67+speck*.71);
        float3 joint=float3(.23,.193,.162)*(.49+.69*blotch);
        float3 brick=lerp(burnt,joint,grout)*(.79+.21*smoothstep(.31,1.43,depth));
        
        float white=1.-smoothstep(.38,.57,blotch);
        float flake=smoothstep(.578,.652,blotch+.13*run-.045);
        albedo=Kind>.5 ? lerp(Tint.rgb*(.62+g*.49+speck*.56),brick,flake) : lerp(brick*Tint.rgb,joint*1.35,.17*white);
        albedo*=1.-.41*smoothstep(.47,.77,run)*smoothstep(298.,476.,p.z)-.47*(1.-smoothstep(44.,133.,p.z));
        rough=.74+.16*c;
    }else if(Kind<2.6){
        float yy=uv.y;float u=uv.x+.47*sin(yy*.087+uv.x*.28)+.15*sin(yy*.18);
        float fibre=w.n(float2(u*2.,yy*.038));
        float longgrain=w.n(float2(u*.55,yy*.025));
        float board=w.h(float2(floor((uv.x+6.)/15.),.8));
        float knot=length(float2((frac((uv.x+3.)/22.)-.5)*17.,(frac(yy/83.+board)-.5)*42.));
        float rings=sin(6.*knot+fibre*2.)*max(0.,1.-knot*.18);
        float streak=saturate(.6*longgrain+.35*fibre+board*.23);
        float peel=smoothstep(.51,.705,.32*g+.51*streak+.17*speck+.21*d);
        float crack=1.-.78*pow(fibre,8.);
        float3 oak=float3(.185,.119,.067)*(.43+.61*streak+.24*rings);
        albedo=lerp(Tint.rgb*(.42+.59*board+.56*longgrain+.28*speck),oak,peel)*crack;
        albedo*=lerp(.42,1.,smoothstep(938.,1040.,Pos.z+19.*blotch));
        rough=.77+.13*d;
    }else if(Kind<3.6){
        float3 old=Tint.rgb*(.58+.66*blotch+.56*speck);
        float rust=smoothstep(.599,.755,.64*blotch+.34*run+.09*d);
        float drip=smoothstep(.65,.83,run);
        albedo=lerp(old,float3(.21,.068,.025)*(.72+.5*c),saturate(rust+.46*drip));
        rough=.38+.25*blotch+.24*rust;
    }else if(Kind<4.5){
        albedo*=.58+.49*blotch+.83*speck;
        albedo*=.54+.46*smoothstep(28.,94.,p.z+blotch*24.);
        albedo*=1.-.29*smoothstep(.48,.62,run);
        rough=.69+.17*c;
    }else{
        float glaze=saturate(.6*g+.22*run+.19*speck);
        float chips=smoothstep(.625,.731,glaze+.1*d);
        albedo=Tint.rgb*(.68+.72*glaze+.21*speck);
        if(Kind<5.5)albedo=lerp(albedo,float3(.12,.063,.029),chips*.61);
        rough=Kind>6.5?.24+.17*run:.57+.18*c;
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
        x=create('MI_H_'+name,u.MaterialInstanceConstant,u.MaterialInstanceConstantFactoryNew)
        lib.set_material_instance_parent(x,mat)
        lib.set_material_instance_vector_parameter_value(x,'Finish',u.LinearColor(*rgb,1))
        for k,v in [('Surface',kind),('Metal',metal)]:lib.set_material_instance_scalar_parameter_value(x,k,float(v))
        lib.update_material_instance(x)
        assert assets.save_loaded_asset(x,False)
        palette[name]=x

    mi('Brick',0,(.94,.84,.83))
    mi('Burnt',0,(.61,.64,.6))
    mi('Render',1,(.47,.412,.303))
    mi('Lintel',1,(.37,.327,.26))
    mi('Foundation',4,(.229,.214,.18))
    mi('Picket',2,(.185,.239,.216))
    mi('Wood',2,(.148,.109,.067))
    mi('Wash',2,(.36,.346,.285))
    mi('Enamel',3,(.245,.237,.19),.29)
    mi('Galvanised',3,(.23,.269,.268),.41)
    mi('Coach',5,(.117,.143,.078),.29)
    mi('Ivory',5,(.515,.462,.32),.14)
    mi('Roof',3,(.091,.131,.137),.47)
    mi('Rubber',6,(.025,.024,.021))
    mi('Tarp',6,(.119,.094,.069))
    mi('Cloud',7,(.129,.187,.178),.21)
    mi('Light',7,(.85,.689,.36),.19)
    for k in ('Tank','Oxide','Steel','Sill','Band','Lime','Green','Pane'):
        palette[k]=assets.load_asset('/Game/Environment/ValleyArt/FabPass/MI_Yard_'+k)
        assert palette[k],k
    return palette
