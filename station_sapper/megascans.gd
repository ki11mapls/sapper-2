extends RefCounted

const DIR := "res://station_sapper/megascans/"
const PLANTS := ["fern", "berry", "bog", "dead"]
var meshes := {}
var materials := {}
var rng := RandomNumberGenerator.new()

func ground() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://station_sapper/ground.gdshader")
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
			leaves.shader = preload("res://station_sapper/understory.gdshader")
			leaves.set_shader_parameter("leaves", color)
			leaves.set_shader_parameter("opacity", load(DIR + base + "_Opacity.jpg"))
			materials[base] = leaves
		else:
			var mat := StandardMaterial3D.new()
			if base in ["wall", "broken"]:
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.albedo_texture = color
			mat.normal_enabled = true
			mat.normal_scale = .65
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
	artwork(env)
	masonry(env)
	verges(env)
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
	for entry in [["log", Vector3(19.1, 1.25, -16.8), -0.95], ["branches", Vector3(21.4, 1.12, -14.5), 0.5], ["broken", Vector3(14.23, 6.8, -56.45), 1.55]]:
		var prop := MeshInstance3D.new()
		prop.mesh = model(entry[0])
		if entry[0]=="broken": prop.material_override=finish(0,Color("766b5b"))
		prop.position = entry[1]
		prop.rotation.y = entry[2]
		env.get_node("Ruins" if entry[0] == "broken" else "Vehicles").add_child(prop)
	commit()

var finishes := {}

func finish(kind: int, tint: Color) -> ShaderMaterial:
	var id := str(kind) + tint.to_html()
	if not finishes.has(id):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://station_sapper/patina.gdshader")
		mat.set_shader_parameter("mineral",load(DIR+"slate_BaseColor.jpg"))
		mat.set_shader_parameter("grain",load(DIR+"floor_BaseColor.jpg"))
		mat.set_shader_parameter("kind",kind)
		mat.set_shader_parameter("tint",Vector3(tint.r,tint.g,tint.b))
		finishes[id] = mat
	return finishes[id]

func place(parent: Node3D, key: String, p: Vector3, factor: float) -> void:
	var mesh := model(key)
	var bounds := mesh.get_aabb()
	var axes := Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*factor)
	var center := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var tile := Vector2i(floori(p.x/14),floori(p.z/14))
	var id := str(tile)+key
	if not batches.has(id):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		var holder := MultiMeshInstance3D.new()
		holder.multimesh = batch
		holder.visibility_range_end = 81
		parent.add_child(holder)
		batches[id] = [batch,[]]
	batches[id][1].append(Transform3D(axes,p-axes*center))

var batches := {}

func commit() -> void:
	for pair in batches.values():
		var batch: MultiMesh = pair[0]
		batch.instance_count = pair[1].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,pair[1][i])

func masonry(env: Node3D) -> void:
	for m: MeshInstance3D in env.get_node("Ruins").find_children("*","MeshInstance3D",true,false):
		var box := m.get_aabb()
		if box.size.y < .45:
			m.material_override = finish(2,Color("897f70"))
			continue
		if not m.name.begins_with("B"):
			m.hide()
		else:
			var base := m.position.y - box.size.y*.5
			m.scale.y = rng.randf_range(1.2,1.58)/box.size.y
			m.position.y = base + box.size.y*m.scale.y*.5
			m.material_override = finish(1,Color("958b78"))
		var foot := m.position + Vector3.DOWN*(box.size.y*m.scale.y*.5-.48)
		for side in [-1,1]:
			var edge: Vector3 = foot + m.basis.z * side * .48
			if rng.randf()<.67:
				place(env,"fernB" if side==1 else "berryA",edge-Vector3.UP*.04,rng.randf_range(.85,1.65))
			for j in range(3):
				place(env,"stone",edge+m.basis.x*rng.randf_range(-.61,.61)-Vector3.UP*.019,rng.randf_range(.38,.93))
	for m: MeshInstance3D in env.get_node("Terraces").find_children("*","MeshInstance3D",true,false):
		if m.name.begins_with("Approach"):
			var box := m.get_aabb()
			var key := "cliff1" if int(m.position.x)%3 else "cliff2"
			var scan := model(key).get_aabb()
			var scale_factor := 5.3/maxf(scan.size.x,scan.size.z)
			var cap := MeshInstance3D.new()
			cap.mesh = model(key)
			cap.rotation.y = m.position.x*1.73
			cap.scale *= scale_factor
			cap.position = m.position + Vector3.UP*(box.end.y+.16) - cap.basis*Vector3(scan.get_center().x,scan.end.y,scan.get_center().z)
			env.add_child(cap)
			m.material_override = finish(0,Color("69675c"))
			continue
		m.material_override = finish(2,Color("857e6f")) if m.name.begins_with("B") else finish(0,Color("706e62"))


func artwork(env: Node3D) -> void:
	var art := preload("res://station_sapper/StationArt.glb").instantiate()
	env.add_child(art)
	for part: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		meshes[str(part.name)] = part.mesh
		if part.name in [&"Spruce0",&"Spruce1",&"Sedge",&"LinePost"]:
			part.hide()
			continue
		if part.name == &"ServiceVan":
			part.position = Vector3(23,1,-17)
		weather(part)
	for part: MeshInstance3D in env.get_node("Station").find_children("*","MeshInstance3D",true,false):
		weather(part)
	for part: MeshInstance3D in env.get_node("Vehicles").find_children("*","MeshInstance3D",true,false):
		if part.name.begins_with("Recovery"):
			# The original export combines crate bands and obsolete bodywork.
			var crates := ArrayMesh.new()
			for i in part.mesh.get_surface_count():
				var material := part.mesh.surface_get_material(i)
				if material.resource_name in ["timber","lead"]:
					crates.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,part.mesh.surface_get_arrays(i))
					crates.surface_set_material(crates.get_surface_count()-1,material)
			part.mesh = crates
			weather(part)
		elif part.name.begins_with("Rockfall"):
			weather(part)
		else:
			part.hide()
	buffer_forest(env)
	for group in ["Background/Buffer","Background"]:
		for bank: MeshInstance3D in env.get_node(group).get_children().filter(func(child): return child is MeshInstance3D):
			if bank.name.begins_with("Alluvial") or bank.name.begins_with("Ridge"):
				bank.material_override = finish(0,Color("696b5d"))
	for anchor in [Vector3(134,30,-88.8),Vector3(138,30,-88.8),Vector3(148,30,-88.8),Vector3(157,30,-88.8),Vector3(135,30,-95.7),Vector3(147.6,30,-103.45),Vector3(157,30,-103.45),Vector3(143.8,30,-96.33),Vector3(149,30,-123)]:
		for j in 17:
			place(env,"Sedge",anchor + Vector3(rng.randfn(0,.71),.022,rng.randfn(0,.128)),rng.randf_range(.43,1.04))
	var grove := env.get_node("Vegetation")
	for old in grove.find_children("Fir*","MeshInstance3D",true,false):
		old.name = "Proxy"
		old.hide()
	for trunk: MeshInstance3D in grove.find_children("Trunk*","MeshInstance3D",true,false):
		var h := (trunk.get_aabb().size.y-.8)/.85
		var tree := MeshInstance3D.new()
		tree.mesh = meshes["Spruce"+str(rng.randi_range(0,1))]
		tree.name = "Fir"
		tree.rotation.y = rng.randf_range(-PI,PI)
		tree.scale *= h/9
		tree.position = trunk.position + Vector3.UP*.72
		grove.add_child(tree,true)
		trunk.hide()

func weather(m: MeshInstance3D) -> void:
	for i in m.mesh.get_surface_count():
		var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
		if not mat or mat.resource_name in ["lamp","glass","pane","signal","paper","rubber","amber"]: continue
		var k := 3
		if mat.resource_name in ["slab","cement","dark","ash","tile","chalk","stone","mortar","earth","grass","basalt"]: k=0
		if mat.resource_name in ["brick","plaster"]: k=1
		var tone := mat.albedo_color
		if mat.resource_name == "brick":
			k = 4
			tone = Color("9b907d")
		if mat.resource_name in ["wood","timber"]: k=0
		if mat.resource_name=="cap": k=5
		if m.name.begins_with("Concrete") and k==0: tone=tone.lerp(Color("777567"),.52)
		if m.name.begins_with("Rockfall"):
			k=0
			tone=Color("726b5b")
		m.set_surface_override_material(i,finish(k,tone))

func verges(env: Node3D) -> void:
	var terrain: MeshInstance3D = env.get_node("Terrain").find_children("*","MeshInstance3D",true,false)[0]
	var arrays := terrain.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var noise := FastNoiseLite.new()
	noise.frequency = .18
	var poles := [Vector2(32,-14),Vector2(44,-15),Vector2(61,-12),Vector2(68,-75),Vector2(84,-75),Vector2(132,-87),Vector2(112,-126)]
	for i in points.size():
		var p := terrain.transform * points[i]
		if p.x>131 and p.x<171 and p.z< -88 and p.z> -124: continue
		for j in range(poles.size()-1,-1,-1):
			if Vector2(p.x,p.z).distance_squared_to(poles[j])<.055:
				place(env,"LinePost",p-Vector3.UP*.45,1)
				poles.remove_at(j)
		if normals[i].y < .85 or rng.randf()>.18: continue
		var ratio := colors[i].r/maxf(colors[i].g,.01)
		var patch := noise.get_noise_2d(p.x,p.z)
		var wet := p.y<.34
		if ratio>1.47 and not wet:
			if ratio<1.6 and patch>.13: place(env,"stone",p-Vector3.UP*.017,rng.randf_range(.27,.67))
			continue
		if patch<.16 and not wet: continue
		if wet and p.y<-.42: continue
		if rng.randf()<.095:
			place(env,"bogB" if wet else ("deadA" if patch>.44 else "fernA"),p-Vector3.UP*.042,rng.randf_range(.76,1.52))
		else:
			place(env,"Sedge",p-Vector3.UP*.047,rng.randf_range(.55,1.68 if wet else 1.13))

# Sample the first belt of the valley mesh. The distant forest stays a low-cost silhouette.
func buffer_forest(env: Node3D) -> void:
	env.get_node("Background/BufferForest").hide()
	for surface: MeshInstance3D in env.get_node("Background/Buffer").find_children("Valley*","MeshInstance3D",true,false):
		var points: PackedVector3Array = surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var taken := {}
		for v in points:
			var p := surface.global_transform*v
			var cell := Vector2i(floori(p.x/3),floori(p.z/3))
			if taken.has(cell) or p.y<.3 or rng.randf()>.094: continue
			taken[cell]=true
			place(env,"Spruce0",p-Vector3.UP*.56,rng.randf_range(.62,1.27))
