extends SceneTree
# Keep the original local pivots for the animation in dialogue/staging.gd.
func _initialize():
    var actor=preload("res://station_sapper/dialogue/staging.gd").new()
    actor.man=actor.joint(actor,Vector3.ZERO)
    actor.operator_model()
    var joints=[actor.man,actor.body,actor.head,actor.sleeve,actor.elbow]
    var names=["BenchLegs","BenchCoat","BenchHead","BenchSleeve","BenchArm"]
    for i in joints.size():
        var groups={}
        for m in actor.man.find_children("*","MeshInstance3D",true,false):
            var parent=m
            var transform=Transform3D.IDENTITY
            while not parent in joints:
                transform=parent.transform*transform
                parent=parent.get_parent()
            if parent!=joints[i]:continue
            var mat=m.material_override
            if not groups.has(mat):groups[mat]=SurfaceTool.new()
            groups[mat].append_from(m.mesh,0,transform)
        var mesh=ArrayMesh.new()
        for mat in groups:
            var st=groups[mat]
            st.set_material(mat)
            st.commit(mesh)
        var obj=MeshInstance3D.new()
        obj.mesh=mesh
        var doc=GLTFDocument.new()
        var state=GLTFState.new()
        assert(doc.append_from_scene(obj,state)==OK)
        assert(doc.write_to_filesystem(state,"res://station_sapper_ue/Saved/Scene/"+names[i]+".glb")==OK)
        print(names[i]," ",mesh.get_aabb())
        obj.free()
    actor.free()
    quit()
