"""Additional props for Valley. Dimensions in cm, right-hand geometry in the same frame as the passage."""
from math import cos,sin,pi,tau
from mathutils import Vector, Matrix
from pathlib import Path
import bpy, bmesh, json, sys
sys.path.insert(0,str(Path(__file__).parent))
import prototype_props as p
from prototype_props import start,end,paint,rod,triangle,quadstrip,R,disc,prism
bark=paint("Willow","51453B")
twig=paint("Twig","403932")
birch=paint("Silver","A9A298")
ochre=paint("Straw","B19564")
dry=paint("Dry","8E784D")
sedge=paint("Sedge","787247")
soot=paint("Bole","463C2D")
straw=paint("Stem","857359")
def stem(m,a,b,r0,r1,sides=6):
    d=Vector(b)-Vector(a)
    pose=Matrix.Translation((Vector(a)+Vector(b))*.5) @ d.to_track_quat('Z','Y').to_matrix().to_4x4()
    for v in bmesh.ops.create_cone(p.mesh,cap_ends=True,segments=sides,radius1=r0,radius2=r1,depth=d.length,matrix=pose)['verts']:
        for f in v.link_faces:f.material_index=p.slot(m)
def leaf(m,org,ang,size,lift=0):
    org=Vector(org)
    x=Vector((cos(ang),sin(ang),lift))*size
    y=Vector((-sin(ang),cos(ang),0))*size
    mid=org+x*.51+Vector((0,0,size*.09))
    points=[p.mesh.verts.new(q) for q in (org,mid-y*.32,org+x,mid+y*.31,mid+Vector((0,0,.7)))]
    for i in range(4):triangle(m,[points[i-1 if i else 3],points[i],points[4]])
def tube(m,sections,n=12):
    prev=None
    for x,y,z,h,w in sections:
        ring=[p.mesh.verts.new((x,y+w*cos(i*tau/n),z+h*sin(i*tau/n))) for i in range(n)]
        if prev is None: triangle(m,ring[::-1])
        else:quadstrip(m,prev,ring)
        prev=ring
    triangle(m,prev)
# Stitched work glove. Wrist continues out of the inspection frame.
start()
cloth=paint("Sleeve","51513F")
leather=paint("Leather","473A2F")
pads=paint("Welt","74634A")
knit=paint("Knit","272622")
tube(cloth,[(x,0,-.17*x,6.6+cos(x*.61)*.54-x*.04,6.8+sin(x*.58)*.47-x*.036) for x in range(-73,-6,2)])
tube(knit,[(-10+i*.55,0,1.9,5.1+.2*(i%2),5.4+.22*(i%2)) for i in range(13)])
tube(leather,[(-5,0,1.6,4.2,4.7),(-1,0,1.2,3.8,4.3),(4,0,.6,3,5.2),(7,0,0,2.1,5),(8,0,0,1.3,4)])
for j,(y,l,drop) in enumerate([(-3.86,5,3),(-1.28,7,3.5),(1.3,8.4,4.7),(3.8,8.2,6)]):
    path=[(6,y,.45,1.74,1.44),(8,y,.4,1.49,1.26),(8+l*.49,y,-drop*.18,1.36,1.16),(8+l*.8,y,-drop*.51,1.21,1.1),(8+l,y,-drop,1,1),(8.45+l,y,-drop-.42,.65,.6)]
    tube(leather,path)
    rod(pads,(6,y,2.2),(8+l*.49,y,1.39-drop*.18),.09)
    rod(knit,(8+l*.52,y-.8,1-drop*.18),(8+l*.52,y+.8,1-drop*.18),.13)
    rod(pads,(-2,y*.8,4.72),(5,y,3.02),.085)
tube(leather,[(-.5,2,.8,2,2),(3,4.7,0,2,2),(6,6.1,-2.5,1.75,1.6),(9,6.3,-4.7,1.45,1.39),(10.1,6.2,-5.1,.8,.86)])
for i in [-2,0]:rod(pads,(i,-3,4.4),(i,3,4.4),.12)
end('Glove',(0,0,1))
for k in range(3):
    start()
    skin=[birch,bark,soot][k]
    def fork(a,heading,angle,length,r,depth):
        point=Vector(a)
        for seg in range(3):
            heading+=R(-.36,.36)
            angle+=R(-.22,.19)
            vec=Vector((sin(angle)*cos(heading),sin(angle)*sin(heading),cos(angle)))
            target=point+vec*length/3
            stem(skin if r>2 else twig,point,target,r*(1-seg*.24),r*(.78-seg*.24),5)
            if depth and seg>0:
                fork(target,heading+(-1 if seg==1 else 1)*R(.6,2.4),angle+R(-.55,.55),length*R(.4,.69),r*.48,depth-1)
            elif not depth and k and R(0,1)<.27:
                for _ in range(3):leaf(p.rng.choice((dry,p.leaf,p.root)),target,heading+R(-1,1),R(6,12),R(-1,.1))
            point=target
    for base in range([1,2,5][k]):
        H=R(660,885) if k<2 else R(210,330)
        lean=Vector((cos(base*2.7),sin(base*2.7),0))*[.067,.21,.45][k]
        rad=H*.015
        a=Vector((0,0,-22))
        for i in range(14):
            z=H*(i+1)/14
            b=Vector((R(-7,7),R(-6,6),z))+lean*z
            stem(skin,a,b,rad*(1-i/14),rad*(1-(i+.92)/14),8)
            if not k:
                for _ in range(4):
                    c=a.lerp(b,R(.15,.83))
                    stem(twig,c,c+Vector((1,1,R(1,4))),rad*(1-i/14)*1.02,rad*(1-i/14)*.96)
            if i>=3:
                fork(b,i*2.4+base,1.32-i*.058,R(.18,.37)*H*(1-i/26),rad*(1-i/16)*.51,3 if k<2 else 2)
            a=b
    end(['Birch','Alder','Brush'][k],(k*5,4,0))
for k in range(3):
    start()
    if k==2:
        for i in range(67):
            leaf(p.rng.choice([p.root,p.leaf,dry,bark]),(R(-53,53),R(-38,38),R(0,1.3)),R(0,tau),R(4,11))
        for i in range(5):
            x,y=R(-42,42),R(-35,35)
            stem(twig,(x,y,1),(x+18,y+R(-20,22),2),.62,.29)
    else:
        for _ in range(17):
            x,y=R(-46,46),R(-43,43)
            length=R(11,26)*(1.85 if k else 1)
            for i in range(10):
                a=R(0,tau)
                h=R(.38,1.1)*length
                w=R(.47,1.25)
                lean=R(.04,.77)
                m=p.rng.choice((dry,ochre,sedge,straw))
                if i==0 and k:
                    b=(x+5,y,h+16)
                    stem(straw,(x,y,-3),b,.34,.19,4)
                    stem(dry,b,(x+6,y,h+24),.83,.24,4)
                def blade(t,bias):
                    return p.mesh.verts.new((x+h*lean*t*t*cos(a)-bias*sin(a),y+h*lean*t*t*sin(a)+bias*cos(a),-5+h*t))
                A,B,C,D,E=blade(0,w),blade(0,-w),blade(.68,-w*.58),blade(.68,w*.58),blade(1,0)
                triangle(m,[A,B,C,D]);triangle(m,[D,C,E])
    end(['Grass','Weeds','Litter'][k],(k*2,-3,0))
start()
stem(bark,(-102,-16,10),(105,10,12),13,8,11)
stem(dry,(105,10,12),(106,10,12),7,6,11)
for i in range(5):
    x=R(-95,94)
    stem(twig,(x,x/8,9),(x+25,R(-31,32),R(12,44)),4,1.5)
end('Snag',(0,-6,0))
(p.out/'autumn.json').write_text(json.dumps(p.models,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(p.out/'Autumn.blend'),compress=True)
