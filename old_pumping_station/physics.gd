extends RefCounted

var body: StaticBody3D

static func build(env: Node3D, target: StaticBody3D) -> void:
	var builder = load("res://old_pumping_station/physics.gd").new()
	builder.body = target
	builder.bake(env)

func shape(resource: Shape3D, xform: Transform3D, label: String) -> void:
	var node := CollisionShape3D.new()
	node.shape = resource
	node.transform = xform
	node.name = label
	body.add_child(node)

# Coordinates below follow the Blender plan, in metres above the yard.
func box(x: float, y: float, z: float, w: float, d: float, h: float, label := "Station", pitch := 0.0) -> void:
	var b := BoxShape3D.new()
	b.size = Vector3(w,h,d)
	shape(b,Transform3D(Basis(Vector3.RIGHT,pitch),Vector3(x,z,-y)),label)

func bake(env: Node3D) -> void:
	var ground: MeshInstance3D = env.get_node("Terrain").find_children("*","MeshInstance3D",true,false)[0]
	shape(ground.mesh.create_trimesh_shape(),ground.global_transform,"Watershed")
	# Concave static surfaces only for major stones, ruins and the road closure.
	var faces := PackedVector3Array()
	for group in ["Rocks","Terraces","Ruins","Vehicles"]:
		for m: MeshInstance3D in env.get_node(group).find_children("*","MeshInstance3D",true,false):
			if group == "Rocks" and m.get_aabb().size.x < 1.45:
				continue
			if group == "Vehicles" and not (m.name.begins_with("Rockfall") or m.name.begins_with("Recovery")):
				continue
			faces.append_array(m.global_transform * m.mesh.get_faces())
	var rocks := ConcavePolygonShape3D.new()
	rocks.set_faces(faces)
	shape(rocks,Transform3D.IDENTITY,"Outcrops")
	for trunk: MeshInstance3D in env.get_node("Vegetation").find_children("Trunk*","MeshInstance3D",true,false):
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.21
		cyl.height = 4
		shape(cyl,Transform3D(Basis.IDENTITY,trunk.global_position+Vector3.UP*2),"Tree")
	box(23,17,2,4.52,2.1,2.13,"Van")
	for x in [-0.25,200.25]:
		box(x,70,20,0.5,141,80,"Boundary")
	for y in [-0.25,140.25]:
		box(100,y,20,200,0.5,80,"Boundary")
	# Keep the river outside the walkable area.
	for i in range(110,200,2):
		var a := 0.59*(i-122)-3*sin(i*0.12)
		var b := 0.59*(i-120)-3*sin((i+2)*0.12)
		var bank := BoxShape3D.new()
		bank.size = Vector3(3.2,6,9)
		shape(bank,Transform3D(Basis(Vector3.UP,atan2(b-a,2.0)),Vector3(i+1,0,-(a+b)*0.5)),"Bank")
	# Fence spans leave both gates clear.
	for x in [131,171]:
		box(x,106,31,0.17,35,2.3,"Fence")
	for span in [[131,141,88.5],[146,171,88.5],[131,138,123.5],[144,171,123.5]]:
		box((span[0]+span[1])*0.5,span[2],31,span[1]-span[0],0.17,2.3,"Fence")
	box(136,99,31.6,5.1,6.2,3.3,"Store")
	box(144,96,30.65,2.62,0.6,1.05,"Bench")
	box(144,109,30.55,1.84,5,1.1,"Stock")
	# Narrow foundation and inclined sill give the capsule a continuous entrance.
	box(151,106,30.0,39.8,34.8,0.096,"Yard")
	box(153,108,30.15,12,8,0.3,"Floor")
	box(153,103.3,30.15,2.7,1.5,0.30,"Landing")
	box(153,102.2,30.07,2.7,0.92,0.18,"Ramp",0.31)
	for x in [147.18,158.82]:
		box(x,108,32,0.36,8,4)
	box(153,111.82,32,12,0.36,4)
	for x in [149.59,156.41]:
		box(x,104.18,32,5.18,0.36,4)
	box(149,108,32,3.5,0.16,4)
	for y in [104.98,111.02]:
		box(150.78,y,32,0.18,1.29,4)
	box(150.78,108,32,0.18,2.62,4)
	for x in [153.65,157.25]:
		box(x,108,31.1,1.56,3.54,1.75,"Pump")
	box(155.5,110.98,31.3,6,0.48,1,"Header")
	box(148.7,110.97,31.4,2.75,1,2.5,"Switchgear")
	box(148.67,105,30.74,2.35,0.86,0.9,"Desk")
	box(149.21,107.44,31,1.59,0.76,1.6,"Console")
	box(147.83,107.45,31,0.84,0.73,2.3,"Cupboard")
	for branch in ["Doors","Props","Pipework","Yard","OperatorRoom"]:
		for m: MeshInstance3D in env.get_node("Station/"+branch).find_children("*","MeshInstance3D",true,false):
			var label: String = m.get_meta("source_name",str(m.name))
			if label.begins_with("Reservoir"):
				var tank := CylinderShape3D.new()
				tank.radius = 2.45
				tank.height = 7
				shape(tank,Transform3D(Basis.IDENTITY,m.global_position+Vector3.UP*3.5),"Tank")
			elif label.begins_with("Exterior mains"):
				shape(m.mesh.create_trimesh_shape(),m.global_transform,"Mains")
			elif branch=="Doors" or label.begins_with("Drum") or label.begins_with("Freight") or label.begins_with("Chair") or label.begins_with("Pole light"):
				var bb := m.get_aabb()
				var proxy := BoxShape3D.new()
				proxy.size = bb.size
				shape(proxy,m.global_transform * Transform3D(Basis.IDENTITY,bb.get_center()),"Prop")

