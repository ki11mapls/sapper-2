import bpy,random
from math import *
from mathutils import Vector
from terrain import ground
colors=dict(earth='897b58',grass='797446',stone='77736a',cut='70503d',road='bb9465',rut='977451',yard='918572',water='397580',ash='979188',dark='514d45',wall='cebb92',slab='aca18a',iron='374952',pipe='477486',rust='995135',roof='814732',glass='243537',pine='304738',leaf='566332',sage='85823b',wood='59432e',van='717552',coat='ef922d')
collections={}
def link(group,o):
    if group not in collections:
        col=bpy.data.collections.new(group)
        bpy.context.scene.collection.children.link(col)
        collections[group]=col
    collections[group].objects.link(o)
    return o
def mesh(group,name,v,f,m):
    data=bpy.data.meshes.new(name)
    data.from_pydata(v,[],f)
    for key in m:
        mat=bpy.data.materials.get(key)
        if not mat:
            mat=bpy.data.materials.new(key)
            mat.diffuse_color=[(i/255)**2.2 for i in bytes.fromhex(colors[key])]+[1]
            mat.roughness=.92
            mat.use_nodes=True
            bs=mat.node_tree.nodes.get('Principled BSDF')
            bs.inputs['Base Color'].default_value=mat.diffuse_color
            bs.inputs['Roughness'].default_value=.9
        data.materials.append(mat)
    return link(group,bpy.data.objects.new(name,data))
def rings(g,n,p,layers,m):
    k=len(layers[0])
    faces=[tuple(reversed(range(k))),tuple(range((len(layers)-1)*k,len(layers)*k))]
    for j in range(len(layers)-1):
        for i in range(k):
            a=j*k+i
            b=j*k+(i+1)%k
            faces.append((a,b,b+k,a+k))
    o=mesh(g,n,sum(layers,[]),faces,[m])
    o.location=p
    return o
def box(g,n,p,s,m,angle=0):
    a,b,h=[i/2 for i in s]
    o=rings(g,n,p,[[(-a,-b,z),(a,-b,z),(a,b,z),(-a,b,z)] for z in (-h,h)],m)
    o.rotation_euler.z=angle
    return o
def tube(g,n,a,b,r,m,k=16,r2=None):
    v=Vector(b)-Vector(a)
    o=rings(g,n,a,[[(w*cos(t*tau/k),w*sin(t*tau/k),h) for t in range(k)] for h,w in [(0,r),(v.length,r if r2 is None else r2)]],m)
    o.rotation_euler=v.to_track_quat('Z','Y').to_euler()
    return o


