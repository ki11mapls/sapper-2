extends SceneTree

func _initialize():
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_file("res://station_sapper/dialogue/orion_source/Orion.glb",state)
	if err!=OK:
		quit(1)
		return
	var model=doc.generate_scene(state)
	var packed=PackedScene.new()
	err=packed.pack(model)
	if err==OK:err=ResourceSaver.save(packed,"res://station_sapper/dialogue/orion.scn",ResourceSaver.FLAG_COMPRESS)
	print("Orion meshes ",model.get_child_count()," status ",err)
	model.free()
	quit(err)
