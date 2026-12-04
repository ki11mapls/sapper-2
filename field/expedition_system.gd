class_name ExpeditionSystem
extends RefCounted

static func tick(state: WorldState, delta: float) -> void:
	state.data.hours+=delta*float(state.config.survival.hours_per_second)
	state.data.hunger=maxf(0,state.data.hunger-delta*float(state.config.survival.hunger_per_second))
	state.data.energy=maxf(0,state.data.energy-delta*float(state.config.survival.energy_per_second))

static func eat(state: WorldState) -> bool:
	if int(state.data.food)<=0: return false
	state.data.food-=1
	state.data.hunger=minf(100,state.data.hunger+float(state.config.survival.meal))
	return true

static func sleep(state: WorldState) -> void:
	state.data.hours+=float(state.config.survival.sleep_hours)
	state.data.energy=100.0
	state.data.condition=100
	state.data.location="dugout"
	state.data.position=[170,225]
	state.data.detector_power=false
	state.commit()
