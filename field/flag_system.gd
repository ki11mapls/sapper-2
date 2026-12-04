class_name FlagSystem
extends Node2D

signal changed
var state: WorldState
var geometry: Node
var selected="white"
var flags: Array[Node2D]=[]

func restore() -> void:
	for flag in flags: flag.queue_free()
	flags.clear()
	for value in state.data.flags:
		var flag=PhysicalFlag.new()
		flag.position=WorldState.point(value.position)
		flag.flag_type=value.type
		add_child(flag)
		flags.append(flag)

func toggle(pos: Vector2) -> bool:
	for i in range(state.data.flags.size()):
		var flag=state.data.flags[i]
		if flag.type==selected and WorldState.point(flag.position).distance_to(pos)<18:
			state.data["stock_"+selected]+=1
			state.data.flags.remove_at(i)
			restore()
			changed.emit()
			return true
	if int(state.data["stock_"+selected])<=0 or not geometry.traversable(pos): return false
	state.data["stock_"+selected]-=1
	state.data.flags.append({"type":selected,"position":WorldState.pack(pos.round())})
	restore()
	changed.emit()
	return true
