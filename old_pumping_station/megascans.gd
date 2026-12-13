extends RefCounted

const DIR := "res://old_pumping_station/megascans/"
const PLANTS := ["fern", "berry", "bog", "dead"]
var meshes := {}
var materials := {}
var rng := RandomNumberGenerator.new()

func ground() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://old_pumping_station/ground.gdshader")
	for key in ["road", "path", "floor", "grass", "slate"]:
		var color := "_Albedo.png" if key == "road" else "_BaseColor.jpg"
		var normal := "_Normal.png" if key == "road" else "_Normal.jpg"
		mat.set_shader_parameter(key + "_color", load(DIR + key + color))
		mat.set_shader_parameter(key + "_normal", load(DIR + key + normal))
	return mat

func model(key: String) -> Mesh:
	if meshes.has(key):
		return meshes[key]
	var mesh := load(DIR + key + ".res") as Mesh
	if not mesh:
		return null
	var base := key.left(-1) if key.left(-1) in PLANTS else key
	if not materials.has(base):
		var color = load(DIR + base + "_BaseColor.jpg")
		if base in PLANTS:
			var leaves := ShaderMaterial.new()
			leaves.shader = preload("res://old_pumping_station/understory.gdshader")
			leaves.set_shader_parameter("leaves", color)
			leaves.set_shader_parameter("opacity", load(DIR + base + "_Opacity.jpg"))
			materials[base] = leaves
		else:
			var mat := StandardMaterial3D.new()
			if base in ["wall", "broken"]:
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.albedo_texture = color
			mat.normal_enabled = true
			mat.normal_texture = load(DIR + base + "_Normal.jpg")
			mat.roughness_texture = load(DIR + base + "_Roughness.jpg")
			materials[base] = mat
	mesh.surface_set_material(0, materials[base])
	meshes[key] = mesh
	return mesh

func fit(node: MeshInstance3D, key: String, size: Vector3, bottom: float) -> void:
	var mesh := model(key)
	if not mesh:
		return
	var bounds := mesh.get_aabb()
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	node.mesh = mesh
	node.scale = size / bounds.size
	node.position += Vector3.UP * bottom - node.basis * pivot

func decorate(env: Node3D) -> void:
	# The original meshes have already supplied the static collision shapes.
	rng.seed = 8317
	for item: MeshInstance3D in env.get_node("Rocks").find_children("Shale*", "MeshInstance3D", true, false):
		var box := item.get_aabb()
		var width := box.size.x
		var key := "stone"
		if width > 3.6:
			key = "cliff1" if box.size.z > width * 0.5 else "cliff2"
		elif width > 0.55:
			key = "moss1" if rng.randf() < 0.5 else "moss2"
		var depth := minf(width * 0.34, box.end.y * 0.55)
		fit(item, key, Vector3(width, box.end.y + depth, box.size.z), -depth)
	for item: MeshInstance3D in env.get_node("Ruins").find_children("*", "MeshInstance3D", true, false):
		var box := item.get_aabb()
		if box.size.z > 1.6 or box.size.y < 0.25:
			continue
		var key := "broken" if box.size.z > 0.85 and box.size.x > 1.8 else "wall"
		fit(item, key, box.size, box.position.y)
	var index := 0
	for item: MeshInstance3D in env.get_node("Vegetation").find_children("Scrub*", "MeshInstance3D", true, false):
		var key: String = PLANTS[rng.randi_range(0, 3)] + ("A" if index % 2 else "B")
		if index % 19 == 0:
			key = "stump"
		elif index % 3 == 0:
			key = "fernA" if index % 2 else "fernB"
		index += 1
		var mesh := model(key)
		if mesh:
			item.mesh = mesh
			item.rotation.y = rng.randf_range(-PI, PI)
			item.scale = Vector3.ONE * rng.randf_range(0.9, 1.45)
			item.position.y -= 0.045
	for entry in [["log", Vector3(19.1, 1.25, -16.8), -0.95], ["branches", Vector3(21.4, 1.12, -14.5), 0.5], ["broken", Vector3(18.4, 6.88, -58.6), 1.55]]:
		var prop := MeshInstance3D.new()
		prop.mesh = model(entry[0])
		prop.position = entry[1]
		prop.rotation.y = entry[2]
		env.get_node("Ruins" if entry[0] == "broken" else "Vehicles").add_child(prop)
