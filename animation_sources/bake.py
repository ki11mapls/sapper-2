import bpy,glob
bpy.ops.import_scene.fbx(filepath='station_sapper/sapper/sapper.fbx')
dst=bpy.context.object
dst=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
bpy.ops.import_scene.gltf(filepath=glob.glob('animation_sources/ual/*.gltf')[0])
src=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE' and o!=dst)
import json, math
from mathutils import Quaternion
scene=bpy.context.scene
scene.render.fps=30
mapping=dict(Hips="hips",Spine="spine.001",Spine1="spine.002",Spine2="spine.003",Neck="neck",Head="head")
for side in ("Left","Right"):
    for a,b in zip("Shoulder Arm ForeArm Hand UpLeg Leg Foot ToeBase".split(),"shoulder upper_arm forearm hand thigh shin foot toe".split()):
        mapping[side+a]=b+"."+side[0]
# Map global rotation differences into the FBX Y-up space, correcting A vs T.
axis=dst.matrix_world.to_quaternion().inverted()
offset={}
for name,key in mapping.items():
    bone=dst.data.bones["mixamorig:"+name]
    s=src.data.bones["DEF-"+key]
    offset[name]=Quaternion()
    if name.endswith(("Arm","Hand")):
        offset[name]=(dst.matrix_world.to_quaternion()@bone.vector).rotation_difference(s.vector)
    if name.endswith("Hand"):
        offset[name]=offset[name.replace("Hand","ForeArm")]
src.animation_data.use_nla=False
result={}
for clip in "Walk_Loop Walk_Formal_Loop Crouch_Fwd_Loop Jog_Fwd_Loop Sprint_Loop Idle_Loop Idle_Talking_Loop Idle_Torch_Loop PickUp_Table Push_Loop".split():
    act=bpy.data.actions[clip]
    src.animation_data.action=act
    src.animation_data.action_slot=act.slots[0]
    start,end=map(round,act.frame_range)
    frames=[]
    for i in range(start,end+1):
        scene.frame_set(i)
        frame={}
        for name,key in mapping.items():
            b=src.pose.bones["DEF-"+key]
            q=axis@b.matrix.to_quaternion()@b.bone.matrix_local.to_quaternion().inverted()@offset[name]@axis.inverted()
            frame[name]=[q.x,q.y,q.z,q.w]
        hip=src.pose.bones["DEF-hips"]
        frame["shift"]=list(axis@(hip.head-hip.bone.head_local))
        frames.append(frame)
    print(clip,len(frames),frames[0]["shift"],frames[-1]["shift"])
    result[clip]=frames
json.dump(result,open("build/baked.json","w"))
