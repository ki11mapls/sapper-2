extends RefCounted

static var resources := {}

static func make(key: String) -> MeshInstance3D:
	if resources.is_empty():
		var kit := preload("res://station_sapper/FieldKit.glb").instantiate()
		for item: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			resources[str(item.name)] = item.mesh
			for i in item.mesh.get_surface_count():
				var mat := item.mesh.surface_get_material(i) as StandardMaterial3D
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.roughness = .82
				if mat.resource_name in ["red","cloth"]:
					mat.normal_enabled=true
					mat.normal_texture=preload("res://station_sapper/megascans/floor_Normal.jpg")
					mat.normal_scale=.18
					mat.roughness=.97
				if mat.resource_name=="steel":mat.metallic=.32
				if mat.resource_name in ["enamel","blue","oxide"]:
					mat.albedo_color=mat.albedo_color.lightened(.13)
					mat.detail_enabled = true
					mat.detail_albedo = preload("res://station_sapper/megascans/slate_BaseColor.jpg")
					mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
					mat.uv1_scale = Vector3.ONE*3
		kit.free()
	var part := MeshInstance3D.new()
	part.mesh = resources[key]
	return part
