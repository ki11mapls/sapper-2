class_name MeasurementSystem
extends RefCounted

var records: Array[Dictionary] = []

static func evaluate(grid: WorldGrid, cell: Vector2i, device: String) -> Array:
	if device == "distance":
		var nearest = 9999
		for y in range(grid.size.y):
			for x in range(grid.size.x):
				var p = Vector2i(x,y)
				if grid.active(p) != WorldGrid.ObjectType.EMPTY:
					nearest = mini(nearest, absi(x-cell.x)+absi(y-cell.y))
		return [-1 if nearest == 9999 else nearest]
	var danger = 0
	var benign = 0
	for y in range(cell.y-1,cell.y+2):
		for x in range(cell.x-1,cell.x+2):
			var kind = grid.active(Vector2i(x,y))
			danger += int(kind == WorldGrid.ObjectType.DANGER)
			benign += int(kind == WorldGrid.ObjectType.BENIGN)
	return [danger,benign] if device == "classify" else [danger+benign]

func measure(grid: WorldGrid, cell: Vector2i, device: String) -> Dictionary:
	var record = {"cell":cell,"device":device,"values":evaluate(grid,cell,device),"revision":grid.revision}
	records.append(record)
	return record

func refresh(grid: WorldGrid) -> void:
	for record in records:
		record.values = evaluate(grid, record.cell, record.device)
		record.revision = grid.revision

static func reading(record: Dictionary) -> String:
	if record.device == "classify":
		return "%d/%d" % [record.values[0],record.values[1]]
	return ("∞" if record.values[0] == -1 else str(record.values[0])) + ("д" if record.device == "distance" else "")
