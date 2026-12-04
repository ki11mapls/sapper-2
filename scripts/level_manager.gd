class_name LevelManager
extends RefCounted

static func create(state: GameState, base: bool) -> WorldGrid:
	return AnomalyGenerator.create(1701 if base else state.seed_value,state.config.generation,base)
