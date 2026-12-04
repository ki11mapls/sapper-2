class_name WorldGrid
extends RefCounted

enum ObjectType {EMPTY, BENIGN, DANGER}
enum Survey {UNKNOWN, EXPLORED, NEUTRALIZED, TRIGGERED}
var size: Vector2i
var terrain: PackedInt32Array
var objects: PackedInt32Array
var survey: PackedInt32Array
var revision = 0
var sector = Rect2i(19, 18, 6, 6)
var spawn = Vector2i(5, 40)
var goal = Vector2i(38, 8)
var reserved: Dictionary = {}

func _init(dimensions: Vector2i = Vector2i(48,48)) -> void:
	size = dimensions
	terrain.resize(size.x * size.y)
	objects.resize(size.x * size.y)
	survey.resize(size.x * size.y)

func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < size.x and p.y < size.y

func index(p: Vector2i) -> int:
	return p.y * size.x + p.x

func walkable(p: Vector2i) -> bool:
	return inside(p) and terrain[index(p)] not in [2,7]

func active(p: Vector2i) -> int:
	if not inside(p) or survey[index(p)] >= Survey.NEUTRALIZED:
		return ObjectType.EMPTY
	return objects[index(p)]

func deactivate(p: Vector2i, triggered: bool = false) -> void:
	survey[index(p)] = Survey.TRIGGERED if triggered else Survey.NEUTRALIZED
	revision += 1

func reachable(start: Vector2i, finish: Vector2i, avoid_danger: bool = false) -> bool:
	var queue: Array[Vector2i] = [start]
	var seen = {start:true}
	var cursor = 0
	while cursor < queue.size():
		var p = queue[cursor]
		cursor += 1
		if p == finish:
			return true
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q = p + d
			if walkable(q) and not seen.has(q) and (not avoid_danger or active(q) != ObjectType.DANGER):
				seen[q] = true
				queue.append(q)
	return false
