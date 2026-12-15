extends SceneTree
const OUT="res://station_sapper_ue/Saved/Scene/"
func _initialize():
    run.call_deferred()

func run():
    var scene=load("res://station_sapper/game.tscn").instantiate()
    root.add_child(scene)
    for i in 12:await physics_frame
    var game=scene.get_node("Gameplay/Ascent")
    var stage=game.dialogue.staging
    var groups={}
    for m in stage.find_children("*","MeshInstance3D",true,false):
        var key="Roadster" if stage.bike.is_ancestor_of(m) else ("OperatorSeat" if stage.man.is_ancestor_of(m) else "Boards")
        if not groups.has(key):groups[key]={}
        var mat=m.material_override
        if not groups[key].has(mat):groups[key][mat]=SurfaceTool.new()
        groups[key][mat].append_from(m.mesh,0,m.global_transform)
    for key in groups:
        var mesh=ArrayMesh.new()
        for mat in groups[key]:
            var st=groups[key][mat]
            st.set_material(mat)
            st.commit(mesh)
        var obj=MeshInstance3D.new()
        obj.mesh=mesh
        var doc=GLTFDocument.new()
        var state=GLTFState.new()
        assert(doc.append_from_scene(obj,state)==OK)
        assert(doc.write_to_filesystem(state,OUT+key+".glb")==OK)
        obj.free()
    for key in ["laughter","cough","metal"]:
        var audio=load("res://station_sapper/audio/"+key+".res")
        print(key," ",audio.get_class())
        if audio is AudioStreamWAV:print(audio.save_to_wav(OUT+key+".wav"))
        elif audio is AudioStreamMP3:
            var mp3=FileAccess.open(OUT+key+".mp3",FileAccess.WRITE)
            mp3.store_buffer(audio.data)
            mp3.close()
    var signs=[]
    for p in stage.signs:signs.append([-p.z*100,p.x*100,p.y*100])
    var file=FileAccess.open("res://station_sapper_ue/Content/Data/signs.json",FileAccess.WRITE)
    file.store_string(JSON.stringify(signs))
    file.close()
    var grid=PackedByteArray()
    for y in 280:
        for x in 400:
            var p=Vector3(x*.5+.25,60,-y*.5-.25)
            var hit=scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP*70,1))
            var kind=game.kit.ground.classify(hit)
            grid.append(maxi(0,game.kit.SURFACES.find(kind)))
    file=FileAccess.open("res://station_sapper_ue/Content/Data/steps.bin",FileAccess.WRITE)
    file.store_buffer(grid)
    file.close()
    print("STAGING_OK ",grid.size())
    quit()
