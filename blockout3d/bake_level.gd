extends SceneTree

# Rebuild the editable static scene from the authored graybox layout.
# This is an authoring command, never run during gameplay.
func _initialize() -> void:
	var generator := load("res://blockout3d/level_builder.gd").new() as Node3D
	generator.setup_lighting()
	generator.build_level()
	var level := Node3D.new()
	level.name = "Greybox180x164"
	level.set_meta("sectors", generator.sectors.duplicate(true))
	level.set_meta("footprints", generator.footprints.duplicate(true))
	for child in generator.get_children():
		generator.remove_child(child)
		level.add_child(child)
		assign_owner(child, level)
	var scene := PackedScene.new()
	var result := scene.pack(level)
	if result == OK: result = ResourceSaver.save(scene, "res://blockout3d/level.tscn")
	print("BLOCKOUT_BAKE: ", result, " / ", level.get_child_count(), " static objects")
	level.free()
	generator.free()
	quit(result)

func assign_owner(node: Node, owner_node: Node) -> void:
	node.owner = owner_node
	for child in node.get_children(): assign_owner(child, owner_node)
