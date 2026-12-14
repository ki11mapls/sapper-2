extends SceneTree

func _initialize():
	await process_frame
	var body=load("res://station_sapper/sapper/sapper.fbx").instantiate()
	root.add_child(body)
	var sk=body.get_node("Skeleton3D")
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://build/baked.json"))
	var library=AnimationLibrary.new()
	for clip in data:
		var frames=data[clip]
		var anim=Animation.new()
		anim.loop_mode=Animation.LOOP_LINEAR
		anim.length=(frames.size()-1)/30.0
		var tracks={}
		var bases={}
		var hips=sk.find_bone("mixamorig_Hips")
		for i in sk.get_bone_count():
			var name=sk.get_bone_name(i).trim_prefix("mixamorig_")
			if not frames[0].has(name):continue
			var track=anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(track,"Skeleton3D:mixamorig_"+name)
			tracks[i]=track
		var t=anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(t,"Skeleton3D:mixamorig_Hips")
		var feet=[]
		for j in frames.size():
			var f=frames[j]
			var sec=j/30.0
			for i in tracks:
				var name=sk.get_bone_name(i).trim_prefix("mixamorig_")
				var q=f[name]
				var world=Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())*sk.get_bone_global_rest(i).basis.orthonormalized()
				bases[i]=world
				var parent=sk.get_bone_parent(i)
				var local=bases.get(parent,Basis.IDENTITY).inverse()*world
				var rot=local.get_rotation_quaternion()
				sk.set_bone_pose_rotation(i,rot)
				anim.rotation_track_insert_key(tracks[i],sec,rot)
			var pos=Vector3(f.shift[0]*.75,1.01+f.shift[1],f.shift[2])*.01
			sk.set_bone_pose_position(hips,pos)
			var low=10.0
			var pair=[]
			for side in ["Left","Right"]:
				var ankle=sk.get_bone_global_pose(sk.find_bone("mixamorig_"+side+"Foot")).origin*100
				var toe=sk.get_bone_global_pose(sk.find_bone("mixamorig_"+side+"ToeBase")).origin*100
				low=min(low,ankle.y-.108,toe.y-.047)
				pair.append(Vector2(ankle.z,ankle.y))
			feet.append(pair)
			pos.y-=low*.01
			anim.position_track_insert_key(t,sec,pos)
		print(clip,feet.slice(0,-1,5))
		library.add_animation(clip,anim)
	ResourceSaver.save(library,"res://build/candidates.res")
	combine(library)
	body.free()
	quit()


func combine(library):
	var old=load("res://station_sapper/sapper/motion.res")
	var output=AnimationLibrary.new()
	for name in ["walk","run"]:
		var base=old.get_animation(name)
		var other=library.get_animation("Walk_Loop") if name=="walk" else old.get_animation("sprint")
		var anim=Animation.new()
		anim.length=1.0 if name=="walk" else .70
		anim.loop_mode=Animation.LOOP_LINEAR
		for i in base.get_track_count():
			var path=base.track_get_path(i)
			var type=base.track_get_type(i)
			var k=other.find_track(path,type)
			var t=anim.add_track(type)
			anim.track_set_path(t,path)
			var lower=str(path).contains("Hips") or str(path).contains("Leg") or str(path).contains("Foot") or str(path).contains("Toe")
			for j in 41:
				var phase=j/40.0
				var a=phase*base.length
				var b=fposmod(phase-(.32 if name=="walk" else 0.),1.)*other.length
				var weight=1.0 if name=="walk" else .45
				if type==Animation.TYPE_POSITION_3D:
					var v=base.position_track_interpolate(i,a)
					if k>=0:v=v.lerp(other.position_track_interpolate(k,b),weight)
					anim.position_track_insert_key(t,phase*anim.length,v)
				elif type==Animation.TYPE_ROTATION_3D:
					var q=base.rotation_track_interpolate(i,a)
					if lower and k>=0:q=q.slerp(other.rotation_track_interpolate(k,b),weight)
					if str(path).ends_with("Arm"):
						q=base.rotation_track_interpolate(i,0).slerp(q,.62 if name=="walk" else .8)
					anim.rotation_track_insert_key(t,phase*anim.length,q)
		output.add_animation(name,anim)
	ResourceSaver.save(output,"res://station_sapper/sapper/stride.res")

