extends SceneTree
func _initialize():
    run.call_deferred()

func run():
    var radio=load("res://station_sapper/dialogue/orion.scn").instantiate()
    root.add_child(radio)
    var groups={}
    var parts=radio.find_children("*","MeshInstance3D",true,false)
    if radio is MeshInstance3D:parts.append(radio)
    for m in parts:
        for i in m.mesh.get_surface_count():
            var mat=m.get_active_material(i)
            if not groups.has(mat):groups[mat]=SurfaceTool.new()
            groups[mat].append_from(m.mesh,i,m.global_transform)
    var mesh=ArrayMesh.new()
    for mat in groups:
        var st=groups[mat]
        st.set_material(mat)
        st.commit(mesh)
    print(parts.size()," parts ",groups.size()," mats ",mesh.get_aabb())
    var obj=MeshInstance3D.new()
    obj.mesh=mesh
    var doc=GLTFDocument.new()
    var state=GLTFState.new()
    assert(doc.append_from_scene(obj,state)==OK)
    assert(doc.write_to_filesystem(state,"res://station_sapper_ue/Saved/Scene/Orion.glb")==OK)
    obj.free()
    quit()
