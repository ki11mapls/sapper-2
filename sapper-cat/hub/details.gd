@tool
extends Node3D

const WOOD := Color("#72543a")
const BEAM := Color("#513d30")
const METAL := Color("#454d48")
const CLOTH := Color("#777e55")
const NET := preload("res://hub/net.gdshader")

var materials: Dictionary = {}
var box_meshes: Dictionary = {}


func box(at: Vector3, size: Vector3, color: Color, solid := false, angle := 0.0) -> MeshInstance3D:
	if not box_meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		box_meshes[size] = mesh
	var instance := prop(box_meshes[size], at, color)
	instance.rotation.x = angle
	if solid:
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		instance.add_child(body)
	return instance


func prop(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(color)
	instance.position = at
	add_child(instance)
	return instance


func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var finish := StandardMaterial3D.new()
		var gray := color.get_luminance()
		finish.albedo_color = Color(gray, gray, gray, color.a).lerp(color, 0.65)
		finish.roughness = 0.95
		materials[color] = finish
	return materials[color]


func occlude(at: Vector3, size: Vector3) -> OccluderInstance3D:
	var volume := BoxOccluder3D.new()
	volume.size = size
	var instance := OccluderInstance3D.new()
	instance.occluder = volume
	instance.position = at
	add_child(instance)
	return instance


func cylinder(at: Vector3, radius: float, length: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	return prop(mesh, at, color)


func plank_floor(at: Vector3, width: float, depth: float) -> void:
	box(at - Vector3.UP * 0.14, Vector3(width, 0.28, depth), BEAM, true)
	var count := ceili(width / 0.38)
	var spacing := width / count
	for i in range(count):
		box(at + Vector3((i + 0.5) * spacing - width * 0.5, 0.006, 0),
				Vector3(spacing - 0.012, 0.02, depth), WOOD.lightened((i % 5) * 0.025))


func ramp(at: Vector3, width: float, length: float, drop: float, finish: Color = WOOD) -> void:
	var angle := -atan2(drop, length)
	const DECK_THICKNESS := 0.27
	var surface_center := at + Vector3(0, -drop * 0.5, -length * 0.5)
	var surface_normal := Vector3(0, cos(angle), sin(angle))
	box(surface_center - surface_normal * (DECK_THICKNESS * 0.5),
			Vector3(width, DECK_THICKNESS, Vector2(length, drop).length() + 0.04), finish, true, angle)
	for side in [-1, 1]:
		var x: float = width * 0.5 * side
		box(at + Vector3(x, -drop * 0.5 + 0.008, -length * 0.5),
				Vector3(0.33, drop + 0.24, length), BEAM, true)
		for i in range(int(length)):
			cylinder(at + Vector3(x - side * 0.17, -drop * 0.5, -i - 0.5),
					0.115, drop + 0.45, WOOD)


func lamp(at: Vector3, radius: float, energy: float = 1.3) -> void:
	var fixture := cylinder(at, 0.17, 0.14, METAL)
	var diffuser := cylinder(at - Vector3.UP * 0.095, 0.122, 0.07, Color("#e8bf82"))
	var glow := diffuser.material_override.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = Color("#e4e0d4")
	diffuser.material_override = glow
	fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.position = at - Vector3.UP * 0.28
	light.light_color = Color("#f0eee7")
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)


func signpost(at: Vector3, title: String, on_wall := false) -> void:
	if not on_wall:
		cylinder(at - Vector3.UP * 0.72, 0.075, 1.47, BEAM)
	box(at, Vector3(1.74, 0.34, 0.09), BEAM)
	var label := Label3D.new()
	label.position = at + Vector3(0, 0, 0.055)
	label.text = title
	label.font_size = 40
	label.pixel_size = 0.006
	label.modulate = Color("#eee1bd")
	label.outline_size = 0
	add_child(label)


func table(at: Vector3, width: float, depth: float, height: float = 0.88) -> void:
	box(at + Vector3.UP * height, Vector3(width, 0.09, depth), WOOD, true)
	for x in [-1, 1]:
		for z in [-1, 1]:
			box(at + Vector3(x * (width / 2.0 - 0.09), height / 2.0, z * (depth / 2.0 - 0.09)),
					Vector3(0.13, height, 0.13), BEAM)


func crate(at: Vector3, size: Vector3) -> void:
	box(at + Vector3.UP * size.y * 0.5, size, WOOD, true)
	for x in [-1, 1]:
		box(at + Vector3(x * size.x * 0.32, size.y + 0.015, 0),
				Vector3(0.10, 0.045, size.z + 0.04), BEAM)
	box(at + Vector3(0, size.y * 0.65, size.z / 2.0 + 0.005), Vector3(0.2, 0.045, 0.024), METAL)


func canopy(at: Vector3, width: float, depth: float) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := ceili(width * 1.5)
	var rows := ceili(depth * 1.5)
	var random := RandomNumberGenerator.new()
	random.seed = int(width * 31 + depth * 53)
	for z in range(rows):
		for x in range(columns):
			if random.randf() < 0.06:
				continue
			var rustle := random.randf_range(-0.025, 0.025)
			var color := CLOTH.lightened(random.randf_range(-0.09, 0.10))
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var u: float = (x + corner.x) / columns
				var v: float = (z + corner.y) / rows
				var sag := -0.58 * sin(u * PI) * sin(v * PI)
				surface.set_color(color)
				surface.add_vertex(Vector3((u - 0.5) * width, sag + rustle + 0.025 * sin(u * 21 + v * 13),
						(v - 0.5) * depth))
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.position = at
	var fabric := ShaderMaterial.new()
	fabric.shader = NET
	instance.material_override = fabric
	add_child(instance)
	return instance


