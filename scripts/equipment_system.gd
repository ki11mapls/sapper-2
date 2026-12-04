class_name EquipmentSystem
extends RefCounted

var state: GameState
var charge: Dictionary = {}
var cooldown: Dictionary = {}
var selected = 0
var ids = ["pulse","distance","classify","neutralizer","route"]

func _init(game: GameState) -> void:
	state = game
	for device in state.config.equipment:
		charge[device.id] = clampi(int(state.progress.charge.get(device.id,device.capacity)),0,int(device.capacity))

func definition(id: String) -> Dictionary:
	for device in state.config.equipment:
		if device.id == id:
			return device
	return {}

func tick(delta: float) -> void:
	for id in cooldown:
		cooldown[id] = maxf(0,float(cooldown[id])-delta)

func use(id: String) -> bool:
	var device = definition(id)
	if device.is_empty() or not id in state.progress.loadout or cooldown.get(id,0) > 0 or charge[id] < device.cost:
		return false
	charge[id] -= int(device.cost)
	cooldown[id] = float(device.cooldown)
	return true

func refill(free_pulse_only: bool = false) -> void:
	for device in state.config.equipment:
		if not free_pulse_only or device.id == "pulse":
			charge[device.id] = int(device.capacity)
	persist()

func persist() -> void:
	state.progress.charge = charge.duplicate()
	state.save()
