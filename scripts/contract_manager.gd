class_name ContractManager
extends RefCounted

static func remaining(grid: WorldGrid) -> int:
	var count = 0
	for y in range(grid.sector.position.y,grid.sector.end.y):
		for x in range(grid.sector.position.x,grid.sector.end.x):
			count += int(grid.active(Vector2i(x,y)) == WorldGrid.ObjectType.DANGER)
	return count

static func validate_route(grid: WorldGrid, route: Dictionary) -> bool:
	if not route.has(grid.spawn) or not route.has(grid.goal):
		return false
	for p in route:
		if not grid.walkable(p) or grid.active(p) == WorldGrid.ObjectType.DANGER:
			return false
	var queue: Array[Vector2i] = [grid.spawn]
	var seen = {grid.spawn:true}
	var cursor = 0
	while cursor < queue.size():
		var p = queue[cursor]
		cursor += 1
		if p == grid.goal:
			return seen.size() == route.size() or _all_connected(grid, route)
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q = p+d
			if route.has(q) and not seen.has(q):
				seen[q] = true
				queue.append(q)
	return false

static func _all_connected(grid: WorldGrid, route: Dictionary) -> bool:
	var queue = [grid.spawn]
	var seen = {grid.spawn:true}
	var cursor = 0
	while cursor < queue.size():
		var p: Vector2i = queue[cursor]
		cursor += 1
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q = p+d
			if route.has(q) and not seen.has(q):
				seen[q] = true
				queue.append(q)
	return seen.size() == route.size()
