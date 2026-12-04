class_name EconomySystem
extends RefCounted

static func settle(state: GameState, success: bool) -> Dictionary:
	var economy: Dictionary = state.config.economy
	var reward = int(economy.clearance_reward if state.contract_id == "clearance" else economy.corridor_reward) if success else 0
	var bonus = state.found_benign * int(economy.benign_bonus) if success else 0
	var penalty = mini(int(state.progress.credits),int(economy.failure_penalty)) if not success else 0
	state.progress.credits += reward+bonus-penalty
	state.progress["completed" if success else "failed"] += 1
	state.last_result = {"success":success,"reward":reward,"bonus":bonus,"penalty":penalty,"neutralized":state.neutralized,"benign":state.found_benign,"seed":state.seed_value}
	state.save()
	return state.last_result
