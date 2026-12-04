class_name AnomalyGenerator
extends RefCounted

static func create(map_seed: int, config: Dictionary, base: bool = false) -> WorldGrid:
	var grid = WorldGrid.new(Vector2i(24,20) if base else Vector2i(48,48))
	var rng = RandomNumberGenerator.new()
	rng.seed = map_seed
	for y in range(grid.size.y):
		for x in range(grid.size.x):
			var p = Vector2i(x,y)
			grid.terrain[grid.index(p)] = 2 if x == 0 or y == 0 or x == grid.size.x-1 or y == grid.size.y-1 else (1 if x >= 4 and x <= 6 else (3 if rng.randf() < 0.18 else 0))
	if base:
		for x in range(8,21): grid.terrain[grid.index(Vector2i(x,18))]=7
		for rect in [Rect2i(8,3,5,3),Rect2i(16,3,5,3),Rect2i(16,12,5,3)]:
			for y in range(rect.position.y,rect.end.y):
				for x in range(rect.position.x,rect.end.x):
					grid.terrain[grid.index(Vector2i(x,y))] = 2
		grid.spawn = Vector2i(5,15)
		return grid
	grid.sector.size = Vector2i(int(config.sector_size), int(config.sector_size))
	for y in range(24,37):
		if y not in [28,29,30]: grid.terrain[grid.index(Vector2i(26,y))]=7
	for rect in [Rect2i(9,8,6,5),Rect2i(29,14,7,5),Rect2i(11,28,5,7),Rect2i(32,29,8,6),Rect2i(20,5,6,4)]:
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				if x == rect.position.x or y == rect.position.y or x == rect.end.x-1 or y == rect.end.y-1:
					if (x+y) % 5 != 0:
						grid.terrain[grid.index(Vector2i(x,y))] = 2
	# Reserve a connected backbone. It remains hidden; scans are still needed.
	for y in range(8,44):
		for x in range(4,7):
			grid.reserved[Vector2i(x,y)] = true
	for x in range(5,40):
		grid.reserved[Vector2i(x,8)] = true
	for p in grid.reserved:
		grid.terrain[grid.index(p)] = 1
	var candidates: Array[Vector2i] = []
	var sector_cells: Array[Vector2i] = []
	for y in range(1,47):
		for x in range(1,47):
			var p = Vector2i(x,y)
			if grid.sector.has_point(p):
				grid.terrain[grid.index(p)] = 0
				sector_cells.append(p)
			elif grid.walkable(p) and not grid.reserved.has(p) and (p-grid.spawn).length() > 5 and not grid.sector.grow(2).has_point(p):
				candidates.append(p)
	_shuffle(sector_cells, rng)
	_shuffle(candidates, rng)
	_place(grid, sector_cells, int(config.sector_dangerous), int(config.sector_benign))
	_place(grid, candidates, int(config.dangerous)-int(config.sector_dangerous), int(config.benign)-int(config.sector_benign))
	return grid

static func _shuffle(cells: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for i in range(cells.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var p = cells[i]
		cells[i] = cells[j]
		cells[j] = p

static func _place(grid: WorldGrid, cells: Array[Vector2i], danger: int, benign: int) -> void:
	for i in range(mini(danger+benign,cells.size())):
		grid.objects[grid.index(cells[i])] = WorldGrid.ObjectType.DANGER if i < danger else WorldGrid.ObjectType.BENIGN
