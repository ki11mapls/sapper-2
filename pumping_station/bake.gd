extends SceneTree

const Layout = preload("res://pumping_station/layout.gd")
const PATH := "res://pumping_station/"
const BRICK := Color("#88715a")
const MORTAR := Color("#9c917c")
const STEEL := Color("#414746")
const RUST := Color("#685647")
const CONCRETE := Color("#89877b")
const ROOF := Color("#a3a39a")
const WOOD := Color("#75644e")
const GLASS := Color("#303e3e")
const BLUE := Color("#526b70")
const OLIVE := Color("#5d6650")
const WATER_COLOR := Color("#32464a")
const GRID := 0.5
const BUILDING_FLOOR := Rect2(12,-24,28,18)

var plan := Layout.new()
var rng := RandomNumberGenerator.new()
var world: Node3D
var materials: Dictionary
var meshes: Dictionary
var modules: Dictionary
var footprints: Array[Dictionary] = []
var save_error := OK

func _initialize() -> void:
	rng.seed = 472031
	world = Node3D.new()
	world.name = "PumpingStationLevel"
	var terrain := group(world, "Terrain")
	ground(terrain)
	roads_and_fields()
	make_modules()
	station(group(world, "PumpingStation"))
	abandoned(group(world, "AbandonedArea"))
	marsh(group(world, "Swamp"))
	landscape(group(world, "Vegetation"))
	infrastructure(group(world, "UtilityInfrastructure"))
	gameplay(group(world, "Gameplay"))
	lighting(group(world, "Lighting"))
	review_cameras(group(world, "ReviewCameras"))
	world.set_meta("sectors", Layout.SECTORS)
	world.set_meta("footprints", footprints)
	save_scene(world, PATH + "level.tscn")
	print("PUMPING_STATION_BAKE ", error_string(save_error))
	world.free()
	quit(save_error)

func persist(resource: Resource, path: String, flags := 0) -> void:
	var result := ResourceSaver.save(resource,path,flags)
	if result == OK:
		resource.take_over_path(path)
	else:
		save_error = result
		push_error("%s / %s" % [path,error_string(result)])

func own(parent: Node, root: Node) -> void:
	for child in parent.get_children():
		child.owner = root
		if child.scene_file_path.is_empty(): own(child,root)

func save_scene(node: Node, path: String) -> PackedScene:
	own(node,node)
	var packed := PackedScene.new()
	var result := packed.pack(node)
	if result == OK: persist(packed,path)
	else: save_error = result
	return packed

func mat(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.96
		materials[color] = material
	return materials[color]

func group(parent: Node, label: String, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = pos
	parent.add_child(node,true)
	return node

func show_mesh(parent: Node3D, label: String, mesh: Mesh, pos: Vector3,
	color: Color, shape: Shape3D = null, angle := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat(color)
	node.position = pos
	node.rotation = angle
	parent.add_child(node,true)
	if shape != null:
		var body := StaticBody3D.new()
		body.name = "Collision"
		node.add_child(body)
		var hit := CollisionShape3D.new()
		hit.name = "Shape"
		hit.shape = shape
		body.add_child(hit)
	return node

func box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color,
	solid := false, angle := Vector3.ZERO) -> MeshInstance3D:
	if not meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		var shape := BoxShape3D.new()
		shape.size = size
		meshes[size] = [mesh,shape]
	return show_mesh(parent,label,meshes[size][0],pos,color,meshes[size][1] if solid else null,angle)

func round_part(parent: Node3D, label: String, pos: Vector3, radius: float, length: float,
	color: Color, top := -1.0, solid := false, sides := 12) -> MeshInstance3D:
	var top_radius := radius if top < 0 else top
	var key := [radius,length,top_radius,sides]
	if not meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = radius
		mesh.top_radius = top_radius
		mesh.height = length
		mesh.radial_segments = sides
		mesh.rings = 0
		var shape := CylinderShape3D.new()
		shape.radius = maxf(radius,top_radius)
		shape.height = length
		meshes[key] = [mesh,shape]
	return show_mesh(parent,label,meshes[key][0],pos,color,meshes[key][1] if solid else null)

func beam(parent: Node3D, label: String, a: Vector3, b: Vector3,
	width: float, color: Color, solid := false) -> MeshInstance3D:
	var node := box(parent,label,(a+b)*0.5,Vector3(width,a.distance_to(b),width),color,solid)
	node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return node

func pipe(parent: Node3D, a: Vector3, b: Vector3, radius: float,
	color := RUST, solid := false) -> void:
	var direction := (b-a).normalized()
	var node := round_part(parent,"Pipe",(a+b)*0.5,radius,a.distance_to(b),color,-1,solid)
	node.quaternion = Quaternion(Vector3.UP,direction)
	for endpoint in [a+direction*0.15,b-direction*0.15]:
		var collar := round_part(parent,"Flange",endpoint,radius*1.17,0.12,STEEL)
		collar.quaternion = node.quaternion

func patch(parent: Node3D, label: String, points: PackedVector3Array, color: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for p in [points[0],points[i],points[i+1]]: surface.add_vertex(p)
	surface.generate_normals()
	show_mesh(parent,label,surface.commit(),Vector3.ZERO,color)

func ground(parent: Node3D) -> void:
	var cols := int(Layout.SIZE.x/GRID)+1
	var rows := int(Layout.SIZE.y/GRID)+1
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	points.resize(cols*rows)
	colors.resize(cols*rows)
	normals.resize(cols*rows)
	for row in rows:
		for col in cols:
			var p := Vector2(col,row)*GRID-Layout.SIZE*0.5
			var bank := plan.banks(p)
			var road := plan.road_data(p)
			var h := plan.height(p,road.x,bank)
			var index := row*cols+col
			points[index] = Vector3(p.x,h,p.y)
			colors[index] = earth_color(p,road,bank)
	for row in rows:
		for col in cols:
			var index := row*cols+col
			var dx := points[row*cols+mini(col+1,cols-1)]-points[row*cols+maxi(col-1,0)]
			var dz := points[mini(row+1,rows-1)*cols+col]-points[maxi(row-1,0)*cols+col]
			normals[index] = dz.cross(dx).normalized()
			if row == rows-1 or col == cols-1: continue
			indices.append_array(PackedInt32Array([index,index+1,index+cols,index+1,index+cols+1,index+cols]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var surface := StandardMaterial3D.new()
	surface.vertex_color_use_as_albedo = true
	surface.roughness = 1.0
	mesh.surface_set_material(0,surface)
	persist(mesh,PATH+"terrain_mesh.res",ResourceSaver.FLAG_COMPRESS)
	# Collision is sampled at 1 m and shares the visible terrain's coordinates.
	var shape := HeightMapShape3D.new()
	shape.map_width = 181
	shape.map_depth = 161
	var heights := PackedFloat32Array()
	for z in range(0,rows,2):
		for x in range(0,cols,2): heights.append(points[z*cols+x].y)
	shape.map_data = heights
	persist(shape,PATH+"terrain_collision.res",ResourceSaver.FLAG_COMPRESS)
	var terrain := show_mesh(parent,"Ground",mesh,Vector3.ZERO,Color.WHITE,shape)
	terrain.material_override = null
	for boundary in [
		[Vector3(-90,0,0),Vector3(0.35,12,160)], [Vector3(90,0,0),Vector3(0.35,12,160)],
		[Vector3(0,0,-80),Vector3(180,12,0.35)], [Vector3(0,0,80),Vector3(180,12,0.35)]]:
		var limit := box(parent,"Boundary",boundary[0],boundary[1],OLIVE,true)
		limit.hide()

func earth_color(p: Vector2, road: Vector2, bank: float) -> Color:
	var speckle := rng.randf_range(-0.02,0.02)
	var mottling := sin(p.x*0.22)*cos(p.y*0.24)*0.5 + sin(p.dot(Vector2(0.61,0.35)))*0.15 + 0.5
	var color := Color("#676a4b").lerp(Color("#838268"),mottling)
	var warp := Vector2(sin(p.y*0.21)+sin(p.y*0.65)*0.43,cos(p.x*0.32))*1.45
	var field := Geometry2D.is_point_in_polygon(p+warp,plan.central_field)
	var north := Geometry2D.is_point_in_polygon(p+warp,plan.north_field)
	if north or field:
		var row := pow(0.5+0.5*cos(p.dot(Vector2(0.84,-0.61))*TAU/1.53 + sin(p.y*0.07)*0.46),3.0)
		var base := Color("#806e49") if north else Color("#876a50")
		color = base.lerp(base.lightened(0.16), row*0.9+mottling*0.12)
	if bank < 6.5:
		color = Color("#544e3f").lerp(color,smoothstep(-1,6.5,bank))
	var road_edge := road.x + 0.19*sin(p.x*1.2-p.y*0.8)
	if road_edge < 0.65:
		var rut := exp(-pow((road.y-0.58)*7.0,2.0))
		var dirt := Color("#a59476").lerp(Color("#857459"),rut*0.65+mottling*0.22)
		color = color.lerp(dirt,1.0-smoothstep(-0.30,0.65,road_edge))
	if Layout.YARD.has_point(p):
		var joint := minf(fposmod(p.x+1,3.0),fposmod(p.y+1,3.0))
		color = Color("#888982").lerp(Color("#666a56"),0.42 if joint < 0.1 else mottling*0.23)
		var border := minf(minf(p.x-Layout.YARD.position.x,Layout.YARD.end.x-p.x),
			minf(p.y-Layout.YARD.position.y,Layout.YARD.end.y-p.y))
		var stain := 0.46*pow(mottling,3.0) + maxf(0,1.0-border/2.5)*mottling*0.31
		color = color.lerp(OLIVE,stain)
	if BUILDING_FLOOR.has_point(p):
		var floor_joint := minf(fposmod(p.x,7.0),fposmod(p.y,6.0))
		color = Color("#797b74").lerp(Color("#555b57"),0.25 if floor_joint<0.1 else mottling*0.14)
	return color + Color(speckle,speckle,speckle,0)

func roads_and_fields() -> void:
	var roads := group(world,"Roads")
	for i in plan.roads.size():
		var names := ["WestRoad","NorthFork","StationApproach","FieldTrack"]
		var route := group(roads,names[i])
		var curve := Curve3D.new()
		for p in plan.roads[i]: curve.add_point(plan.at(p,0.04))
		var guide := Path3D.new()
		guide.name = "Centerline"
		guide.curve = curve
		route.add_child(guide)
	var fields := group(world,"AgriculturalFields")
	for data in [["NorthernField",Layout.FIELD_N],["StationFields",Layout.FIELD_C]]:
		var field := group(fields,data[0])
		var guide := Path3D.new()
		guide.name = "FieldBoundary"
		guide.curve = Curve3D.new()
		for p in data[1]+[data[1][0]]: guide.curve.add_point(plan.at(p,0.04))
		field.add_child(guide)
	# Low broken field fence follows the curved northern parcel.
	var p := plan.smooth([Vector2(-69,-74),Vector2(-58,-65),Vector2(-42,-61),
		Vector2(-31,-61),Vector2(-23,-65),Vector2(-18,-73),Vector2(-17,-80)],3)
	for i in p.size()-1:
		var a := plan.at(p[i])
		var b := plan.at(p[i+1])
		box(fields,"FieldPost",a+Vector3.UP*0.48,Vector3(0.16,0.96,0.16),WOOD,true)
		if i % 5 != 3:
			for y in [0.35,0.72]: beam(fields,"FieldRail",a+Vector3.UP*y,b+Vector3.UP*y,0.10,WOOD)

func make_modules() -> void:
	var root := Node3D.new()
	root.name = "Barrel"
	round_part(root,"Drum",Vector3(0,0.45,0),0.29,0.9,RUST,-1,true)
	for h in [0.08,0.32,0.68,0.88]:
		round_part(root,"Rim",Vector3(0,h,0),0.306,0.055,STEEL)
	round_part(root,"Bung",Vector3(0.13,0.91,0),0.044,0.025,STEEL)
	store_module(root)
	root = Node3D.new()
	root.name = "Pallet"
	for x in [-0.48,0.0,0.48]:
		box(root,"Runner",Vector3(x,0.07,0),Vector3(0.13,0.14,0.92),WOOD)
	for z in [-0.38,-0.19,0.0,0.19,0.38]:
		box(root,"Board",Vector3(0,0.17,z),Vector3(1.16,0.07,0.14),WOOD.lightened(0.1))
	store_module(root)
	root = Node3D.new()
	root.name = "Cabinet"
	box(root,"Plinth",Vector3(0,0.10,0),Vector3(1.03,0.2,0.66),CONCRETE,true)
	box(root,"Body",Vector3(0,0.79,0),Vector3(0.94,1.28,0.54),OLIVE,true)
	box(root,"Door",Vector3(0,0.8,0.295),Vector3(0.83,1.12,0.06),OLIVE.lightened(0.13))
	box(root,"Handle",Vector3(0.30,0.77,0.34),Vector3(0.055,0.16,0.045),STEEL)
	store_module(root)
	root = Node3D.new()
	root.name = "ReedClump"
	for i in 10:
		var a := Vector3(rng.randf_range(-0.33,0.33),0,rng.randf_range(-0.29,0.29))
		var b := a+Vector3(a.x*0.55,rng.randf_range(0.64,1.45),a.z*0.55)
		beam(root,"Stalk",a,b,0.037,Color("#8a7946").darkened(rng.randf_range(0,0.21)))
		beam(root,"Leaf",a.lerp(b,0.41),a.lerp(b,0.7)+Vector3(a.x*0.82,0.01,a.z*0.9),0.075,OLIVE)
		if i % 3 == 0: round_part(root,"SeedHead",b,0.048,0.19,WOOD,-1,false,5)
	store_module(root)
	root = Node3D.new()
	root.name = "Bush"
	for i in 5:
		var center := Vector3(rng.randf_range(-0.62,0.62),rng.randf_range(0.28,0.62),rng.randf_range(-0.55,0.55))
		foliage(root,center,rng.randf_range(0.36,0.62),Color("#76784b").darkened(i*0.045))
	store_module(root)

func store_module(root: Node3D) -> void:
	var label := String(root.name)
	modules[label] = save_scene(root,PATH+"modules/"+label.to_snake_case()+".tscn")
	root.free()

func module(parent: Node3D, kind: String, pos: Vector3, angle := 0.0, factor := 1.0) -> Node3D:
	var node: Node3D = modules[kind].instantiate()
	node.position = pos
	node.rotation.y = angle
	node.scale = Vector3.ONE*factor
	parent.add_child(node,true)
	return node

func foliage(parent: Node3D, center: Vector3, radius: float, color: Color) -> void:
	if not meshes.has(radius):
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius*1.7
		mesh.radial_segments = 7
		mesh.rings = 3
		meshes[radius] = mesh
	show_mesh(parent,"Canopy",meshes[radius],center,color)

func station(parent: Node3D) -> void:
	var building := group(parent,"MainBuilding",Vector3(26,Layout.DATUM,-15))
	footprints.append({"rect":BUILDING_FLOOR})
	box(building,"Foundation",Vector3(0,-0.20,0),Vector3(28.3,0.34,18.3),CONCRETE,true)
	for z in [-9.0,9.0]:
		for bay in [Vector2(-11.5,5),Vector2(-6,6),Vector2(-0.5,5),Vector2(5,6),Vector2(11,6)]:
			facade_bay(building,bay.x,z,bay.y,z > 0 and bay.x == -6.0)
	for x in [-13.84,13.84]:
		box(building,"EndWall",Vector3(x,2.38,0),Vector3(0.32,4.76,18),BRICK,true)
		var tri := PackedVector3Array([Vector3(x,4.76,-9),Vector3(x,6.58,0),Vector3(x,4.76,9)])
		if x > 0: tri.reverse()
		patch(building,"Gable",tri,MORTAR)
	var cover := group(building,"RoofAssembly")
	for side in [-1,1]:
		var angle := Vector3(side*0.193,0,0)
		box(cover,"RoofSlope",Vector3(0,5.67,side*4.68),Vector3(28.85,0.17,9.55),ROOF,true,angle)
		for i in 35:
			var x := -14.1+i*0.83
			var seam := box(cover,"StandingSeam",Vector3(x,5.805,side*4.68),Vector3(0.085,0.063,9.46),ROOF.darkened(0.09),false,angle)
			seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box(cover,"Gutter",Vector3(0,4.72,side*9.39),Vector3(28.9,0.15,0.18),STEEL)
	box(cover,"RidgeCap",Vector3(0,6.65,0),Vector3(28.9,0.18,0.35),ROOF.lightened(0.09))
	pipe(cover,Vector3(8,5.55,3.8),Vector3(8,9.18,3.8),0.52,STEEL)
	round_part(cover,"FlueCap",Vector3(8,9.26,3.8),0.66,0.14,RUST)
	box(cover,"RoofVent",Vector3(-1,5.63,5.75),Vector3(2.2,0.4,1.52),STEEL)
	for x in [-12.5,11.8]: pipe(building,Vector3(x,0.4,9.26),Vector3(x,4.62,9.26),0.10,STEEL)
	var annex := group(building,"TechnicalAnnex",Vector3(-16.15,0,-0.8))
	box(annex,"Masonry",Vector3(0,1.52,0),Vector3(4.0,3.04,7),MORTAR,true)
	box(annex,"LeanTo",Vector3(0,3.15,0),Vector3(4.5,0.16,7.45),ROOF,false,Vector3(0,0,0.12))
	box(annex,"ServiceDoor",Vector3(0,1.12,3.54),Vector3(1.17,2.25,0.11),BLUE)
	for slot in 7: box(annex,"Louvre",Vector3(-2.04,1.46+slot*0.15,0),Vector3(0.11,0.065,1.8),STEEL)
	pipe(annex,Vector3(-2.24,2.0,-2.1),Vector3(-2.24,3.7,-2.1),0.19)
	for x in [1.5,8.0]:
		var equipment := group(building,"PumpTrain",Vector3(x,0,-2))
		box(equipment,"Plinth",Vector3(0,0.22,0),Vector3(3.2,0.44,2.0),CONCRETE,true)
		pipe(equipment,Vector3(-1.3,1.05,0),Vector3(1.3,1.05,0),0.64,BLUE,true)
		pipe(equipment,Vector3(0.8,0.75,0),Vector3(0.8,2.75,0),0.21,STEEL)
	for x in [-7.8,7.8]:
		box(building,"InteriorColumn",Vector3(x,2.35,-4.4),Vector3(0.35,4.7,0.35),STEEL,true)
		beam(building,"Truss",Vector3(x,4.62,-8.7),Vector3(x,4.62,8.7),0.18,STEEL)
		beam(building,"Rafter",Vector3(x,4.62,8.7),Vector3(x,6.42,0),0.16,STEEL)
		beam(building,"Rafter",Vector3(x,6.42,0),Vector3(x,4.62,-8.7),0.16,STEEL)
	tower(group(parent,"WaterTower",Vector3(51,Layout.DATUM,-34)))
	intake(group(parent,"Pipeline"),group(parent,"WaterIntake"))
	yard(group(parent,"IndustrialYard"))
	fence(group(parent,"Fences"))

func facade_bay(parent: Node3D, x: float, z: float, width: float, gate: bool) -> void:
	var opening := 4.1 if gate else 1.65
	var top := 3.56 if gate else 3.52
	var sill := 0.0 if gate else 2.08
	var wing := (width-opening)*0.5
	for side in [-1,1]:
		box(parent,"MasonryPier",Vector3(x+side*(opening+wing)*0.5,2.38,z),Vector3(wing,4.76,0.32),BRICK,true)
	box(parent,"Lintel",Vector3(x,(top+4.76)*0.5,z),Vector3(opening,4.76-top,0.32),MORTAR,true)
	if gate:
		for side in [-1,1]:
			var hinge := group(parent,"GateLeaf",Vector3(x+side*2.05,0,z+0.20))
			hinge.rotation.y = side*1.15
			box(hinge,"Panel",Vector3(-side*1.02,1.74,0),Vector3(2.04,3.46,0.13),BLUE,true)
			for y in [0.25,1.73,3.24]:
				box(hinge,"GateStiffener",Vector3(-side*1.02,y,0.1),Vector3(1.91,0.12,0.1),STEEL)
		return
	box(parent,"WindowSillWall",Vector3(x,sill*0.5,z),Vector3(opening,sill,0.32),BRICK,true)
	box(parent,"Glazing",Vector3(x,(sill+top)*0.5,z),Vector3(opening-0.18,top-sill-0.11,0.06),GLASS)
	for dx in [-0.8,0,0.8]:
		box(parent,"Mullion",Vector3(x+dx,(sill+top)*0.5,z),Vector3(0.076,top-sill,0.43),WOOD)
	for y in [sill,2.81,top]:
		box(parent,"WindowFrame",Vector3(x,y,z),Vector3(1.81,0.092,0.46),MORTAR)

func tower(parent: Node3D) -> void:
	var feet := [Vector2(-3.1,-3.1),Vector2(3.1,-3.1),Vector2(3.1,3.1),Vector2(-3.1,3.1)]
	for i in feet.size():
		var p: Vector2 = feet[i]
		var q: Vector2 = feet[(i+1)%feet.size()]
		box(parent,"Footing",Vector3(p.x,0.20,p.y),Vector3(1.08,0.4,1.08),CONCRETE,true)
		beam(parent,"MainLeg",Vector3(p.x,0.35,p.y),Vector3(p.x*0.8,12.4,p.y*0.8),0.31,STEEL,true)
		for j in 3:
			var y0 := 0.55+j*3.86
			var y1 := y0+3.86
			var a := Vector3(p.x*(1-y0/62),y0,p.y*(1-y0/62))
			var b := Vector3(q.x*(1-y0/62),y0,q.y*(1-y0/62))
			var c := Vector3(p.x*(1-y1/62),y1,p.y*(1-y1/62))
			var d := Vector3(q.x*(1-y1/62),y1,q.y*(1-y1/62))
			beam(parent,"CrossBrace",a,d,0.14,RUST)
			beam(parent,"CrossBrace",b,c,0.14,RUST)
			beam(parent,"Tie",c,d,0.20,STEEL)
	round_part(parent,"TankBottom",Vector3(0,11.95,0),2.3,0.8,RUST,3.63)
	round_part(parent,"TankShell",Vector3(0,14.18,0),3.63,3.7,BLUE,-1,true,24)
	for y in [12.35,13.50,14.75,15.98]:
		round_part(parent,"TankBand",Vector3(0,y,0),3.70,0.13,STEEL,-1,false,24)
	round_part(parent,"ConicalCap",Vector3(0,16.33,0),3.68,0.62,ROOF,0.8,false,24)
	round_part(parent,"Hatch",Vector3(0,16.69,0),0.63,0.16,STEEL)
	for i in 12:
		var a := i*TAU/12
		var r := Vector3(cos(a),0,sin(a))
		beam(parent,"TankSeam",r*3.64+Vector3.UP*12.44,r*3.64+Vector3.UP*15.90,0.056,STEEL)
		beam(parent,"CapSeam",r*3.60+Vector3.UP*16.08,r*0.82+Vector3.UP*16.63,0.065,RUST)
	ladder(parent,Vector3(3.48,0.1,1.7),15.9)
	pipe(parent,Vector3(-1.6,0.6,1.55),Vector3(-1.6,12.95,1.55),0.24,STEEL)
	pipe(parent,Vector3(-1.6,0.58,1.55),Vector3(-5.3,0.58,1.55),0.24,STEEL)

func ladder(parent: Node3D, start: Vector3, height: float) -> void:
	for side in [-0.30,0.30]:
		beam(parent,"LadderRail",start+Vector3(0,0,side),start+Vector3(0,height,side),0.065,STEEL)
	for i in int(height/0.32):
		var a := start+Vector3(0,i*0.32+0.21,-0.3)
		beam(parent,"Rung",a,a+Vector3(0,0,0.6),0.046,ROOF)

func intake(pipeline: Node3D, platform: Node3D) -> void:
	var route := [Vector3(40,3.1,-8),Vector3(65,3.1,-8),Vector3(67,3.06,-6.2),
		Vector3(67,3.06,5.3),Vector3(68.7,3.06,7),Vector3(74,3.06,7),
		Vector3(75.4,2.1,7),Vector3(75.4,-0.65,7)]
	for i in route.size()-1:
		pipe(pipeline,route[i],route[i+1],0.59,RUST,true)
		if i > 0: round_part(pipeline,"Elbow",route[i],0.65,0.73,RUST)
	for x in [44.5,51.5,59.5,65.8,71.5]:
		var z: float = -8.0 if x < 65 else (0.25 if x < 70 else 7.0)
		var p := plan.at(Vector2(x,z))
		box(pipeline,"PierFoot",p+Vector3.UP*0.16,Vector3(1.65,0.44,1.35),CONCRETE,true)
		var head := Vector3(x,2.48,z)
		beam(pipeline,"PipeSupport",p+Vector3.UP*0.13,head,0.36,STEEL,true)
		box(pipeline,"Saddle",head,Vector3(1.18,0.28,1.12),STEEL)
	for x in [74,77.5,84.0]:
		for z in [4.1,10.9]:
			box(platform,"Pile",Vector3(x,-0.72,z),Vector3(0.34,2.62,0.34),RUST,true)
	for data in [[Vector3(69.7,0.51,7.5),Vector3(11.9,0.18,2.7)],
		[Vector3(80,0.51,7.5),Vector3(10,0.18,8)]]:
		box(platform,"Deck",data[0],data[1],WOOD,true)
	for i in 30:
		var board := box(platform,"DeckBoard",Vector3(75.18+i*0.33,0.623,7.5),Vector3(0.30,0.025,7.88),WOOD.lightened(0.13 if i%4==0 else 0.03))
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for line in [[Vector3(63.8,0.6,6.13),Vector3(74.9,0.6,6.13)],
		[Vector3(63.8,0.6,8.87),Vector3(74.9,0.6,8.87)],
		[Vector3(75,0.6,3.5),Vector3(85,0.6,3.5)],
		[Vector3(85,0.6,3.5),Vector3(85,0.6,11.5)],
		[Vector3(85,0.6,11.5),Vector3(75,0.6,11.5)],
		[Vector3(75,0.6,11.5),Vector3(75,0.6,8.87)],
		[Vector3(75,0.6,3.5),Vector3(75,0.6,6.13)]]:
		railing(platform,line[0],line[1])
	box(platform,"ValveBody",Vector3(79.4,1.08,5.1),Vector3(1.65,0.89,1.25),BLUE,true)
	round_part(platform,"ValveWheel",Vector3(79.4,1.8,5.1),0.38,0.095,RUST)
	module(platform,"Cabinet",Vector3(82.8,0.6,9.7),PI/2)
	footprints.append({"rect":Rect2(75,3.5,10,8)})

func railing(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var count := ceili(a.distance_to(b)/2.5)
	for i in count+1:
		box(parent,"RailingPost",a.lerp(b,float(i)/count)+Vector3.UP*0.50,Vector3(0.075,1.0,0.075),STEEL)
	for y in [0.52,1.00]: beam(parent,"Guardrail",a+Vector3.UP*y,b+Vector3.UP*y,0.076,STEEL,true)

func yard(parent: Node3D) -> void:
	var shed := group(parent,"ElectricalShed",Vector3(5,Layout.DATUM,-37))
	box(shed,"Walls",Vector3(0,1.44,0),Vector3(6,2.88,5.3),MORTAR,true)
	box(shed,"Roof",Vector3(0,3.04,0),Vector3(6.52,0.16,5.85),ROOF,false,Vector3(0.12,0,0))
	box(shed,"Door",Vector3(-1,1.2,2.69),Vector3(1.3,2.33,0.08),STEEL)
	for x in [4.0,5.3,6.6]: module(parent,"Cabinet",Vector3(x,Layout.DATUM,-32.8))
	for p in [Vector2(15,-37),Vector2(33,-40),Vector2(31,1),Vector2(58,-13)]:
		for i in 6:
			module(parent,"Barrel",Vector3(p.x+(i%3)*0.70,Layout.DATUM,p.y+(i/3)*0.67),rng.randf()*TAU)
	for i in 2:
		pipe(parent,Vector3(53,1.85+Layout.DATUM,-21.5+i*2.5),
			Vector3(59.3,1.85+Layout.DATUM,-21.5+i*2.5),0.92,BLUE,true)
		for x in [54,58.4]:
			box(parent,"TankCradle",Vector3(x,1.18,-21.5+i*2.5),Vector3(0.45,1.14,1.9),CONCRETE,true)
	for p in [Vector2(3,8),Vector2(38,4),Vector2(54,10),Vector2(11,-28),Vector2(56,-28)]:
		var pos := Vector3(p.x,Layout.DATUM,p.y)
		module(parent,"Pallet",pos)
		box(parent,"Crate",pos+Vector3.UP*0.65,Vector3(1.04,0.91,0.82),WOOD,true)
		for x in [-0.35,0.35]:
			box(parent,"CrateCleat",pos+Vector3(x,0.66,0.44),Vector3(0.10,0.91,0.08),WOOD.lightened(0.16))
	for x in [46,47.25]: module(parent,"Cabinet",Vector3(x,Layout.DATUM,10.2),PI)
	for p in [Vector2(9,-38),Vector2(13,-36),Vector2(31,-39),Vector2(12,4),Vector2(55,8),Vector2(59,7.1)]:
		var pos := Vector3(p.x,Layout.DATUM,p.y)
		module(parent,"Pallet",pos,0.15)
		for i in 3:
			box(parent,"StackedCrates",pos+Vector3((i%2-0.5)*0.65,0.48+(0.53 if i==2 else 0.0),0),
				Vector3(0.60,0.52,0.81),WOOD.darkened(i*0.08),true)
	for p in [Vector2(-2,16),Vector2(5,-44),Vector2(40,-44),Vector2(62,-15),Vector2(56,17)]:
		module(parent,"Bush",plan.at(p),rng.randf()*TAU,0.58)
	footprints.append({"rect":Rect2(2,-39.65,6,5.3)})

func fence(parent: Node3D) -> void:
	var y := Layout.DATUM
	var sections := [
		[Vector3(-4,y,-46),Vector3(64,y,-46),false],
		[Vector3(-4,y,-46),Vector3(-4,y,19),true],
		[Vector3(64,y,-46),Vector3(64,y,6.12),true],
		[Vector3(64,y,8.88),Vector3(64,y,16),true],
		[Vector3(64,y,16),Vector3(61,y,19),true],
		[Vector3(-4,y,19),Vector3(14.3,y,19),false],
		[Vector3(19.7,y,19),Vector3(61,y,19),true]]
	for section in sections:
		var a: Vector3 = section[0]
		var b: Vector3 = section[1]
		var count := ceili(a.distance_to(b)/4.3)
		for i in count+1:
			var p := a.lerp(b,float(i)/count)
			box(parent,"FencePier",p+Vector3.UP*1.17,Vector3(0.47,2.34,0.47),CONCRETE,true)
			box(parent,"PierCap",p+Vector3.UP*2.36,Vector3(0.53,0.12,0.53),MORTAR)
			if i == count: continue
			var q := a.lerp(b,float(i+1)/count)
			if section[2] and i%5 != 2:
				panel(parent,p,q,0.09,1.86,0.22,CONCRETE,true)
				panel(parent,p,q,1.88,2.00,0.29,MORTAR,false)
			else:
				panel(parent,p,q,0.04,0.27,0.22,CONCRETE,true)
				metal_panel(parent,p,q)
	for side in [-1,1]:
		var a := Vector3(17+side*2.7,y,18.94)
		var b := a+Vector3(0,0,-2.52)
		metal_panel(parent,a,b)
		beam(parent,"GateBrace",a+Vector3.UP*0.38,b+Vector3.UP*2.0,0.1,STEEL)

func panel(parent: Node3D, a: Vector3, b: Vector3, low: float, high: float,
	thickness: float, color: Color, solid: bool) -> MeshInstance3D:
	var d := b-a
	return box(parent,"Panel",(a+b)*0.5+Vector3.UP*(low+high)*0.5,
		Vector3(d.length(),high-low,thickness),color,solid,Vector3(0,atan2(-d.z,d.x),0))

func metal_panel(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var hit := panel(parent,a,b,0.2,2.14,0.08,STEEL,true)
	hit.hide()
	for y in [0.27,1.12,2.08]: beam(parent,"SteelRail",a+Vector3.UP*y,b+Vector3.UP*y,0.075,STEEL)
	var bars := ceili(a.distance_to(b)/0.28)
	for i in bars:
		var p := a.lerp(b,(i+0.5)/bars)
		box(parent,"Picket",p+Vector3.UP*1.18,Vector3(0.05,1.8,0.05),STEEL)

func abandoned(parent: Node3D) -> void:
	var ruin := group(parent,"RooflessFarmhouse")
	footprints.append({"rect":Rect2(-66,-13,22,22)})
	for span in [
		[Vector2(-66,-13),Vector2(-62,-13),2.6], [Vector2(-60,-13),Vector2(-55,-13),2.1],
		[Vector2(-55,-13),Vector2(-52,-13),0.76], [Vector2(-52,-13),Vector2(-48,-13),2.9],
		[Vector2(-46,-13),Vector2(-44,-13),2.5], [Vector2(-44,-13),Vector2(-44,-5),2.8],
		[Vector2(-44,-5),Vector2(-44,-2),0.85], [Vector2(-44,-2),Vector2(-44,4),2.6],
		[Vector2(-44,5.9),Vector2(-44,9),1.32], [Vector2(-44,9),Vector2(-51,9),2.5],
		[Vector2(-54,9),Vector2(-59,9),1.98], [Vector2(-59,9),Vector2(-66,9),2.8],
		[Vector2(-66,9),Vector2(-66,4),2.5], [Vector2(-66,1),Vector2(-66,-3),1.07],
		[Vector2(-66,-3),Vector2(-66,-13),3.12], [Vector2(-57,-13),Vector2(-57,-5),2.1],
		[Vector2(-57,-2),Vector2(-57,2),1.3], [Vector2(-57,2),Vector2(-52,2),1.8],
		[Vector2(-49,2),Vector2(-44,2),1.83]]:
		broken_wall(ruin,span[0],span[1],span[2])
	# Window heads above the low sill sections leave actual openings.
	for span in [[Vector2(-55,-13),Vector2(-52,-13)],[Vector2(-44,-5),Vector2(-44,-2)]]:
		panel(ruin,plan.at(span[0]),plan.at(span[1]),2.08,2.50,0.47,MORTAR,true)
	for p in [Vector2(-64,-4),Vector2(-64,6),Vector2(-48,-9),Vector2(-56,10.6),Vector2(-47,7.3)]:
		rubble(ruin,p,8,1.75)
	for i in 7:
		var a := plan.at(Vector2(-65+rng.randf()*3,-6+rng.randf()*4),0.19)
		beam(ruin,"FallenRafter",a,a+Vector3(rng.randf_range(1.0,3.8),rng.randf_range(0.0,0.32),rng.randf_range(-2.2,2.2)),0.13,WOOD)
	module(ruin,"Pallet",plan.at(Vector2(-48,5.9)),0.28)
	for item in [[Vector2(-63,-32),0.13],[Vector2(-76,39),-0.18],[Vector2(-42,65),0.21]]:
		hut(parent,item[0],item[1])
	for p in [Vector2(-73,56),Vector2(-72.3,53.7),Vector2(-40,16),Vector2(-82,-64)]:
		var ring := group(parent,"ConcreteRing",plan.at(p))
		for i in 12:
			var a := i*TAU/12
			box(ring,"RingSection",Vector3(cos(a)*0.63,0.4,sin(a)*0.63),Vector3(0.21,0.8,0.344),CONCRETE,true,Vector3(0,-a,0))
	var cart := group(parent,"AbandonedFarmTrailer",plan.at(Vector2(-46,-30)))
	cart.rotation.y = -0.28
	for side in [-1,1]:
		var wheel := round_part(cart,"Wheel",Vector3(side*0.99,0.55,0.38),0.51,0.26,STEEL,-1,true)
		wheel.rotation.z = PI/2
		box(cart,"SideBoard",Vector3(side*0.78,1.06,0),Vector3(0.1,0.45,2.6),RUST)
	box(cart,"Flatbed",Vector3(0,0.78,0),Vector3(1.6,0.12,2.6),WOOD,true)
	beam(cart,"TowBar",Vector3(0,0.68,0.8),Vector3(0,0.29,2.3),0.12,RUST)
	for i in 7:
		var a := plan.at(Vector2(-71+i*1.52,-39-i*0.26))
		box(parent,"BrokenFencePost",a+Vector3.UP*0.55,Vector3(0.19,1.1,0.20),WOOD,true)
		if i%3!=2: beam(parent,"SurvivingRail",a+Vector3.UP*0.68,a+Vector3(1.64,0.72,-0.28),0.12,WOOD)
	for p in [Vector2(-70,-39),Vector2(-49,-29),Vector2(-57,20),Vector2(-72,31),Vector2(-38,72)]:
		rubble(parent,p,5,1.25)

func broken_wall(parent: Node3D, a: Vector2, b: Vector2, height: float) -> void:
	var count := ceili(a.distance_to(b)/1.52)
	for i in count:
		var p := a.lerp(b,float(i)/count)
		var q := a.lerp(b,float(i+1)/count)
		var y := plan.at(p.lerp(q,0.5)).y
		var start := Vector3(p.x,y,p.y)
		var end := Vector3(q.x,y,q.y)
		var top := height-rng.randf_range(0.02,0.36)
		panel(parent,start,end,-0.22,top,0.48,MORTAR.darkened(rng.randf_range(0.02,0.18)),true)
		for j in 3:
			var t := (j+0.5)/3.0
			var center := start.lerp(end,t)+Vector3.UP*(top+0.04)
			var d := end-start
			box(parent,"BrokenCourse",center,Vector3(d.length()/3.2,rng.randf_range(0.12,0.26),0.51),
				BRICK.lightened(rng.randf_range(0.03,0.2)),false,Vector3(0,atan2(-d.z,d.x),rng.randf_range(-0.12,0.12)))

func rubble(parent: Node3D, p: Vector2, count: int, spread: float) -> void:
	for i in count:
		var q := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.15,spread)
		var s := rng.randf_range(0.23,0.7)
		box(parent,"MasonryDebris",plan.at(q,s*0.22),Vector3(s,s*0.48,s*0.68),
			MORTAR.darkened(rng.randf_range(0.01,0.23)),s>0.60,Vector3(rng.randf()*0.22,rng.randf()*TAU,0.08))

func hut(parent: Node3D, p: Vector2, angle: float) -> void:
	var node := group(parent,"FarmOutbuilding",plan.at(p))
	node.rotation.y = angle
	box(node,"RearWall",Vector3(0,1.12,-2.15),Vector3(5.8,2.7,0.21),WOOD,true)
	for side in [-1,1]:
		box(node,"SideWall",Vector3(side*2.83,1.12,-0.2),Vector3(0.2,2.7,4.0),WOOD,true)
		box(node,"FrontWall",Vector3(side*1.86,1.04,2.1),Vector3(1.8,2.56,0.18),WOOD.darkened(0.13),true)
		for i in 9:
			box(node,"Siding",Vector3(side*2.96,1.1,-1.98+i*0.46),Vector3(0.07,2.63,0.28),WOOD.lightened(0.10))
	for i in 13:
		if i in [3,4,9,10]: continue
		var x := -2.99+i*0.50
		var color := ROOF.darkened(rng.randf_range(0.10,0.32))
		box(node,"RoofSheet",Vector3(x,2.82,-0.03),Vector3(0.49,0.085,5.07),color,false,Vector3(0.12,0,0))
	for x in [-2.4,-0.62,1.2,2.54]:
		beam(node,"ExposedRafter",Vector3(x,3.03,-2.5),Vector3(x,2.47,2.48),0.14,WOOD)
	footprints.append({"rect":Rect2(p-Vector2(2.8,2.1),Vector2(5.6,4.2))})

func marsh(parent: Node3D) -> void:
	var water := group(parent,"WaterSurfaces")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Small tiles extend just beneath the banks; visible contours are the
	# physical terrain/water intersection, with islands left by raised ground.
	for z in range(-80,80,2):
		for x in range(-30,90,2):
			var p := Vector2(x+1,z+1)
			if plan.banks(p)>3: continue
			var y := Layout.WATER
			for point in [Vector3(x,y,z),Vector3(x+2,y,z),Vector3(x,y,z+2),
				Vector3(x+2,y,z),Vector3(x+2,y,z+2),Vector3(x,y,z+2)]:
				surface.set_normal(Vector3.UP)
				surface.set_color(WATER_COLOR.lightened(0.035+sin(point.x*0.28+point.z*0.34)*cos(point.z*0.19)*0.018))
				surface.add_vertex(point)
	var water_mesh := surface.commit()
	var water_mat := mat(WATER_COLOR).duplicate() as StandardMaterial3D
	water_mat.albedo_color = Color.WHITE
	water_mat.vertex_color_use_as_albedo = true
	var lake := show_mesh(water,"MarshAndPools",water_mesh,Vector3.ZERO,Color.WHITE)
	lake.material_override = water_mat
	var plants := group(parent,"ReedsAndWetlandPlants")
	for i in 385:
		var p := Vector2(rng.randf_range(-23,89),rng.randf_range(-78,79))
		var bank := plan.banks(p)
		if not Layout.YARD.grow(6.0).has_point(p) and bank > -2.1 and bank < 3.9:
			for j in 3:
				var q := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.1,1.25)
				var pos := plan.at(q)
				pos.y = maxf(pos.y,Layout.WATER-0.21)
				module(plants,"ReedClump",pos,rng.randf()*TAU,rng.randf_range(0.62,1.34))
	for i in range(1,plan.shore.size(),3):
		var p := plan.shore[i]
		if p.x>87 or absf(p.y)>77 or (p.x>64 and absf(p.y-7.5)<6.5): continue
		var normal := (plan.shore[i]-plan.shore[i-1]).orthogonal().normalized()
		for j in 9:
			var q := p+normal*rng.randf_range(-2.9,1.8)+normal.orthogonal()*rng.randf_range(-2.4,2.4)
			var pos := plan.at(q)
			pos.y = maxf(pos.y,Layout.WATER-0.11)
			module(plants,"ReedClump",pos,rng.randf()*TAU,rng.randf_range(0.78,1.42))
	for patch_center in [Vector2(4,73),Vector2(59,51),Vector2(81,23),Vector2(75,73),Vector2(83,-15)]:
		for i in 13:
			var p: Vector2 = patch_center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.4,3.9)
			if plan.banks(p) < -0.46:
				round_part(plants,"FloatingLeaf",Vector3(p.x,Layout.WATER+0.019,p.y),
					[0.19,0.26,0.33][i%3],0.025,OLIVE.lightened(0.16),-1,false,7)
	for p in [Vector2(8,63),Vector2(68,58),Vector2(80,39),Vector2(82,-48),Vector2(-13,70)]:
		var start := plan.at(p,0.27)
		var end := plan.at(p+Vector2(3.2,3.7),0.36)
		beam(parent,"FallenTrunk",start,end,0.39,WOOD,true)
		beam(parent,"SnappedLimb",start.lerp(end,0.55),end+Vector3(-1.6,0.6,0),0.18,WOOD)

func landscape(parent: Node3D) -> void:
	var groves := [
		[Vector2(-80,-57),9.0,15], [Vector2(-48,-44),12.0,18], [Vector2(-74,1),8.0,11],
		[Vector2(-76,42),10.0,13], [Vector2(-33,64),12.0,19], [Vector2(-80,69),10.0,14],
		[Vector2(-4,-75),12.0,18], [Vector2(53,-62),8.0,12], [Vector2(-10,-20),6.0,9],
		[Vector2(54,34),7.0,12], [Vector2(72,-64),7.0,11], [Vector2(33,62),5.0,11]]
	for grove in groves:
		for i in int(grove[2]):
			var p: Vector2 = grove[0]+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*grove[1]
			if not plantable(p): continue
			if i%5 == 0: tree(parent,p,rng.randf_range(3.2,6.1),i%3==0)
			else: module(parent,"Bush",plan.at(p),rng.randf()*TAU,rng.randf_range(0.75,1.65))
	for p in [Vector2(-73,-9),Vector2(-67,29),Vector2(-51,-42),Vector2(-24,17),Vector2(-30,57),Vector2(-36,75)]:
		tree(parent,p,5.6,true)
	# Widely spaced scrub leaves the central field and play routes legible.
	for i in 160:
		var p := Vector2(rng.randf_range(-88,88),rng.randf_range(-78,78))
		if plantable(p) and (not Geometry2D.is_point_in_polygon(p,plan.central_field) or i%3==0):
			module(parent,"Bush",plan.at(p),rng.randf()*TAU,rng.randf_range(0.44,1.21))

func plantable(p: Vector2) -> bool:
	if absf(p.x)>88.7 or absf(p.y)>78.7 or plan.road_data(p).x<1.6 or plan.banks(p)<0.6: return false
	if Layout.YARD.grow(2.0).has_point(p): return false
	for footprint in footprints:
		if footprint.rect.grow(1.5).has_point(p): return false
	return true

func tree(parent: Node3D, p: Vector2, height: float, bare: bool) -> void:
	var root := group(parent,"BareTree" if bare else "Tree",plan.at(p))
	var crown := Vector3(0.36,height,0.19).rotated(Vector3.UP,rng.randf()*TAU)
	beam(root,"Trunk",Vector3.DOWN*0.12,crown,0.23,WOOD.darkened(0.22),true)
	for i in 5:
		var angle := i*TAU/5.0 + rng.randf()*0.36
		var reach := Vector3(cos(angle),0,sin(angle))*height*rng.randf_range(0.19,0.37)
		var end := crown*0.82+reach+Vector3.UP*rng.randf_range(-0.3,0.65)
		var color := Color("#6c7450").lightened(rng.randf_range(0.0,0.18))
		beam(root,"Branch",crown*rng.randf_range(0.45,0.62),end,0.11,WOOD.darkened(0.2))
		beam(root,"Twig",end.lerp(crown,0.23),end+reach.rotated(Vector3.UP,0.55)*0.48+Vector3.UP*0.55,0.065,WOOD)
		if not bare: foliage(root,end,height*rng.randf_range(0.20,0.29),color)
	if not bare: foliage(root,crown,height*0.32,OLIVE.lightened(0.11))

func infrastructure(parent: Node3D) -> void:
	var tops: Array[Vector3] = []
	for p in [Vector2(-54,57),Vector2(-40,24),Vector2(-34,4),
		Vector2(-39,-23),Vector2(-27,-44),Vector2(-9,-70)]:
		var foot := plan.at(p)
		var top := foot+Vector3(0.11,7.05,-0.10)
		beam(parent,"UtilityPole",foot-Vector3.UP*0.3,top,0.22,WOOD.darkened(0.24),true)
		box(parent,"Crossarm",top-Vector3.UP*0.19,Vector3(2.15,0.13,0.16),WOOD)
		for x in [-0.86,0,0.86]:
			round_part(parent,"Insulator",top+Vector3(x,-0.03,0),0.099,0.19,CONCRETE,-1,false,7)
		tops.append(top)
	for i in tops.size()-1:
		for x in [-0.86,0,0.86]:
			var a := tops[i]+Vector3(x,0.04,0)
			var b := tops[i+1]+Vector3(x,0.04,0)
			var previous := a
			for j in range(1,8):
				var t := j/7.0
				var next := a.lerp(b,t)-Vector3.UP*sin(t*PI)*a.distance_to(b)*0.041
				beam(parent,"OverheadCable",previous,next,0.041,STEEL)
				previous = next

func anchor(parent: Node3D, label: String, p: Vector2, lift := 0.0) -> void:
	var node := Marker3D.new()
	node.name = label
	node.position = plan.at(p,lift)
	parent.add_child(node,true)

func gameplay(parent: Node3D) -> void:
	var start := Vector2(-64.5,73.0)
	var objective := Vector2(26,9)
	anchor(parent,"Spawn",start,0.10)
	anchor(parent,"Objective",objective)
	var safe := group(parent,"TrainingSignals")
	for p in [Vector2(-62.8,69.8),Vector2(-58,57.4),Vector2(-41,45),
		Vector2(-45,-1),Vector2(7,28),Vector2(22,16)]:
		anchor(safe,"Signal",p)
	var zones := group(parent,"AbstractHazards")
	for p in [Vector2(-12,10),Vector2(-11,-28),Vector2(38,25),Vector2(47,-54),Vector2(58,28)]:
		anchor(zones,"Hazard",p)
	var warnings := group(parent,"WarningPosts")
	for p in [Vector2(-20,17),Vector2(-16,-24),Vector2(9,43),Vector2(50,30),
		Vector2(18,-58),Vector2(65,-54)]:
		var post := group(warnings,"WarningPost",plan.at(p))
		box(post,"Stem",Vector3(0,0.77,0),Vector3(0.085,1.54,0.085),STEEL)
		box(post,"WarningPlate",Vector3(0,1.4,0.08),Vector3(0.66,0.52,0.09),Color("#8d543c"))
		box(post,"Stripe",Vector3(0,1.42,0.135),Vector3(0.46,0.072,0.018),Color("#dac298"),false,Vector3(0,0,0.52))
	var control := group(parent,"ControlPoint",plan.at(objective))
	module(control,"Cabinet",Vector3(0.5,0,-0.9),0.0)
	box(control,"Instrument",Vector3(0.5,1.53,-0.9),Vector3(0.62,0.29,0.37),BLUE)
	box(control,"Indicator",Vector3(0.5,1.55,-0.70),Vector3(0.28,0.08,0.03),Color("#bcac70"))
	var sign := Label3D.new()
	sign.name = "ControlPointLabel"
	sign.text = "ЩИТ УПРАВЛЕНИЯ"
	sign.position = Vector3(0.5,2.1,-0.90)
	sign.font_size = 45
	sign.pixel_size = 0.005
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	control.add_child(sign)

func lighting(parent: Node3D) -> void:
	var sky_light := WorldEnvironment.new()
	sky_light.name = "AmbientLight"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#353d3c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d1d8da")
	environment.ambient_light_energy = 0.52
	sky_light.environment = environment
	parent.add_child(sky_light)
	var sun := DirectionalLight3D.new()
	sun.name = "AfternoonSun"
	sun.rotation_degrees = Vector3(-49,-39,0)
	sun.light_energy = 0.65
	sun.light_color = Color("#fff5e3")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 320
	parent.add_child(sun)

func review_camera(parent: Node3D, label: String, look: Vector3, offset: Vector3, size: float) -> void:
	var camera := Camera3D.new()
	camera.name = label
	camera.position = look+offset
	camera.basis = Basis.looking_at(-offset,Vector3.FORWARD if offset.x==0 and offset.z==0 else Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.far = 600
	parent.add_child(camera)

func review_cameras(parent: Node3D) -> void:
	review_camera(parent,"Plan",Vector3.ZERO,Vector3(0,190,0),172.5)
	review_camera(parent,"Overview",Vector3(0,1,1),Vector3(112,139,145),167)
	review_camera(parent,"Station",Vector3(32,3,-12),Vector3(75,77,83),67)
	review_camera(parent,"Ruins",Vector3(-61,1,0),Vector3(43,50,59),48)
	review_camera(parent,"Marsh",Vector3(52,0,48),Vector3(46,68,64),68)
