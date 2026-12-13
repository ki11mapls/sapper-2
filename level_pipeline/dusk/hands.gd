extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var b=load("res://station_sapper/level.tscn").instantiate()
	root.add_child(b)
	await process_frame
	var sk=b.player.model.find_children("*","Skeleton3D",true,false)[0]
	for i in sk.get_bone_count():
		if str(sk.get_bone_name(i)).ends_with("Hand"): print(sk.get_bone_name(i),b.player.to_local(sk.to_global(sk.get_bone_global_pose(i).origin)))
	quit()
