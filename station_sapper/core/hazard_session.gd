extends "res://station_sapper/core/main.gd"

const HazardArea = preload("res://station_sapper/core/hazard_area.tscn")

var mines_visible := false
var debug_stats: Label
var debug_banner: Label
var debug_refresh := 0.0

func add_hazard(pos: Vector3) -> void:
	add_target(pos,"hazard")
	var target := targets.back() as Dictionary
	var area := HazardArea.instantiate() as Area3D
	area.position = pos
	target.area = area
	target.spent = false
	area.body_entered.connect(on_hazard_entered.bind(target))
	area.tree_exiting.connect(on_hazard_removed.bind(target))
	add_child(area,true)
	area.show_indicator(mines_visible)
	debug_refresh = 0

func on_hazard_removed(target: Dictionary) -> void:
	target.area = null
	target.spent = true
	debug_refresh = 0.0

func on_hazard_entered(body: Node3D, target: Dictionary) -> void:
	if body != player or not active() or target.spent: return
	# The physics server can deliver an old overlap just after a respawn teleport.
	if player.position.distance_squared_to(target.pos) > 1.0: return
	target.spent = true
	target.area.set_deferred("monitoring",false)
	target.area.show_indicator(false)
	debug_refresh = 0
	trigger_danger()

func check_danger() -> void:
	# Reconcile bodies already inside an area when play resumes from pause/map.
	for target in targets:
		var area: Area3D = target.get("area")
		if is_instance_valid(area) and not target.spent and area.overlaps_body(player):
			on_hazard_entered(player,target)
			if failed: return

func restore(data: Dictionary) -> void:
	super.restore(data)
	for target in targets:
		var area: Area3D = target.get("area")
		if not is_instance_valid(area): continue
		target.spent = false
		area.set_deferred("monitoring",true)
		area.show_indicator(mines_visible)
	debug_refresh = 0

func setup_debug() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 2
	add_child(overlay)
	var panel := VBoxContainer.new()
	overlay.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.position.y = 24
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_banner = debug_label(panel)
	debug_banner.text = "DEBUG: MINES VISIBLE"
	debug_banner.modulate = Color("#ff6363")
	debug_stats = debug_label(panel)

func debug_label(panel: Control) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_constant_override("outline_size",7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.hide()
	panel.add_child(label)
	return label

func toggle_mine_indicators() -> void:
	if not is_instance_valid(debug_banner): return
	mines_visible = not mines_visible
	debug_banner.visible = mines_visible
	for target in targets:
		var area: Area3D = target.get("area")
		if is_instance_valid(area): area.show_indicator(mines_visible and not target.spent)
	debug_refresh = 0.0
