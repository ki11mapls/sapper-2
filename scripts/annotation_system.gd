class_name AnnotationSystem
extends RefCounted

var marks: Dictionary = {}
var route: Dictionary = {}

func cycle(cell: Vector2i) -> void:
	var value = (int(marks.get(cell,0)) + 1) % 4
	if value == 0:
		marks.erase(cell)
	else:
		marks[cell] = value

func toggle_route(cell: Vector2i) -> void:
	if route.has(cell):
		route.erase(cell)
	else:
		route[cell] = true
