class_name InteractionSystem
extends RefCounted

static func nearest(position: Vector2, objects: Dictionary, radius: float = 56) -> String:
	var choice=""
	var distance=radius
	for id in objects:
		var candidate=position.distance_to(objects[id])
		if candidate<distance:
			distance=candidate
			choice=id
	return choice
