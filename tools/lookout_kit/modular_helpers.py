import bpy
import math
from mathutils import Vector, Matrix, Euler

BOX_V=[(-.5,-.5,-.5),(.5,-.5,-.5),(.5,.5,-.5),(-.5,.5,-.5),(-.5,-.5,.5),(.5,-.5,.5),(.5,.5,.5),(-.5,.5,.5)]
BOX_F=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]

class Geo:
    def __init__(self):
        self.v=[]; self.f=[]; self.mi=[]
    def add(self,verts,faces,material,transform=None,face_materials=None):
        off=len(self.v)
        self.v.extend(tuple(transform@Vector(v)) if transform else tuple(v) for v in verts)
        self.f.extend(tuple(off+i for i in face) for face in faces)
        self.mi.extend(face_materials if face_materials is not None else [material]*len(faces))
        return self
    def box(self,center,dims,material,rotation=None):
        m=Matrix.Translation(Vector(center))
        if rotation is not None: m=m@rotation.to_4x4()
        m=m@Matrix.Diagonal(Vector((*dims,1)))
        return self.add(BOX_V,BOX_F,material,m)
    def beam(self,a,b,width,depth,material):
        a,b=Vector(a),Vector(b)
        r=(b-a).to_track_quat('Z','Y').to_matrix()
        return self.box((a+b)/2,(width,depth,(b-a).length),material,r)
    def cylinder(self,center,radius,length,material,n=12,direction=(0,0,1),end_material=None,radius_top=None):
        rt=radius if radius_top is None else radius_top
        verts=[(r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),z) for r,z in [(radius,-length/2),(rt,length/2)] for i in range(n)]
        faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        mi=[end_material if end_material is not None else material]*2+[material]*n
        rot=Vector(direction).to_track_quat('Z','Y').to_matrix().to_4x4()
        return self.add(verts,faces,material,Matrix.Translation(Vector(center))@rot,mi)
    def merge(self,other,transform=None):
        return self.add(other.v,other.f,0,transform,other.mi)
    def mesh(self,name,materials):
        me=bpy.data.meshes.new(name)
        me.from_pydata(self.v,[],self.f)
        for mat in materials: me.materials.append(mat)
        for p,m in zip(me.polygons,self.mi): p.material_index=m
        me.update()
        if me.validate(): raise RuntimeError('Invalid generated mesh '+name)
        return me

class Kit:
    def __init__(self,materials,storage):
        self.materials=materials; self.storage=storage
        self.masters={}; self.info={}; self.instances=[]
    def define(self,name,geo,label,family,pivot='Нижняя точка / начало модуля',grid=.75):
        mesh=geo.mesh(name+'_GEO',self.materials)
        ob=bpy.data.objects.new(name,mesh)
        self.storage.objects.link(ob)
        ob.use_fake_user=True
        ob['module_id']=name; ob['family']=family; ob['grid_m']=grid; ob['pivot']=pivot
        ob.asset_mark()
        ob.asset_data.description=label+'; '+pivot+'; геометрия связана с экземплярами сцены.'
        ob.asset_data.author='EnvironmentART'
        for tag in ('Draft',family,'Modular'):
            ob.asset_data.tags.new(tag)
        self.masters[name]=ob
        self.info[name]=dict(label=label,family=family,pivot=pivot,instances=0)
        return ob
    def put(self,name,coll,position=(0,0,0),angle=0,parent=None,rotation=None,instance_name=None):
        master=self.masters[name]
        ob=bpy.data.objects.new(instance_name or name+'_inst',master.data)
        coll.objects.link(ob)
        q=rotation if rotation is not None else Matrix.Rotation(angle,3,'Z').to_quaternion()
        ob.matrix_world=Matrix.Translation(Vector(position))@q.to_matrix().to_4x4()
        if parent:
            mw=ob.matrix_world.copy(); ob.parent=parent; ob.matrix_world=mw
        ob['module_id']=name; ob['module_instance']=True
        ob['family']=self.info[name]['family']
        self.info[name]['instances']+=1
        self.instances.append(ob)
        return ob

def coll(scene,name,parent=None):
    c=bpy.data.collections.new(name)
    (parent or scene.collection).children.link(c)
    return c

def group(name,collection,loc=(0,0,0),parent=None):
    o=bpy.data.objects.new(name,None)
    o.empty_display_type='PLAIN_AXES'; o.empty_display_size=.4
    collection.objects.link(o)
    o.matrix_world=Matrix.Translation(Vector(loc))
    if parent:
        mw=o.matrix_world.copy(); o.parent=parent; o.matrix_world=mw
    o['group']=True
    bpy.context.view_layer.update()
    return o

def parent_keep(ob,root):
    mw=ob.matrix_world.copy(); ob.parent=root; ob.matrix_world=mw

def move_coll(ob,target):
    for c in list(ob.users_collection):c.objects.unlink(ob)
    target.objects.link(ob)

def text(name,body,collection,loc,size=.3,color=None,rotation=(0,0,0)):
    cu=bpy.data.curves.new(name,'FONT')
    cu.body=body; cu.size=size; cu.align_x='CENTER'; cu.align_y='CENTER'
    cu.extrude=.001
    if color:cu.materials.append(color)
    ob=bpy.data.objects.new(name,cu);collection.objects.link(ob)
    ob.matrix_world=Matrix.Translation(Vector(loc))@Euler(rotation).to_matrix().to_4x4()
    return ob

def camera(name,collection,loc,target,lens=48,ortho=None):
    d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);collection.objects.link(o)
    o.location=loc;o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    d.lens=lens;d.clip_end=2000
    if ortho:d.type='ORTHO';d.ortho_scale=ortho
    return o
