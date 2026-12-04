extends FieldWorld
## Candidate assembly: every visible surface and prop uses generated raster art.
const BASE = "res://assets/art_tests/sandbox_02/environment_001/"
var art: Dictionary = {}
var payloads: Dictionary = {}
var placements: Dictionary = {}
var ground_polygons: Array[Node2D] = []

func _ready() -> void:
	y_sort_enabled = true
	if FileAccess.file_exists(BASE+"placement-metadata.json"):
		placements = JSON.parse_string(FileAccess.get_file_as_string(BASE+"placement-metadata.json"))
	var index: Array = JSON.parse_string(FileAccess.get_file_as_string(BASE + "environment-index.json"))
	assert(index.size() == 11, "Complete eleven-asset candidate pack is required")
	for entry in index:
		art[entry.key] = load(entry.path)
		payloads[entry.key] = entry.payload

func build_swamp() -> void:
	# No prototype trees, primitive props, missions, or operational collision authored here.
	interactables = {}
	objects = []
	obstacles = []
	water = []
	scenery = []
	# Hand-placed level geometry carries painted textures, not solid-color art.
	textured_ground("mud", PackedVector2Array([
		Vector2(385,750),Vector2(473,746),Vector2(487,815),Vector2(462,858),
		Vector2(492,909),Vector2(475,950),Vector2(499,1009),Vector2(459,1042),
		Vector2(444,1089),Vector2(475,1133),Vector2(448,1235),Vector2(335,1240),
		Vector2(357,1159),Vector2(346,1107),Vector2(376,1053),Vector2(365,1007),
		Vector2(389,958),Vector2(371,911),Vector2(400,867),Vector2(378,813)
	]))
	textured_ground("water", PackedVector2Array([
		Vector2(180,797),Vector2(221,777),Vector2(288,790),Vector2(319,819),
		Vector2(366,829),Vector2(392,871),Vector2(373,910),Vector2(342,931),
		Vector2(294,922),Vector2(265,945),Vector2(223,929),Vector2(195,890),Vector2(164,862)
	]))
	# Generated organic fringes soften terrain boundaries and break repeated silhouettes.
	for row in [
		[Vector2(391,820),1.5,Vector2(1.05,0.8)], [Vector2(477,810),-1.6,Vector2(1.0,0.85)],
		[Vector2(387,880),1.7,Vector2(1.0,0.85)], [Vector2(465,870),-1.4,Vector2(0.9,0.9)],
		[Vector2(380,940),1.4,Vector2(0.95,0.9)], [Vector2(478,930),-1.7,Vector2(1.0,0.8)],
		[Vector2(367,1005),1.7,Vector2(0.85,0.9)], [Vector2(487,990),-1.4,Vector2(1.05,0.8)],
		[Vector2(369,1062),1.45,Vector2(1.0,0.8)], [Vector2(448,1050),-1.8,Vector2(0.9,0.9)],
		[Vector2(350,1120),1.6,Vector2(1.1,0.8)], [Vector2(448,1110),-1.35,Vector2(1.1,0.85)],
		[Vector2(345,1180),1.4,Vector2(0.9,0.9)], [Vector2(455,1170),-1.6,Vector2(1.0,0.85)]
	]:
		decal("edge_grass_mud",row[0],row[1],row[2])
	for row in [
		[Vector2(215,795),2.7,Vector2(1.05,1.0)], [Vector2(270,790),3.1,Vector2(1.0,1.0)],
		[Vector2(322,810),3.6,Vector2(1.0,1.0)], [Vector2(365,842),4.0,Vector2(1.05,1.0)],
		[Vector2(380,882),4.6,Vector2(1.0,1.0)], [Vector2(354,917),5.2,Vector2(1.0,1.0)],
		[Vector2(302,930),5.9,Vector2(1.05,1.0)], [Vector2(252,935),0.2,Vector2(1.0,1.0)],
		[Vector2(212,912),0.8,Vector2(1.0,1.0)], [Vector2(182,872),1.3,Vector2(1.0,1.0)],
		[Vector2(183,832),1.9,Vector2(1.0,1.0)]
	]:
		decal("edge_water_mud",row[0],row[1],row[2])
	for row in [
		["pine",Vector2(163,988),1.0], ["pine",Vector2(663,982),1.05],
		["pine",Vector2(575,1230),1.1], ["pine",Vector2(106,1220),0.95],
		["broadleaf",Vector2(560,1015),0.95], ["broadleaf",Vector2(750,1172),1.0],
		["bush",Vector2(323,1075),1.0], ["bush",Vector2(528,1063),1.1],
		["bush",Vector2(596,1018),0.9], ["bush",Vector2(202,1145),1.0],
		["reeds",Vector2(218,932),1.0], ["reeds",Vector2(307,938),0.85],
		["reeds",Vector2(376,893),0.9], ["reeds",Vector2(181,853),0.85],
		["fallen_log",Vector2(294,1105),1.0], ["small_debris",Vector2(475,1032),1.0]
	]:
		place_prop(row[0],row[1],row[2])

func textured_ground(key: String, points: PackedVector2Array) -> void:
	var polygon = Polygon2D.new()
	polygon.polygon = points
	polygon.texture = art[key]
	polygon.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	polygon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var uv = PackedVector2Array()
	for p in points:
		uv.append(p*2.0)
	polygon.uv = uv
	polygon.z_index = 1
	add_child(polygon)
	ground_polygons.append(polygon)

func decal(key: String, pos: Vector2, angle: float, factor: Vector2) -> void:
	var sprite = Sprite2D.new()
	sprite.texture = art[key]
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = pos
	sprite.scale = factor * 0.5
	sprite.rotation = angle
	sprite.z_index = 2
	add_child(sprite)

func place_prop(key: String, pos: Vector2, factor: float) -> void:
	if not art.has(key):
		return # Permit an internal partial preview while the approved batch is still running.
	var sprite = Sprite2D.new()
	sprite.texture = art[key]
	sprite.centered = false
	var support: Array = placements[key].support_point if placements.has(key) else payloads[key].supportPoint
	sprite.offset = -Vector2(support[0], support[1])
	sprite.position = pos
	var density_factor: float = placements[key].pixels_to_world if placements.has(key) else 0.5
	sprite.scale = Vector2.ONE * density_factor * factor
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 5
	add_child(sprite)

func _draw() -> void:
	if not art.has("grass"):
		return
	# Raster tiles cover the camera area. All pixels come from Pixel Studio candidates.
	var start = Vector2i((camera.position-Vector2(400,260))/32) if camera else Vector2i(0,0)
	for y in range(start.y,start.y+19):
		for x in range(start.x,start.x+27):
			draw_texture_rect(art.grass,Rect2(x*32,y*32,32,32),false)

func traversable(point_value: Vector2) -> bool:
	return Rect2(100,780,650,450).has_point(point_value)
