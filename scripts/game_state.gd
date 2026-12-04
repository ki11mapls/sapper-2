class_name GameState
extends RefCounted

var config: Dictionary
var progress: Dictionary
var contract_id = "clearance"
var seed_value = 1
var health = 100
var modules = 90
var found_benign = 0
var neutralized = 0
var task_complete = false
var debug_enabled = false
var mode = "menu"
var last_result: Dictionary = {}

func _init() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/config.json"))
	load_progress()

func defaults() -> Dictionary:
	return {"version":1,"credits":config.economy.initial,"owned":["pulse"],"loadout":["pulse"],"completed":0,"failed":0,"unlocked":["clearance","corridor"],"charge":{}}

func load_progress() -> void:
	progress = defaults()
	var saved = SaveManager.read()
	for key in progress:
		if saved.has(key) and typeof(saved[key]) == typeof(progress[key]):
			progress[key] = saved[key]
	# JSON numbers are floats; accept and sanitize these counters explicitly.
	for key in ["credits","completed","failed"]:
		if saved.get(key) is float or saved.get(key) is int:
			progress[key] = maxi(0, int(saved[key]))
	if not "pulse" in progress.owned:
		progress.owned.append("pulse")
	if not "pulse" in progress.loadout:
		progress.loadout.append("pulse")
	progress.loadout = progress.loadout.filter(func(id): return id in progress.owned)

func save() -> void:
	SaveManager.write(progress)

func new_game() -> void:
	progress = defaults()
	contract_id = "clearance"
	save()

func start_operation(map_seed: int) -> void:
	seed_value = map_seed
	health = int(config.player.health)
	modules = int(config.player.modules)
	found_benign = 0
	neutralized = 0
	task_complete = false
	mode = "operation"
