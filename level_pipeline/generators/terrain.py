from roads import *
from math import floor
def build(c,mesh):
    global Z,S,D,protected
    S=c['step']
    W,H=c['size']
    y,x=np.mgrid[0:H+.01:S,0:W+.01:S]
    rng=np.random.default_rng(c['seed'])
    def field(scale):
        g=rng.normal(size=(int(H/scale)+2,int(W/scale)+2))
        a,b=(x/scale).astype(int),(y/scale).astype(int)
        u,v=smooth(x/scale-a),smooth(y/scale-b)
        return (1-v)*((1-u)*g[b,a]+u*g[b,a+1])+v*((1-u)*g[b+1,a]+u*g[b+1,a+1])
    broad,mid,fine,dust=[field(i) for i in [8,3,1,.48]]
    def mound(a,b,w,h):
        return np.exp(-((x-a)/w)**2-((y-b)/h)**2)
    # Oblique sandstone benches and incised drainages
    t=y+.16*(x-80)+2*broad+2*np.sin(x*.15)
    z=1+6*smooth((t-21)/26)+7*smooth((t-48)/20)+8*smooth((t-70)/18)+8*smooth((t-90)/23)
    z+=5*mound(36,108,31,16)+5*mound(14,79,16,19)+4*mound(88,115,22,10)
    z-=6*mound(39,77,8,21)+5*mound(102,88,7,17)
    bank=y-.59*(x-122)+3*np.sin(x*.12)
    z*=.16+.84*smooth((bank-9+broad*2)/39)
    z+=3*mound(160,49,12,16)+2*mound(112,35,19,9)
    z+=(1.04*broad+.46*mid+.14*fine)*(.3+.7*smooth((y-10)/29))
    z,e,d,r=grade(c,x,y,z,fine+.6*mid)
    # Relax cuts outside the tread
    for _ in range(22):
        q=z[1:-1,1:-1]
        q+=.22*(z[2:,1:-1]+z[:-2,1:-1]+z[1:-1,2:]+z[1:-1,:-2]-4*q)*smooth((d[1:-1,1:-1]-1)/2)
    crater=np.zeros_like(x)
    for a,b,w,h,k in c['craters']:
        l=np.hypot((x-a)/w,(y-b)/h)+.045*mid+.025*fine
        z+=k*(.24*np.exp(-((l-1)/.23)**2)-smooth((1-l)/.78))*smooth(d/2)
        crater=np.maximum(crater,1.1-l)
    z+=.038*dust+.035*fine+.085*mid*smooth(e/2)
    z-=.075*np.exp(-((d-.93)/.28)**2)
    z+=(c['station'][2]-z)*smooth((2-r)/2)
    z+=(-1.6+.3*mid-z)*smooth((8-abs(bank+.45*mid))/4)
    # Reserve level footprints after erosion. Feather only the shoulders.
    protected=c['pads']
    clear=np.zeros_like(x)
    for i,(a,b,w,h,k) in enumerate(protected):
        l=np.hypot((x-a)/w,(y-b)/h)
        if i==2:
            bowl=l+.023*mid+.011*fine
            gate=smooth((a-x-4)/4)*smooth((4-abs(y-b-.24*(a-x)))/2)
            profile=3.3+2.35*smooth((bowl-.41)/.46)+.9*np.exp(-((bowl-.89)/.14)**2)
            profile+=(3.3+.096*(a-x)-profile)*gate
            z+=(profile-z)*smooth((1.29-l)/.31)
            crater=np.maximum(crater,1.04-bowl)
            clear=np.maximum(clear,smooth((.5-l)/.12))
        else:
            t=smooth((1.22-l)/.51)
            z+=(k-z)*t
            clear=np.maximum(clear,smooth((1.04-l+.026*mid)/.23))
    # Blend junctions even on the centerline.
    for _ in range(24):
        q=z[1:-1,1:-1]
        q+=.21*(z[2:,1:-1]+z[:-2,1:-1]+z[1:-1,2:]+z[1:-1,:-2]-4*q)
    z+=(c['station'][2]-z)*smooth((2-r)/2)
    Z=z
    D=d
    for side in [np.s_[0,:],np.s_[:,-1],np.s_[-1,::-1],np.s_[::-1,0]]:
        line=list(zip(x[side],y[side],z[side]))
        count=len(line)
        mesh('Terrain','Section',line+[(a,b,-5) for a,b,_ in line],[(i,i+count,i+count+1,i+1) for i in range(count-1)],['dark'])
    slope=np.hypot(*np.gradient(z,S))
    m=np.where(mid+.45*fine>.45,1,0)
    m=np.where(slope>.69+.08*fine,2,m)
    m=np.where((crater>0)|(abs(bank)<8),3,m)
    m=np.where(e<0,4,m)
    m=np.where((abs(d-.92)<.22)&(e<0),5,m)
    m=np.where(r<0,6,m)
    n=x.shape[1]
    a=np.arange(x.size).reshape(x.shape)[:-1,:-1].ravel()
    f=np.stack([a,a+1,a+n+1,a+n],1)
    o=mesh('Terrain','Watershed',np.stack([x,y,z],2).reshape(-1,3).tolist(),f.tolist(),['earth','grass','stone','cut','road','rut','yard'])
    # Continuous vertex palette avoids stair steps along curved shoulders.
    import bpy
    pal=np.array([mat.diffuse_color[:] for mat in o.data.materials])
    col=pal[np.where(m>=4,0,m)]
    def mix(i,t):
        col[:]+=(pal[i]-col)*t[...,None]
    mix(4,smooth((.42-e)/.8))
    mix(5,smooth((.43-abs(d-.92))/.38)*smooth(-e*2))
    mix(4,clear*.88)
    mix(6,smooth(.5-r))
    col[:,:,:3]*=np.clip(1+.055*fine+.06*mid+.04*dust,.69,1.3)[...,None]
    attr=o.data.color_attributes.new(name='Ground',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',col.astype('f').ravel())
    mat=o.data.materials[0].copy()
    mat.name='Watershed palette'
    o.data.materials[0]=mat
    tree=mat.node_tree
    node=tree.nodes.new('ShaderNodeVertexColor')
    node.layer_name='Ground'
    node.location=(-520,300)
    tree.links.new(node.outputs[0],tree.nodes.get('Principled BSDF').inputs[0])
    print('Slope p99 / max on ascent network',np.percentile(slope[(d<1)&(y>20)&(y<115)],[99,100]))
    o.data.polygons.foreach_set('use_smooth',np.ones(len(f),bool))
    mesh('Terrain','River',[(98,0,-.52),(151,0,-.52),(200,31,-.52),(200,63,-.52)],[(0,1,2,3)],['water'])
    print(z.min(),z.max())
def ground(x,y):
    i,j=x/S,y/S
    a,b=floor(i),floor(j)
    u,v=i-a,j-b
    return float((1-v)*((1-u)*Z[b,a]+u*Z[b,a+1])+v*((1-u)*Z[b+1,a]+u*Z[b+1,a+1]))




