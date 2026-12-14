"""Sample the wrist in shoulder space, independent of BVH units and root travel."""
import bpy
import zipfile
from mathutils import Vector

with zipfile.ZipFile("animation_sources/cmu/34_01.zip") as source:
    source.extract("34_01.bvh","build")
bpy.ops.import_anim.bvh(filepath="build/34_01.bvh")
rig=bpy.context.object

def point(name):
    return rig.matrix_world @ rig.pose.bones[name].head

for frame in range(389,425,5):
    bpy.context.scene.frame_set(frame)
    arm=point("RightArm")
    elbow=point("RightForeArm")
    wrist=point("RightHand")
    up=Vector((0,0,1))
    right=point("RightArm")-point("LeftArm")
    right.z=0
    right.normalize()
    delta=(wrist-arm)*(.43/((arm-elbow).length+(elbow-wrist).length))
    print("Vector3(% .3f,% .3f,% .3f)," % (delta.dot(right),delta.z,-delta.dot(up.cross(right))))
