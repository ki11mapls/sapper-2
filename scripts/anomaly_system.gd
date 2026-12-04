class_name AnomalySystem
extends RefCounted

static func neutralize(grid: WorldGrid, state: GameState, cell: Vector2i) -> String:
	if state.modules <= 0:
		return "Нет модулей. Резерв доступен у эвакуации [E]."
	if not grid.walkable(cell):
		return "Клетка непроходима."
	if grid.survey[grid.index(cell)] != WorldGrid.Survey.UNKNOWN:
		return "Клетка уже исследована."
	state.modules -= 1
	var kind = grid.active(cell)
	if kind == WorldGrid.ObjectType.DANGER:
		state.neutralized += 1
		grid.deactivate(cell)
		return "Опасная аномалия нейтрализована."
	if kind == WorldGrid.ObjectType.BENIGN:
		state.found_benign += 1
		grid.deactivate(cell)
		return "Безопасная аномалия зарегистрирована."
	grid.survey[grid.index(cell)] = WorldGrid.Survey.EXPLORED
	return "Пустая клетка."

static func enter(grid: WorldGrid, state: GameState, cell: Vector2i) -> bool:
	if grid.active(cell) != WorldGrid.ObjectType.DANGER:
		return false
	grid.deactivate(cell,true)
	state.health = maxi(0,state.health-int(state.config.player.damage))
	return true
