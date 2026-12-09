extends Node3D
## Self-contained scenery. No expedition state or production resources are changed.

const SURFACE = preload("res://experiments/hybrid_3d/surface.gdshader")
var rng = RandomNumberGenerator.new()
var mats: Dictionary = {}
var warm_lights: Array[OmniLight3D] = []
var roof: Node3D
var facade: Node3D
var grass_transforms: Array[Transform3D] = []
var grass_colors: Array[Color] = []
var leaf_transforms: Array[Transform3D] = []
var leaf_colors: Array[Color] = []

func build() -> void:
	rng.seed = 19383
	mats.dirt = surface("34372b", "696048")
	mats.path = surface("393b34", "7b7560")
	mats.wood = surface("302e24", "746247", 1)
	mats.rust = surface("3b4335", "8b5430", 2)
	mats.wall = surface("54564a", "8a8870", 3)
	mats.bark = surface("b5b2a0", "35392e", 4)
	mats.trunk = surface("292c24", "59503a", 1)
	mats.pine = surface("202c26", "4a5336")
	mats.rubber = surface("141b1a", "30362e")
	mats.glass = surface("1c3032", "496364")
	mats.iron = surface("333d3b", "70756a", 2)
	mats.red = surface("653b2a", "a45b38", 2)
	mats.lamp = glow("ffbe68", 2.0)
	mats.white_flag = surface("bfb99a", "e0d4a6")
	mats.red_flag = surface("873629", "c96a45")
	block(Vector3(0,-0.18,0), Vector3(48,0.3,48), mats.dirt, true)
	for i in range(20):
		var road = block(Vector3(-1.0 - float(i)*0.13,0.001,8.0-float(i)*0.68), Vector3(3.6,0.025,1.2), mats.path)
		road.rotation.y = -0.16
	var water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://experiments/hybrid_3d/water.gdshader")
	for patch in [Vector3(-8,0.02,2),Vector3(10,0.02,1),Vector3(-10,0.02,-7)]:
		var puddle = column(patch, 3.3, 0.02, water_mat, 22)
		puddle.scale.z = 1.6
	for i in range(22):
		var p = Vector3(rng.randf_range(-2.2,0.4),0.025,rng.randf_range(-1,9))
		var puddle = column(p, rng.randf_range(0.12,0.6), 0.012, water_mat, 8)
		puddle.scale.z = rng.randf_range(0.4,1.9)
	station()
	truck(Vector3(4.2,0,-0.7))
	for p in [Vector3(-5,0,-1.3),Vector3(-6,0,-0.7),Vector3(2.5,0,1.4),Vector3(6,0,-4)]: crate(p)
	barrel(Vector3(-0.1,0,-2.4))
	barrel(Vector3(-0.8,0,-3))
	bench(Vector3(5.5,0,5.8))
	fence()
	for i in range(80):
		var p = Vector3(rng.randf_range(-17,17),0,rng.randf_range(-17,13))
		if p.z > -9 and p.z < 9 and p.x > -7.5 and p.x < 8: continue
		if p.z > 5 and absf(p.x) < 9: continue
		tree(p, i % 4 != 0)
	for i in range(1550):
		var p = Vector3(rng.randf_range(-17,17),0,rng.randf_range(-15,13))
		if absf(p.x-(-2.0-p.z*0.14)) < 2.1 and p.z > -4: continue
		if p.z > -7.8 and p.z < -2.1 and p.x > -7.5 and p.x < 0.5: continue
		grass_transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(1,rng.randf_range(0.4,1.5),1)),p+Vector3(0,0.13,0)))
		grass_colors.append(Color("797246") if i % 3 == 0 else Color("444e35"))
	for i in range(180):
		var p = Vector3(-8 + rng.randf_range(-3.3,3.3),0,2 + rng.randf_range(-5,5))
		for j in range(3):
			var h = rng.randf_range(0.5,1.5)
			var stalk = p+Vector3(rng.randf_range(-0.2,0.2),h*0.5,rng.randf_range(-0.2,0.2))
			grass_transforms.append(Transform3D(Basis().scaled(Vector3(0.65,h*4,0.65)),stalk))
			grass_colors.append(Color("8f8050") if j == 0 else Color("5a603d"))
	var blade = BoxMesh.new()
	blade.size = Vector3(0.045,0.25,0.045)
	batch(blade,grass_transforms,grass_colors)
	var crown = SphereMesh.new()
	crown.radius = 0.5
	crown.height = 1
	crown.radial_segments = 7
	crown.rings = 3
	batch(crown,leaf_transforms,leaf_colors)
	for i in range(9): flag(Vector3(0.7 + i*0.48,0,7.0-i*1.0), i % 3 != 0)
	for i in range(8):
		beam(Vector3(0.7+i*0.48,0.58,7.0-i),Vector3(1.18+i*0.48,0.58,6.0-i),0.012,mats.red_flag)
	var pole_a = Vector3(7,0,3)
	var pole_b = Vector3(5,0,-8)
	for p in [pole_a,pole_b]:
		column(p+Vector3(0,2.6,0),0.12,5.2,mats.wood)
		beam(p+Vector3(-0.7,4.7,0),p+Vector3(0.7,4.7,0),0.06,mats.iron)
	for i in range(12):
		var a = pole_a.lerp(pole_b,float(i)/12.0)+Vector3(0,4.8-sin(float(i)/12.0*PI)*0.75,0)
		var b = pole_a.lerp(pole_b,float(i+1)/12.0)+Vector3(0,4.8-sin(float(i+1)/12.0*PI)*0.75,0)
		beam(a,b,0.018,mats.rubber)
	beam(Vector3(-10,0.3,6),Vector3(-6,0.55,5),0.28,mats.trunk)
	# Physical perimeter, outside the camera's initial composition.
	for p in [Vector3(-22,1,0),Vector3(22,1,0)]: block(p,Vector3(0.4,3,44),mats.trunk,true)
	for p in [Vector3(0,1,-22),Vector3(0,1,22)]: block(p,Vector3(44,3,0.4),mats.trunk,true)

func surface(base: String, detail: String, kind: int = 0) -> ShaderMaterial:
	var material = ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("base_color",Color(base))
	material.set_shader_parameter("detail_color",Color(detail))
	material.set_shader_parameter("material_kind",kind)
	return material

func glow(color: String, strength: float) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.emission_enabled = true
	material.emission = Color(color)
	material.emission_energy_multiplier = strength
	return material

func block(p: Vector3, size: Vector3, material: Material, solid: bool = false, parent: Node3D = null) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	var item = MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = p
	(parent if parent != null else self).add_child(item)
	if solid:
		var body = StaticBody3D.new()
		var shape = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		item.add_child(body)
	return item

func column(p: Vector3, radius: float, height: float, material: Material, sides: int = 10, parent: Node3D = null, top: float = -1) -> MeshInstance3D:
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius if top < 0 else top
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	var item = MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	item.position = p
	(parent if parent != null else self).add_child(item)
	return item

func beam(a: Vector3, b: Vector3, radius: float, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var item = column((a+b)*0.5,radius,a.distance_to(b),material,6,parent)
	item.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	return item

func light_at(p: Vector3, energy: float, reach: float) -> void:
	var lamp = OmniLight3D.new()
	lamp.layers = 1048575
	lamp.position = p
	lamp.light_color = Color("ffb75d")
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = true
	add_child(lamp)
	warm_lights.append(lamp)

func station() -> void:
	block(Vector3(-3.5,0.08,-5),Vector3(7,0.22,4.8),mats.wall,true)
	block(Vector3(-7,1.55,-5),Vector3(0.3,3,4.8),mats.wall,true)
	block(Vector3(0,1.55,-5),Vector3(0.3,3,4.8),mats.wall,true)
	block(Vector3(-3.5,1.55,-7.4),Vector3(7,3,0.3),mats.wall,true)
	facade = Node3D.new()
	add_child(facade)
	block(Vector3(-5.65,1.55,-2.65),Vector3(2.7,3,0.3),mats.wall,true,facade)
	block(Vector3(-1.35,1.55,-2.65),Vector3(2.7,3,0.3),mats.wall,true,facade)
	block(Vector3(-3.5,2.83,-2.65),Vector3(1.65,0.45,0.3),mats.wall,true,facade)
	for x in [-4.35,-2.65]: block(Vector3(x,1.3,-2.4),Vector3(0.12,2.4,0.15),mats.rust)
	block(Vector3(-1.35,1.85,-2.46),Vector3(1.35,0.85,0.05),mats.lamp,false,facade)
	for x in [-2.03,-1.35,-0.67]: block(Vector3(x,1.85,-2.40),Vector3(0.055,0.92,0.08),mats.wood,false,facade)
	block(Vector3(-1.35,1.85,-2.39),Vector3(1.45,0.06,0.08),mats.wood,false,facade)
	roof = Node3D.new()
	add_child(roof)
	for side in [-1,1]:
		var slab = block(Vector3(-3.5+side*1.95,3.35,-5),Vector3(4,0.16,5.5),mats.rust,false,roof)
		slab.rotation.z = -side*0.14
	for i in range(33):
		var x = -7.3 + i*0.24
		block(Vector3(x,3.65-absf(x+3.5)*0.14,-5),Vector3(0.035,0.045,5.5),mats.iron,false,roof)
	block(Vector3(-5.7,4.0,-6.4),Vector3(0.65,1.8,0.65),mats.wall)
	block(Vector3(-5.7,4.94,-6.4),Vector3(0.9,0.12,0.9),mats.iron)
	var title = Label3D.new()
	title.text = "НАСОСНАЯ / 04"
	title.font_size = 40
	title.pixel_size = 0.007
	title.modulate = Color("cab98a")
	title.outline_size = 0
	title.position = Vector3(-5.5,2.38,-2.43)
	facade.add_child(title)
	block(Vector3(-5.5,2.4,-2.47),Vector3(2.1,0.45,0.05),mats.rust,false,facade)
	block(Vector3(-5.4,0.8,-6.7),Vector3(2.1,1.35,0.8),mats.iron,true)
	column(Vector3(-1.4,0.9,-5.4),0.6,1.6,mats.rust)
	beam(Vector3(-1.4,1.4,-5.4),Vector3(-1.4,1.4,-7),0.17,mats.iron)
	light_at(Vector3(-3.5,2.25,-3.3),2.8,7)
	light_at(Vector3(-1.35,1.8,-1.8),1.5,5)
	block(Vector3(-3.5,2.15,-2.2),Vector3(0.25,0.2,0.25),mats.lamp)

func truck(p: Vector3) -> void:
	var root = Node3D.new()
	root.position = p
	root.rotation.y = -0.24
	add_child(root)
	block(Vector3(0,0.65,0),Vector3(2.05,0.28,4.7),mats.iron,true,root)
	block(Vector3(0,1.75,0.9),Vector3(2.1,1.55,1.7),mats.rust,true,root)
	block(Vector3(0,1.25,2.1),Vector3(2.05,0.65,1.05),mats.rust,true,root)
	block(Vector3(0,1.95,1.77),Vector3(1.8,0.66,0.025),mats.glass,false,root)
	block(Vector3(0,1.96,1.8),Vector3(0.06,0.72,0.04),mats.iron,false,root)
	for x in [-1.065,1.065]:
		block(Vector3(x,2.0,1.0),Vector3(0.025,0.6,1.1),mats.glass,false,root)
		beam(Vector3(x,1.9,1.4),Vector3(x*1.3,1.9,1.4),0.035,mats.iron,root)
		block(Vector3(x*1.3,1.95,1.4),Vector3(0.12,0.27,0.08),mats.rubber,false,root)
	block(Vector3(0,1.0,-1.45),Vector3(2.15,0.2,2.9),mats.wood,true,root)
	for side in [-1,1]:
		for row in range(3): block(Vector3(side*1.08,1.2+row*0.22,-1.45),Vector3(0.1,0.17,2.9),mats.rust,false,root)
		for z in [-2.65,-1.4,-0.2]: block(Vector3(side*1.1,1.48,z),Vector3(0.13,0.95,0.12),mats.wood,false,root)
	for x in [-1.13,1.13]:
		for z in [-1.9,1.3]:
			var wheel = column(Vector3(x,0.54,z),0.55,0.3,mats.rubber,12,root)
			wheel.rotation.z = PI/2
			var hub = column(Vector3(x*1.15,0.54,z),0.25,0.025,mats.rust,10,root)
			hub.rotation.z = PI/2
	block(Vector3(0,0.88,2.68),Vector3(1.2,0.5,0.05),mats.rubber,false,root)
	for x in range(-4,5): block(Vector3(x*0.13,0.88,2.72),Vector3(0.04,0.5,0.05),mats.iron,false,root)
	for x in [-0.85,0.85]: block(Vector3(x,1.1,2.67),Vector3(0.27,0.27,0.05),mats.glass,false,root)
	block(Vector3(0,0.55,2.8),Vector3(2.35,0.16,0.17),mats.iron,false,root)

func tree(p: Vector3, birch: bool) -> void:
	var height = rng.randf_range(4.5,7)
	column(p+Vector3(0,height*0.5,0),0.14 if birch else 0.22,height,mats.bark if birch else mats.trunk,7)
	# Trunks collide; foliage remains visual geometry.
	var body = StaticBody3D.new()
	body.position = p+Vector3(0,1,0)
	var collision = CollisionShape3D.new()
	var shape = CylinderShape3D.new()
	shape.radius = 0.2
	shape.height = 2
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	if birch:
		for j in range(4):
			var angle = rng.randf()*TAU
			var endpoint = p+Vector3(cos(angle)*1.2,height-rng.randf_range(0.2,1.7),sin(angle)*1.2)
			beam(p+Vector3(0,height*0.6,0),endpoint,0.055,mats.bark)
			for k in range(4):
				var center = endpoint+Vector3(rng.randf_range(-0.7,0.7),rng.randf_range(-0.2,0.8),rng.randf_range(-0.7,0.7))
				leaf_transforms.append(Transform3D(Basis().scaled(Vector3(1.3,0.65,1.2)),center))
				leaf_colors.append(Color("927b3c") if k % 3 == 0 else Color("606039"))
	else:
		for j in range(4): column(p+Vector3(0,height*0.48+j*0.8,0),1.45-j*0.27,1.8,mats.pine,8,null,0)

func batch(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1
	mesh.surface_set_material(0,material)
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i,transforms[i])
		multi.set_instance_color(i,colors[i])
	var instance = MultiMeshInstance3D.new()
	instance.multimesh = multi
	add_child(instance)

func crate(p: Vector3) -> void:
	block(p+Vector3(0,0.4,0),Vector3(0.95,0.8,0.7),mats.wood,true)
	for x in [-0.34,0.34]: block(p+Vector3(x,0.4,0.365),Vector3(0.08,0.84,0.04),mats.iron)
	block(p+Vector3(0,0.81,0),Vector3(0.98,0.06,0.73),mats.wood)

func barrel(p: Vector3) -> void:
	column(p+Vector3(0,0.52,0),0.34,1.04,mats.rust,12)
	for y in [0.15,0.82]: column(p+Vector3(0,y,0),0.355,0.055,mats.iron,12)

func bench(p: Vector3) -> void:
	for x in [-0.7,0.7]: block(p+Vector3(x,0.3,0),Vector3(0.12,0.6,0.6),mats.iron,true)
	for z in [-0.2,0,0.2]: block(p+Vector3(0,0.62,z),Vector3(1.85,0.08,0.15),mats.wood)
	for x in [-0.7,0.7]: block(p+Vector3(x,0.85,-0.25),Vector3(0.08,0.8,0.08),mats.iron)
	for y in [0.92,1.14]: block(p+Vector3(0,y,-0.25),Vector3(1.85,0.15,0.09),mats.wood)

func fence() -> void:
	for i in range(8):
		var p = Vector3(8.7,0,-8+i*1.6)
		block(p+Vector3(0,0.75,0),Vector3(0.13,1.5,0.13),mats.wood,true)
		if i % 4 == 0: continue
		for h in [0.55,1.03]: beam(p+Vector3(0,h,0),p+Vector3(0,h,1.6),0.045,mats.wood)
	var sign = block(Vector3(8.3,1.4,3.5),Vector3(1.6,0.95,0.07),mats.red)
	sign.rotation.y = -0.4
	var text = Label3D.new()
	text.text = "ОСТОРОЖНО\nМИНЫ"
	text.font_size = 32
	text.pixel_size = 0.006
	text.outline_size = 0
	text.modulate = Color("d5c7a0")
	text.position.z = 0.045
	sign.add_child(text)

func flag(p: Vector3, white: bool) -> void:
	column(p+Vector3(0,0.36,0),0.018,0.72,mats.wood,5)
	block(p+Vector3(0.13,0.66,0),Vector3(0.26,0.16,0.018),mats.white_flag if white else mats.red_flag)

func update_cutaway(player_position: Vector3) -> void:
	var inside = player_position.x > -6.9 and player_position.x < -0.1 and player_position.z > -7.3 and player_position.z < -2.5
	roof.visible = not inside
	# Hide only visual surfaces; keep all facade physics active.
	for item in facade.get_children():
		if item is GeometryInstance3D: item.visible = not inside
