extends Node3D

@onready var player = $Player
@onready var camera: Camera3D = $Camera
@onready var station: Node3D = $Environment/Station
@onready var markers = $GameplayMarkers
var cutaway: Array[Node3D] = []
var trees: Array = []
var director
var indoors := false
var dialogue_zoom := 0.0
@export_range(0.5, 3.0, 0.05) var camera_zoom := 1.5
var view_distance := 5.0
var follow_speed := 14.0
@export_enum("Day","A","B","C") var lighting_preset := "C"
var evening := preload("res://station_sapper/evening.gd").new()

func _ready() -> void:
	player.camera = camera
	player.position = markers.get_node("MARKER_PLAYER_SPAWN").position + Vector3.UP * 0.05
	player.set_probe(player.position, false)
	var scans := preload("res://station_sapper/megascans.gd").new()
	var earth := scans.ground()
	for branch in [$Environment/Terrain, $Environment/Background]:
		for item: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
			if item.name != &"Watershed" and not item.name.begins_with("Valley"):
				continue
			assert(item.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
			item.set_surface_override_material(0, earth)
	for branch in [$Environment/River, $Environment/Background/BackgroundWater, $Environment/Background/BufferWater]:
		for water: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
			var mat := water.get_active_material(0).duplicate() as StandardMaterial3D
			mat.albedo_color = Color("465c54")
			mat.normal_enabled = true
			mat.normal_texture = preload("res://station_sapper/megascans/slate_Normal.jpg")
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(.15,.55,.55)
			mat.normal_scale = .19
			mat.roughness = .53
			water.material_override = mat
	cutaway.append(station.get_node("Roof"))
	for m in station.find_children("*","MeshInstance3D",true,false):
		var label: String = m.get_meta("source_name",str(m.name))
		if label.begins_with("South facade") or label.begins_with("East cable") or label.begins_with("Return wall_001") or label.begins_with("Main leaf") or label.begins_with("Service leaf"):
			cutaway.append(m)
	preload("res://station_sapper/physics.gd").build($Environment, $Collisions)
	scans.decorate($Environment)
	add_child(evening)
	for m in $Environment/Vegetation.find_children("Fir*","MeshInstance3D",true,false):
		trees.append(m)
	follow(true)
	print("Station v3 ready: ",markers.get_child_count()," markers, ",$Collisions.get_child_count()," shapes, ",cutaway.size()," cutaway nodes")

func _process(delta: float) -> void:
	follow(false,delta)

func follow(snap: bool, delta := 0.0) -> void:
	var p: Vector3 = player.position
	indoors = p.x > 146.85 and p.x < 159.15 and p.z < -102.4 and p.z > -112.1
	for part in cutaway:
		part.visible = not indoors
	if director and director.blend>0 and not snap: return
	var perspective := camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	var frame := (9.0 if indoors else 15.0) - dialogue_zoom
	var distance := view_distance * frame / 15.0 if perspective else 50.0
	var target := p + Vector3.UP * 0.9 + camera.basis.z * distance
	var weight := 1.0 if snap else 1.0 - exp(-follow_speed*delta)
	camera.position = camera.position.lerp(target, weight)
	var target_size := frame / camera_zoom
	camera.size = lerpf(camera.size, target_size, weight)
	if evening.preset!="Day":
		var env: Environment = evening.sky.environment
		var offset := distance - 50.0
		var fog_start := maxf(0.0,45.5+offset)
		if not is_equal_approx(env.fog_depth_begin,fog_start) or not is_equal_approx(env.fog_depth_end,evening.LOOKS[evening.preset][2]+offset):
			env.fog_depth_begin=fog_start
			env.fog_depth_end=evening.LOOKS[evening.preset][2]+offset
	for tree: MeshInstance3D in trees:
		var diff := tree.global_position - p
		var obscure := false
		if diff.length_squared() < 400 and diff.dot(camera.basis.z) > 0:
			var local := diff * camera.basis
			var bounds := tree.get_aabb()
			obscure = absf(local.x) < bounds.size.x * tree.scale.x * 0.54 + 0.35 and local.y < 1.55 and local.y + bounds.size.y*tree.scale.y*0.75 > 0
		tree.visible = not obscure
