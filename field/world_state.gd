class_name WorldState
extends RefCounted

var config: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/field_config.json"))
var data: Dictionary
var checkpoint: Dictionary
static var SAVE_PATH="user://field_progress_v03.json"

func _init() -> void:
	SaveManager.PATH=SAVE_PATH
	reset(false)
	var saved=SaveManager.read()
	if int(saved.get("version",0))==3:
		for key in data:
			if saved.has(key): data[key]=saved[key]
	checkpoint=data.duplicate(true)
	if saved.is_empty(): commit()

func reset(write: bool = true) -> void:
	data={"version":3,"mission":"unassigned","messages":[],"prepared":false,"map_seen":false,"detector_tested":false,"flags":[],"route":[],"document":false,"battery":1.0,"detector_power":false,"detector_volume":0.45,"lamp":true,"condition":100,"mistakes":0,"completed":0,"location":"dugout","position":[],"tutorial":{},"report":{},"radio_volume":0.6,"ambient_volume":0.55}
	data.merge({"stock_white":48,"stock_red":24,"food":3,"components":0,"hunger":100.0,"energy":100.0,"hours":6.0,"hazards":[],"hazard_seed":19383,"locked":[],"connections":[],"loot":[],"regen_enabled":true,"visual_signal":false,"equipment_modules":[],"battery_multiplier":1.0},true)
	data.stock_white=int(config.survival.white)
	data.stock_red=int(config.survival.red)
	if write: commit()

func save() -> void:
	pass # Working expedition state is intentionally not a checkpoint.

func commit() -> void:
	for flag in data.flags:
		var p=point(flag.position)
		for y in range(-1,2):
			for x in range(-1,2):
				var key=HazardGeneration.region(p+Vector2(x*128,y*128))
				if not key in data.locked: data.locked.append(key)
	checkpoint=data.duplicate(true)
	SaveManager.write(checkpoint)

func rollback() -> void:
	data=checkpoint.duplicate(true)

static func point(value: Array) -> Vector2:
	return Vector2(float(value[0]),float(value[1]))

static func pack(point_value: Vector2) -> Array:
	return [point_value.x,point_value.y]
