"""Native Blender mesh construction helpers; dimensions are in metres."""
import bpy, math
from mathutils import Vector

def mesh_obj(name, vertices, faces, mat, parent=None, collision=False):
    mesh=bpy.data.meshes.new(name+'_mesh')
    mesh.from_pydata(vertices,[],faces);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat);obj.parent=parent;obj['collision']=collision
    return obj

def bevel(obj, amount=.02, segments=2):
    mod = obj.modifiers.new('Small physical edge bevel','BEVEL')
    mod.width = amount
    mod.segments = segments
    return obj

def box(name, loc, size, mat, parent=None, bevel_size=.015, collision=False):
    x,y,z = (v*.5 for v in size)
    verts=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    faces=[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    obj=mesh_obj(name,verts,faces,mat,parent,collision)
    obj.location=loc
    if bevel_size: bevel(obj,bevel_size)
    return obj

def beam(name, a, b, width, mat, parent=None, height=None, collision=False):
    a,b=Vector(a),Vector(b)
    obj=box(name,(a+b)*.5,((b-a).length,width,width if height is None else height),mat,parent,collision=collision)
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('X','Z')
    return obj

def cylinder(name, a, b, radius, mat, parent=None, sides=12, tip=None, collision=False):
    a,b=Vector(a),Vector(b)
    length=(b-a).length
    tip=radius if tip is None else tip
    verts=[]
    for z,r in [(-length*.5,radius),(length*.5,tip)]:
        verts.extend((r*math.cos(i*math.tau/sides),r*math.sin(i*math.tau/sides),z) for i in range(sides))
    faces=[tuple(reversed(range(sides))),tuple(range(sides,sides*2))]
    faces += [(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
    obj=mesh_obj(name,verts,faces,mat,parent,collision)
    obj.location=(a+b)*.5
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('Z','Y')
    return obj

def ring(name, center, normal, radius, tube, mat, parent=None):
    bpy.ops.mesh.primitive_torus_add(major_segments=24,minor_segments=6,location=center,major_radius=radius,minor_radius=tube)
    obj=bpy.context.object; obj.name=name; obj.parent=parent
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=Vector(normal).to_track_quat('Z','Y')
    obj.data.materials.append(mat)
    obj['collision']=False
    return obj
