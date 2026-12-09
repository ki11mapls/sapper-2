extends "res://experiments/painted_map/proxy_world.gd"
## Reconstruct the approved image in its original camera, then overpaint the models.

func read_layout() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://experiments/modelled_map/layout.json"))

func build() -> void:
	super.build()
	detail_shelter()
	detail_truck()
	detail_bench()
	detail_pallet()
	detail_props()
	build_markers()
	build_forest()
	build_terrain()
	collision_bodies.clear()
	for body in find_children("*","StaticBody3D",true,false):
		if body.get_parent() is MeshInstance3D: body.collision_layer = 5
		if not collision_bodies.has(body): collision_bodies.append(body)

func roof_points(id: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for value in layout.proxies:
		if value.name != id: continue
		for uv in value.roof_uv: points.append(uv_point(Vector2(uv[0],uv[1]),value.height))
	return points

func model_group(id: String) -> Node3D:
	var group = Node3D.new()
	group.name = id
	add_child(group)
	return group

func rail(a: Vector3, b: Vector3, height: float, thickness: float, material: Material, parent: Node3D) -> MeshInstance3D:
	var item = block((a+b)*0.5,Vector3(a.distance_to(b),height,thickness),material,false,parent)
	var edge = (b-a).normalized()
	item.basis = Basis(edge,Vector3.UP,edge.cross(Vector3.UP))
	return item

func detail_shelter() -> void:
	var group = model_group("PumpStationDetails")
	var top = roof_points("Shelter")
	var metal = surface("5f6666","5f6666")
	for i in range(25):
		var t = (float(i)+0.5)/25.0
		beam(top[0].lerp(top[1],t)+Vector3.UP*0.02,top[3].lerp(top[2],t)+Vector3.UP*0.02,0.018,metal,group)
	for i in range(4): beam(top[i],top[(i+1)%4],0.055,metal,group)
	var d = Vector3(top[3].x,0,top[3].z)
	var c = Vector3(top[2].x,0,top[2].z)
	var forward = (c-d).cross(Vector3.UP).normalized()
	if forward.dot((c+d)*0.5-(top[0]+top[1]+top[2]+top[3])*0.25) < 0: forward *= -1
	var a = d.lerp(c,0.055)+Vector3.UP*3.15+forward*0.1
	var b = d.lerp(c,0.29)+Vector3.UP*3.15+forward*0.1
	rail(a,b,1.6,0.06,surface("182b32","182b32"),group)
	for t in [0.0,0.5,1.0]:
		var p = a.lerp(b,t)
		beam(p-Vector3.UP*0.8,p+Vector3.UP*0.8,0.035,metal,group)
	beam(a,b,0.035,metal,group)
	for t in layout.proxies[0].door_interval:
		var p = d.lerp(c,t)+forward*0.12
		beam(p,p+Vector3.UP*layout.proxies[0].door_height,0.055,metal,group)
	var pipe = d.lerp(c,0.63)-forward*0.55
	beam(pipe+Vector3.UP*0.1,pipe+Vector3.UP*2.4,0.16,metal,group)
	beam(pipe+Vector3.UP*2.4,pipe+Vector3.UP*2.4-forward*1.2,0.16,metal,group)

func detail_truck() -> void:
	var group = model_group("TruckDetails")
	var cargo = roof_points("TruckCargo")
	var cab = roof_points("TruckCab")
	var hood = roof_points("TruckHood")
	var green = surface("4c5746","4c5746")
	var iron = surface("3d494a","3d494a")
	shape_nodes.TruckCargo.visible = false
	for i in range(4):
		var j = (i+1)%4
		for y in [1.25,1.65,2.05,2.4]:
			rail(Vector3(cargo[i].x,y,cargo[i].z),Vector3(cargo[j].x,y,cargo[j].z),0.24,0.1,green,group)
		beam(Vector3(cargo[i].x,1.05,cargo[i].z),cargo[i],0.065,iron,group)
	for i in range(9):
		var t = (float(i)+0.5)/9.0
		var a = cargo[0].lerp(cargo[1],t)
		var b = cargo[3].lerp(cargo[2],t)
		a.y = 1.07
		b.y = 1.07
		beam(a,b,0.09,surface("625b43","625b43"),group)
	var cab_center = (cab[0]+cab[1]+cab[2]+cab[3])*0.25
	for edge in [[3,2],[0,3]]:
		var a = cab[edge[0]]
		var b = cab[edge[1]]
		var outside = Vector3((b-a).z,0,-(b-a).x).normalized()*0.04
		if outside.dot((a+b)*0.5-cab_center) < 0: outside *= -1
		rail(a-Vector3.UP*0.65+outside,b-Vector3.UP*0.65+outside,0.82,0.04,surface("1d333e","1d333e"),group)
		beam(a.lerp(b,0.5)-Vector3.UP*0.18+outside,a.lerp(b,0.5)-Vector3.UP*1.06+outside,0.035,iron,group)
	for i in range(4): beam(hood[i],hood[(i+1)%4],0.025,green,group)
	# Connect the bed, cabin and bonnet on a common chassis inside their silhouette.
	for pair in [[cargo[0],cab[0]],[cargo[3],hood[3]],[cargo[1],cab[1]],[cab[2],hood[2]]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		a.y = 0.72
		b.y = 0.72
		rail(a,b,0.22,0.16,iron,group)
	for t in [0.12,0.88]:
		var p = hood[3].lerp(hood[2],t)
		p.y = 1.23
		var lamp_mesh = SphereMesh.new()
		lamp_mesh.radius = 0.12
		lamp_mesh.height = 0.24
		var lamp = MeshInstance3D.new()
		lamp.mesh = lamp_mesh
		lamp.position = p
		lamp.material_override = surface("a5b3ae","a5b3ae")
		group.add_child(lamp)
	for y in [0.72,0.92,1.12,1.32]:
		rail(Vector3(hood[3].x,y,hood[3].z),Vector3(hood[2].x,y,hood[2].z),0.07,0.09,iron,group)
	rail(Vector3(hood[3].x,0.45,hood[3].z),Vector3(hood[2].x,0.45,hood[2].z),0.18,0.3,iron,group)
	# Tyre centres and projected axle angle are measured in the approved image.
	for mesh in get_children():
		if mesh is MeshInstance3D and mesh.mesh is CylinderMesh and is_equal_approx(mesh.mesh.bottom_radius,0.46): mesh.free()
	for value in [{"uv":Vector2(1208.0/1672,262.0/941),"r":0.50},{"uv":Vector2(1358.0/1672,289.0/941),"r":0.65}]:
		# The authored picture uses almost vertical ellipses for the tyre faces.
		# A fitted volume preserves that silhouette in this fixed 2.5D camera.
		var p = uv_point(value.uv,value.r*projection.basis.y.y)
		var tyre = column(p,value.r,0.30,surface("1b2528","1b2528"),16,group)
		tyre.basis = Basis(projection.basis.x*0.73,projection.basis.z,-projection.basis.y)
		var hub = column(p+projection.basis.z*0.17,value.r*0.48,0.035,green,12,group)
		hub.basis = tyre.basis
		var body = StaticBody3D.new()
		body.name = "TyreCollision"
		body.collision_layer = 5
		var collision = CollisionShape3D.new()
		var shape = CylinderShape3D.new()
		shape.radius = value.r
		shape.height = 0.30
		collision.shape = shape
		body.add_child(collision)
		tyre.add_child(body)

func detail_bench() -> void:
	var group = model_group("BenchDetails")
	var points = roof_points("BenchSeat")
	shape_nodes.BenchSeat.visible = false
	for i in range(4):
		var t = (float(i)+0.5)/4.0
		rail(points[0].lerp(points[3],t),points[1].lerp(points[2],t),0.09,0.17,surface("716349","716349"),group)
	for uv in [Vector2(0.14,0.15),Vector2(0.86,0.15),Vector2(0.14,0.85),Vector2(0.86,0.85)]:
		var p = points[0].lerp(points[1],uv.x).lerp(points[3].lerp(points[2],uv.x),uv.y)
		beam(Vector3(p.x,0,p.z),p,0.065,surface("3b443f","3b443f"),group)

func detail_pallet() -> void:
	var panel: MeshInstance3D = shape_nodes.Pallet
	panel.visible = false
	var group = model_group("PalletDetails")
	group.transform = panel.transform
	var width = panel.mesh.size.x
	for x in [-0.35,0.35]: block(Vector3(x*width,0,-0.07),Vector3(0.10,1.8,0.16),surface("635b47","635b47"),false,group)
	for i in range(6): block(Vector3(0,-0.78+i*0.30,0.06),Vector3(width,0.18,0.10),surface("75674c","75674c"),false,group)

func detail_props() -> void:
	var group = model_group("SmallPropDetails")
	var sign: Node3D = shape_nodes.WarningSign
	for x in [-0.35,0.35]:
		var p = sign.position+sign.basis.x*x*sign.mesh.size.x
		beam(Vector3(p.x,0,p.z),p,0.055,surface("4f5447","4f5447"),group)
	for value in layout.crates:
		var points: Array[Vector3] = []
		for uv in value.roof_uv: points.append(uv_point(Vector2(uv[0],uv[1]),value.height))
		for i in range(4):
			beam(points[i],points[(i+1)%4],0.025,surface("484c3e","484c3e"),group)
			beam(Vector3(points[i].x,0,points[i].z),points[i],0.025,surface("484c3e","484c3e"),group)

func build_markers() -> void:
	var group = model_group("RouteMarkers")
	var positions: Array[Vector3] = []
	for uv in [Vector2(0.533,0.839),Vector2(0.626,0.718),Vector2(0.714,0.641),Vector2(0.815,0.550),Vector2(0.879,0.450),Vector2(0.886,0.376)]: positions.append(uv_point(uv))
	for i in range(positions.size()):
		var p = positions[i]
		beam(p,p+Vector3.UP*1.6,0.025,surface("71634b","71634b"),group)
		var flag_mesh = block(p+Vector3(0.14,1.43,0),Vector3(0.33,0.25,0.015),surface("a54235","a54235") if i%2 == 0 else surface("c1bc9a","c1bc9a"),false,group)
		flag_mesh.rotation.y = 0.22
		if i > 0: beam(positions[i-1]+Vector3.UP*1.15,p+Vector3.UP*1.15,0.014,surface("934034","934034"),group)

func build_forest() -> void:
	var group = model_group("ForestVolumes")
	for mesh in get_children():
		if mesh is MeshInstance3D and mesh.mesh is CylinderMesh and is_equal_approx(mesh.mesh.height,5.2): mesh.visible = false
	for item in [{"root":Vector2(0.077,0.648),"top":Vector2(0.10,-0.03),"h":14.0},{"root":Vector2(0.463,0.318),"top":Vector2(0.470,-0.03),"h":7.0},{"root":Vector2(0.632,0.218),"top":Vector2(0.622,-0.04),"h":5.3},{"root":Vector2(0.987,0.866),"top":Vector2(0.990,0.15),"h":15.0}]:
		beam(uv_point(item.root),uv_point(item.top,item.h),0.14,surface("a9ac9c","a9ac9c"),group)
	for uv in [Vector2(0.025,0.03),Vector2(0.10,0.02),Vector2(0.18,0.01),Vector2(0.40,0.01),Vector2(0.54,0.03),Vector2(0.72,0.01),Vector2(0.91,0.04),Vector2(0.99,0.08),Vector2(0.99,0.30),Vector2(0.99,0.55),Vector2(0.99,0.79),Vector2(0.975,0.98)]:
		var mesh = SphereMesh.new()
		mesh.radius = 1
		mesh.height = 2
		mesh.radial_segments = 9
		mesh.rings = 4
		var crown = MeshInstance3D.new()
		crown.mesh = mesh
		crown.material_override = surface("364536","364536")
		crown.position = uv_point(uv,6.0)
		crown.scale = Vector3(1.25,0.6,1)
		group.add_child(crown)

func uv_surface(points: Array, height: float, color: String, parent: Node3D) -> void:
	var polygon = PackedVector2Array()
	for p in points: polygon.append(Vector2(p[0],p[1]))
	var indices = Geometry2D.triangulate_polygon(polygon)
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3): triangle(tool,uv_point(polygon[indices[i]],height),uv_point(polygon[indices[i+1]],height),uv_point(polygon[indices[i+2]],height),Vector3.UP)
	var item = MeshInstance3D.new()
	item.mesh = tool.commit()
	item.material_override = surface(color,color)
	parent.add_child(item)

func build_terrain() -> void:
	var group = model_group("TerrainMaterials")
	uv_surface([[0,0.34],[0.125,0.36],[0.24,0.6],[0.293,0.93],[0.25,1],[0,1]],0.015,"263f47",group)
	uv_surface([[0.39,1],[0.49,1],[0.49,0.82],[0.62,0.65],[0.78,0.48],[0.75,0.34],[0.47,0.34],[0.29,0.39],[0.28,0.46],[0.38,0.52],[0.45,0.65],[0.45,0.76]],0.018,"514f42",group)
	for i in range(30):
		var t = float(i)/29.0
		var p = uv_point(Vector2(0.12+0.14*t,0.38+0.56*t))
		for j in range(3): beam(p+Vector3(j*0.06,0,0),p+Vector3(j*0.06,0.75+0.12*(i%4),0.06),0.014,surface("696b44","696b44"),group)
