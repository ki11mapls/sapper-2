extends Control

const SIZE := 10
const TILE := Vector2(32, 16)
const ART := "res://assets/game_art/"
const DIRECTIONS := ["S", "E", "N", "W"]
const TILE_UVS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
const PROPS := {
	Vector2i(1, 1): "vegetation_pine", Vector2i(1, 2): "outside_log",
	Vector2i(2, 1): "vegetation_bush", Vector2i(8, 2): "vegetation_pine",
	Vector2i(8, 3): "vegetation_bush", Vector2i(2, 7): "furniture_crates",
	Vector2i(2, 8): "furniture_crates", Vector2i(7, 7): "vegetation_reeds",
	Vector2i(8, 7): "outside_log",
}
const PROP_HEIGHT := {
	"vegetation_pine": 74.0, "outside_log": 29.0, "vegetation_bush": 33.0,
	"furniture_crates": 41.0, "vegetation_reeds": 35.0,
}

var player := Vector2(5.5, 8.5)
var marks: Array[Vector2] = []
var listening := 0.0
var _direction := 2
var _walking_time := 0.0
var _stepping := false
var _textures: Dictionary = {}
var _bounds: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	for name in ["terrain_mud", "terrain_grass", "terrain_path"]:
		_load_texture(name)
	for name in PROP_HEIGHT:
		_load_texture(name)
	for direction in DIRECTIONS:
		for frame in ["idle", "step"]:
			_load_texture("sapper_%s_%s" % [direction, frame])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#181a14"))
	var zoom := minf(size.x / 727.0, size.y / 397.0)
	draw_set_transform(size * Vector2(0.5, 0.53), 0.0, Vector2.ONE * zoom)
	var shadow := _tile(Vector2.ZERO, Vector2(SIZE, SIZE))
	for i in shadow.size():
		shadow[i] += Vector2(0, 14)
	draw_colored_polygon(shadow, Color("#11120e"))
	draw_colored_polygon(_tile(Vector2.ZERO, Vector2(SIZE, SIZE)), Color("#373428"))
	for depth in range(SIZE * 2 - 1):
		for x in SIZE:
			var y := depth - x
			if y < 0 or y >= SIZE:
				continue
			var cell := Vector2(x, y)
			var terrain := "terrain_grass"
			if absi(x - (4 + y / 4)) <= 1:
				terrain = "terrain_path"
			elif (x * 7 + y * 11) % 4 == 0:
				terrain = "terrain_mud"
			var uvs := PackedVector2Array()
			for i in 4:
				uvs.append(TILE_UVS[(i + x * 3 + y) % 4])
			draw_polygon(_tile(cell, cell + Vector2.ONE), PackedColorArray([Color("#aaa28b")]),
				uvs, _textures[terrain])

	var rim := _tile(Vector2.ZERO, Vector2(SIZE, SIZE))
	rim.append(rim[0])
	draw_polyline(rim, Color("#706a56"), 1.2, true)
	for mark in marks:
		var p := _project(mark)
		draw_arc(p, 9.0, 0.0, TAU, 22, Color("#d6bd75"), 1.8, true)
		draw_line(p, p + Vector2(0, -20), Color("#d6bd75"), 2.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -21), p + Vector2(15, -16),
			p + Vector2(0, -11)]), Color("#d6bd75"))
	var player_drawn := false
	for depth in range(SIZE * 2 - 1):
		if not player_drawn and player.x + player.y < float(depth) + 1.0:
			_draw_player()
			player_drawn = true
		for cell: Vector2i in PROPS:
			if cell.x + cell.y == depth:
				_draw_art(PROPS[cell], _project(Vector2(cell) + Vector2(0.5, 0.5)), PROP_HEIGHT[PROPS[cell]])
	if not player_drawn:
		_draw_player()


func _load_texture(name: String) -> void:
	var texture := load(ART + name + ".png") as Texture2D
	_textures[name] = texture
	_bounds[name] = texture.get_image().get_used_rect()


func _draw_art(name: String, anchor: Vector2, height: float) -> void:
	var texture: Texture2D = _textures[name]
	var box: Rect2 = _bounds[name]
	var scale_factor := height / box.size.y
	var offset := Vector2(box.get_center().x, box.end.y) * scale_factor
	draw_texture_rect(texture, Rect2(anchor - offset, texture.get_size() * scale_factor), false)


func _draw_player() -> void:
	var p := _project(player)
	if listening > 0.0:
		draw_arc(p, 16.0, -PI / 2.0, -PI / 2.0 + TAU * listening, 32, Color("#d6bd75"), 2.0, true)
	draw_circle(p + Vector2(0, 1), 8, Color(0.05, 0.05, 0.03, 0.6))
	var frame := "step" if _stepping and int(_walking_time * 7.0) % 2 == 1 else "idle"
	_draw_art("sapper_%s_%s" % [DIRECTIONS[_direction], frame], p, 43.0)


func update_walk(travel: Vector2, delta: float) -> void:
	_stepping = travel.length_squared() > 0.000001
	if not _stepping:
		_walking_time = 0.0
		return
	_walking_time += delta
	var heading := _project(travel) - _project(Vector2.ZERO)
	if absf(heading.x) > absf(heading.y):
		_direction = 1 if heading.x > 0.0 else 3
	else:
		_direction = 0 if heading.y > 0.0 else 2


func _tile(low: Vector2, high: Vector2) -> PackedVector2Array:
	return PackedVector2Array([_project(low), _project(Vector2(high.x, low.y)),
		_project(high), _project(Vector2(low.x, high.y))])


func _project(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * TILE.x, (p.x + p.y - SIZE) * TILE.y)


func blocked(p: Vector2) -> bool:
	return Vector2i(p.floor()) in PROPS
