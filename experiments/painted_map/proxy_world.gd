extends "res://experiments/hybrid_3d/world.gd"
## Coarse proxy geometry fitted to the finished drawing in normalized image space.
const MAP_BAKER = preload("res://experiments/painted_map/map_baker.gd")
var layout: Dictionary
var projection: Transform3D
var map_coverage: Vector2
var shape_nodes: Dictionary = {}
var collision_bodies: Array[StaticBody3D] = []
var porch_point = Vector3.ZERO

func read_layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://experiments/painted_map/layout.json"))

func build() -> void:
	layout = read_layout()
	var settings = MAP_BAKER.new()
	map_coverage = settings.coverage
	var offset = Vector3(sin(settings.camera_yaw)*16,19,cos(settings.camera_yaw)*16)
	projection = Transform3D(Basis.looking_at(-offset,Vector3.UP),offset+Vector3(0,0.5,0))
	roof = Node3D.new()
	roof.name = "RoofGroup"
	add_child(roof)
	facade = Node3D.new()
	facade.name = "FacadeGroup"
	add_child(facade)
	var ground = block(uv_point(Vector2(0.5,0.5))+Vector3(0,-0.12,0),Vector3(26,0.24,21),surface("53655c","53655c"),true)
	ground.name = "GroundProxy"
	ground.rotation.y = settings.camera_yaw
	for spec in layout.proxies:
		var polygon = PackedVector2Array()
		for value in spec.roof_uv: polygon.append(Vector2(value[0],value[1]))
		if spec.get("kind","") == "shelter": shelter_proxy(spec,polygon)
		else: shape_nodes[spec.name] = prism(spec.name,polygon,float(spec.height),surface(spec.color,spec.color))
	for spec in layout.crates:
		var polygon = PackedVector2Array()
		for value in spec.roof_uv: polygon.append(Vector2(value[0],value[1]))
		shape_nodes[spec.name] = prism(spec.name,polygon,float(spec.height),surface("8a7857","8a7857"))
	for value in layout.barrels:
		var p = uv_point(Vector2(value[0],value[1]))
		column(p+Vector3(0,0.5,0),0.32,1,surface("936c54","936c54"),10)
		cylinder_collision(p,0.32,1)
	for value in layout.trunks:
		var p = uv_point(Vector2(value[0],value[1]))
		column(p+Vector3(0,2.6,0),0.13,5.2,surface("b5b3a4","b5b3a4"),7)
		cylinder_collision(p,0.16,4)
	for spec in layout.panels:
		wall_segment(spec.name,uv_point(Vector2(spec.a[0],spec.a[1])),uv_point(Vector2(spec.b[0],spec.b[1])),spec.height,spec.bottom,spec.thickness,surface(spec.color,spec.color))
	for i in range(layout.fence_uv.size()-1):
		var a = layout.fence_uv[i]
		var b = layout.fence_uv[i+1]
		var start = uv_point(Vector2(a[0],a[1]))
		var end = uv_point(Vector2(b[0],b[1]))
		for rail in range(2): wall_segment("Fence%dRail%d" % [i,rail],start,end,0.14,0.60+rail*0.65,0.10,surface("6b6751","6b6751"))
	for i in range(layout.fence_uv.size()):
		var value = layout.fence_uv[i]
		var p = uv_point(Vector2(value[0],value[1]))
		column(p+Vector3(0,layout.fence_height*0.5,0),0.06,layout.fence_height,surface("6b6751","6b6751"),6)
		cylinder_collision(p,0.06,layout.fence_height)
	for spec in layout.logs:
		var a = uv_point(Vector2(spec.a[0],spec.a[1]))+Vector3(0,spec.radius,0)
		var b = uv_point(Vector2(spec.b[0],spec.b[1]))+Vector3(0,spec.radius,0)
		beam(a,b,spec.radius,surface("665a43","665a43"))
		var body = StaticBody3D.new()
		body.name = spec.name+"Collision"
		body.collision_layer = 5
		body.position = (a+b)*0.5
		body.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))
		var collision = CollisionShape3D.new()
		var capsule = CapsuleShape3D.new()
		capsule.radius = spec.radius
		capsule.height = a.distance_to(b)+spec.radius*2
		collision.shape = capsule
		body.add_child(collision)
		add_child(body)
		collision_bodies.append(body)
	# Two wheel volumes are sufficient for the near side of the parked truck.
	for value in [[0.730,0.281],[0.820,0.352]]:
		var wheel = column(uv_point(Vector2(value[0],value[1]))+Vector3(0,0.45,0),0.46,0.28,surface("303943","303943"),10)
		wheel.rotation.z = PI/2
		var body = StaticBody3D.new()
		body.name = "WheelCollision"
		body.collision_layer = 5
		var collision = CollisionShape3D.new()
		var shape = CylinderShape3D.new()
		shape.radius = 0.46
		shape.height = 0.28
		collision.shape = shape
		body.add_child(collision)
		wheel.add_child(body)
		collision_bodies.append(body)
	# The bank is a collision boundary, not a rendered wall or extra painted object.
	var bank = PackedVector3Array()
	for value in layout.water_collision_uv:
		var p = uv_point(Vector2(value[0],value[1]))
		bank.append(p)
		bank.append(p+Vector3(0,0.35,0))
	convex_collision(bank,"WaterBank",false)
	boundary(Vector2(0.5,0.015),Vector3(26,2,0.25))
	boundary(Vector2(0.5,0.985),Vector3(26,2,0.25))
	boundary(Vector2(0.015,0.5),Vector3(0.25,2,22))
	boundary(Vector2(0.985,0.5),Vector3(0.25,2,22))
	for object in find_children("*","StaticBody3D",true,false):
		if object.get_parent() is MeshInstance3D: object.collision_layer = 5

func shelter_proxy(spec: Dictionary, polygon: PackedVector2Array) -> void:
	var top: Array[Vector3] = []
	for uv in polygon: top.append(uv_point(uv,spec.height))
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices = Geometry2D.triangulate_polygon(polygon)
	for i in range(0,indices.size(),3): triangle(tool,top[indices[i]],top[indices[i+1]],top[indices[i+2]],Vector3.UP)
	var mesh = tool.commit()
	var cover = MeshInstance3D.new()
	cover.name = "ShelterRoof"
	cover.mesh = mesh
	cover.material_override = surface(spec.color,spec.color)
	add_child(cover)
	shape_nodes.Shelter = cover
	var roof_body = StaticBody3D.new()
	roof_body.name = "ShelterRoofCollision"
	roof_body.collision_layer = 5
	var collision = CollisionShape3D.new()
	var shape = ConcavePolygonShape3D.new()
	shape.data = mesh.get_faces()
	shape.backface_collision = true
	collision.shape = shape
	roof_body.add_child(collision)
	add_child(roof_body)
	collision_bodies.append(roof_body)
	for i in range(top.size()):
		var j = (i+1)%top.size()
		var a = Vector3(top[i].x,0,top[i].z)
		var b = Vector3(top[j].x,0,top[j].z)
		if i == int(spec.door_edge[1]) and j == int(spec.door_edge[0]):
			var left = b.lerp(a,spec.door_interval[0])
			var right = b.lerp(a,spec.door_interval[1])
			wall_segment("ShelterFrontLeft",b,left,spec.height,0,0.15,cover.material_override)
			wall_segment("ShelterFrontRight",right,a,spec.height,0,0.15,cover.material_override)
			wall_segment("ShelterLintel",left,right,spec.height-spec.door_height,spec.door_height,0.15,cover.material_override)
		else: wall_segment("ShelterWall%d" % i,a,b,spec.height,0,0.15,cover.material_override)
	var d = Vector3(top[3].x,0,top[3].z)
	var c = Vector3(top[2].x,0,top[2].z)
	var center = (top[0]+top[1]+top[2]+top[3])*0.25
	var front = Vector3((c-d).z,0,-(c-d).x).normalized()
	if front.dot((c+d)*0.5-center) < 0: front *= -1
	var doorway = d.lerp(c,0.63)
	porch_point = doorway+front*1.1
	light_at(doorway+front*0.3+Vector3(0,2.6,0),1.3,4.2)

func wall_segment(id: String, a: Vector3, b: Vector3, height: float, bottom: float, thickness: float, material: Material) -> void:
	var item = block((a+b)*0.5+Vector3(0,bottom+height*0.5,0),Vector3(a.distance_to(b),height,thickness),material,true)
	item.name = id
	var edge = (b-a).normalized()
	item.basis = Basis(edge,Vector3.UP,edge.cross(Vector3.UP))
	shape_nodes[id] = item
	for child in item.get_children():
		if child is StaticBody3D:
			child.name = id+"Collision"
			collision_bodies.append(child)

func uv_point(uv: Vector2, height: float = 0) -> Vector3:
	var ray = projection.origin+projection.basis.x*((uv.x-0.5)*map_coverage.x)+projection.basis.y*((0.5-uv.y)*map_coverage.y)
	return Plane(Vector3.UP,height).intersects_ray(ray,-projection.basis.z)

func world_to_uv(point: Vector3) -> Vector2:
	var view = projection.affine_inverse()*point
	return Vector2(0.5+view.x/map_coverage.x,0.5-view.y/map_coverage.y)

func spawn_point() -> Vector3:
	return uv_point(Vector2(layout.spawn_uv[0],layout.spawn_uv[1]))+Vector3(0,0.12,0)

func prism(id: String, polygon: PackedVector2Array, height: float, material: Material) -> MeshInstance3D:
	var top: Array[Vector3] = []
	var bottom: Array[Vector3] = []
	var center = Vector3.ZERO
	for uv in polygon:
		var point = uv_point(uv,height)
		top.append(point)
		bottom.append(Vector3(point.x,0,point.z))
		center += point/float(polygon.size())
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices = Geometry2D.triangulate_polygon(polygon)
	for i in range(0,indices.size(),3): triangle(tool,top[indices[i]],top[indices[i+1]],top[indices[i+2]],Vector3.UP)
	for i in range(top.size()):
		var j = (i+1)%top.size()
		var edge = top[j]-top[i]
		var normal = Vector3(edge.z,0,-edge.x)
		if normal.dot((top[i]+top[j])*0.5-center) < 0: normal *= -1
		normal = normal.normalized()
		triangle(tool,bottom[i],bottom[j],top[j],normal)
		triangle(tool,bottom[i],top[j],top[i],normal)
	var item = MeshInstance3D.new()
	item.name = id
	item.mesh = tool.commit()
	item.material_override = material
	add_child(item)
	var points = PackedVector3Array()
	points.append_array(top)
	points.append_array(bottom)
	convex_collision(points,id+"Collision")
	return item

func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var vertices = [a,b,c] if (b-a).cross(c-a).dot(normal) < 0 else [a,c,b]
	for vertex in vertices:
		tool.set_normal(normal)
		tool.add_vertex(vertex)

func convex_collision(points: PackedVector3Array, id: String, light_occluder: bool = true) -> void:
	var body = StaticBody3D.new()
	body.name = id
	body.collision_layer = 5 if light_occluder else 1
	var collision = CollisionShape3D.new()
	var shape = ConvexPolygonShape3D.new()
	shape.points = points
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	collision_bodies.append(body)

func cylinder_collision(p: Vector3, radius: float, height: float) -> void:
	var body = StaticBody3D.new()
	body.collision_layer = 5
	body.position = p+Vector3(0,height*0.5,0)
	var collision = CollisionShape3D.new()
	var shape = CylinderShape3D.new()
	shape.height = height
	shape.radius = radius
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	collision_bodies.append(body)

func boundary(uv: Vector2, size: Vector3) -> void:
	var body = StaticBody3D.new()
	body.position = uv_point(uv)+Vector3(0,0.8,0)
	body.rotation.y = 0.22
	var collision = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func update_cutaway(_player_position: Vector3) -> void:
	pass # A painted exterior has a fixed roof; no unpainted interior is exposed.
