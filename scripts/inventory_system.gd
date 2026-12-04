class_name InventorySystem
extends RefCounted

static func buy(state: GameState, id: String, price: int) -> bool:
	if id in state.progress.owned or state.progress.credits < price:
		return false
	state.progress.credits -= price
	state.progress.owned.append(id)
	state.progress.loadout.append(id)
	state.save()
	return true

static func toggle(state: GameState, id: String) -> void:
	if id == "pulse" or not id in state.progress.owned:
		return
	if id in state.progress.loadout:
		state.progress.loadout.erase(id)
	else:
		state.progress.loadout.append(id)
	state.save()
