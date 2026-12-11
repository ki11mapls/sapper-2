extends Control

const SIZE := 10
const TILE := Vector2(32, 16)
const FLOOR_COLORS := [Color("#303d39"), Color("#35423d"), Color("#394640")]
const SHEDS := [Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 1), Vector2i(8, 2),
	Vector2i(8, 3), Vector2i(2, 7), Vector2i(2, 8), Vector2i(7, 7), Vector2i(8, 7)]

var player := Vector2(5.5, 8.5)
var marks: Array[Vector2] = []
var listening := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101a1c"))
	var zoom := minf(size.x / 727.0, size.y / 397.0)
	draw_set_transform(size * Vector2(0.5, 0.53), 0.0, Vector2.ONE * zoom)
	var shadow := _tile(Vector2.ZERO, Vector2(SIZE, SIZE))
	for i in shadow.size():
		shadow[i] += Vector2(0, 14)
	draw_colored_polygon(shadow, Color("#0a1214"))
	draw_colored_polygon(_tile(Vector2.ZERO, Vector2(SIZE, SIZE)), Color("#263330"))
	for depth in range(SIZE * 2 - 1):
		for x in SIZE:
			var y := depth - x
			if y < 0 or y >= SIZE:
				continue
			var cell := Vector2(x, y)
			var points := _tile(cell, cell + Vector2.ONE)
			draw_colored_polygon(points, FLOOR_COLORS[(x * 7 + y * 11) % FLOOR_COLORS.size()])
			draw_line(points[0], points[1], Color("#4c5750"), 0.7, true)
			draw_line(points[0], points[3], Color("#4c5750"), 0.7, true)
			if not blocked(cell) and (x * 13 + y * 17) % 4 == 0:
				var p := _project(cell + Vector2(0.45, 0.65))
				draw_line(p, p + Vector2(8, -4), Color("#546057"), 1.3, true)
	var rim := _tile(Vector2.ZERO, Vector2(SIZE, SIZE))
	rim.append(rim[0])
	draw_polyline(rim, Color("#7d897d"), 1.6, true)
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
		for cell in SHEDS:
			if cell.x + cell.y == depth:
				_draw_shed(Vector2(cell))
	if not player_drawn:
		_draw_player()


func _draw_shed(cell: Vector2) -> void:
	var p := _tile(cell + Vector2(0.10, 0.10), cell + Vector2(0.90, 0.90))
	var top := p.duplicate()
	var h := 28.0 + 8.0 * int(cell.x < 4)
	for i in top.size():
		top[i].y -= h
	draw_colored_polygon(PackedVector2Array([p[1], p[2], top[2], top[1]]), Color("#414a47"))
	draw_colored_polygon(PackedVector2Array([p[2], p[3], top[3], top[2]]), Color("#52615a"))
	draw_colored_polygon(top, Color("#65716a"))
	draw_line(top[3], top[2], Color("#829084"), 1.0, true)


func _draw_player() -> void:
	var p := _project(player)
	if listening > 0.0:
		draw_arc(p, 16.0, -PI / 2.0, -PI / 2.0 + TAU * listening, 32, Color("#d6bd75"), 2.0, true)
	draw_circle(p + Vector2(0, 3), 9, Color("#111719"))
	draw_line(p + Vector2(-4, 0), p + Vector2(-3, -9), Color("#e6ebe2"), 3, true)
	draw_line(p + Vector2(5, 0), p + Vector2(3, -9), Color("#e6ebe2"), 3, true)
	draw_circle(p + Vector2(0, -13), 7, Color("#dce6d8"))
	draw_circle(p + Vector2(0, -23), 5, Color("#edcd86"))


func _tile(low: Vector2, high: Vector2) -> PackedVector2Array:
	return PackedVector2Array([_project(low), _project(Vector2(high.x, low.y)),
		_project(high), _project(Vector2(low.x, high.y))])


func _project(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * TILE.x, (p.x + p.y - SIZE) * TILE.y)


func blocked(p: Vector2) -> bool:
	return Vector2i(p.floor()) in SHEDS
