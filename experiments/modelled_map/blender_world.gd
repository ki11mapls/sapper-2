extends "res://experiments/hybrid_3d/world.gd"
## The runtime scene is imported from the Blender export, not rebuilt with proxies.
const ASSET = "res://experiments/modelled_map/blender/environment.glb"
var layout: Dictionary
var map_coverage: Vector2
var projection: Transform3D
var collision_bodies: Array[StaticBody3D] = []
var shape_nodes: Dictionary = {}
var porch_point = Vector3.ZERO

func build() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://experiments/modelled_map/map.json"))
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://experiments/modelled_map/layout.json"))
	map_coverage = Vector2(config.coverage[0],config.coverage[1])
	var offset = Vector3(sin(config.yaw)*16,19,cos(config.yaw)*16)
	projection = Transform3D(Basis.looking_at(-offset,Vector3.UP),offset+Vector3(0,0.5,0))
	var document = GLTFDocument.new()
	var state = GLTFState.new()
	assert(document.append_from_file(ASSET,state) == OK,"Blender GLB could not be read")
	var imported = document.generate_scene(state)
	imported.name = "BlenderEnvironment"
	add_child(imported)
	# GLTF extras are kept in the document; materialized Nodes need explicit tags.
	var collision_names: Dictionary = {}
	for value in state.json.get("nodes",[]):
		if value.get("extras",{}).get("collision",false): collision_names[str(value.name).validate_node_name()] = true
	for node in imported.find_children("*","MeshInstance3D",true,false):
		node.layers = 1
		if collision_names.has(str(node.name)):
			var body = StaticBody3D.new()
			body.name = node.name+"Collision"
			body.collision_layer = 5
			var collision = CollisionShape3D.new()
			collision.shape = node.mesh.create_trimesh_shape()
			collision.shape.backface_collision = true
			body.add_child(collision)
			node.add_child(body)
			collision_bodies.append(body)
	for group in imported.get_children(): shape_nodes[group.name] = group
	roof = Node3D.new()
	roof.name = "FixedExteriorRoof"
	add_child(roof)
	facade = Node3D.new()
	add_child(facade)
	# Water is an occupied region; its boundary is invisible to the lighting pass.
	var points = PackedVector3Array()
	for uv in layout.water_collision_uv:
		var p = uv_point(Vector2(uv[0],uv[1]))
		points.append(p)
		points.append(p+Vector3.UP*0.35)
	var bank = StaticBody3D.new()
	bank.name = "WaterBoundary"
	bank.collision_layer = 1
	var collision = CollisionShape3D.new()
	var hull = ConvexPolygonShape3D.new()
	hull.points = points
	collision.shape = hull
	bank.add_child(collision)
	add_child(bank)
	var p = roof_points("Shelter")
	var a = Vector3(p[3].x,0,p[3].z)
	var b = Vector3(p[2].x,0,p[2].z)
	var outward = (b-a).cross(Vector3.UP).normalized()
	if outward.dot((a+b)*0.5-(p[0]+p[1]+p[2]+p[3])*0.25) < 0: outward *= -1
	porch_point = a.lerp(b,0.595)+outward*1.1
	light_at(a.lerp(b,0.595)+outward*0.25+Vector3.UP*3.3,1.3,5.0)
	assert(collision_bodies.size()>20,"Blender collision metadata was not imported")

func roof_points(id: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for value in layout.proxies:
		if value.name == id:
			for uv in value.roof_uv: points.append(uv_point(Vector2(uv[0],uv[1]),value.height))
	return points

func uv_point(uv: Vector2, height: float = 0) -> Vector3:
	var ray = projection.origin+projection.basis.x*((uv.x-0.5)*map_coverage.x)+projection.basis.y*((0.5-uv.y)*map_coverage.y)
	return Plane(Vector3.UP,height).intersects_ray(ray,-projection.basis.z)

func world_to_uv(point: Vector3) -> Vector2:
	var view = projection.affine_inverse()*point
	return Vector2(0.5+view.x/map_coverage.x,0.5-view.y/map_coverage.y)

func spawn_point() -> Vector3:
	return uv_point(Vector2(0.49,0.67))+Vector3.UP*0.12

func update_cutaway(_position: Vector3) -> void:
	pass
