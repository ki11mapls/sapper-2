extends SceneTree

func _initialize() -> void:
	var packed = load("res://assets/art_tests/pixel_studio/simulated_sapper_48.tscn") as PackedScene
	assert(packed != null, "Exported scene must load")
	var instance = packed.instantiate()
	root.add_child(instance)
	var sprite = instance.get_node("Art") as Sprite2D
	assert(sprite.texture.get_size() == Vector2(48, 48), "Logical canvas must be 48x48")
	assert(instance.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest filter required")
	assert(instance.get_meta("pivot") == Vector2i(29, 42), "Export pivot must be preserved")
	assert(sprite.position == Vector2(-29, -42), "Pivot offset must be preserved")
	assert(instance.get_meta("revision_id") == "rev_ab1666860d904137ac0c918254a50cb6")
	print("PIXEL_STUDIO_IMPORT_OK: scene, texture 48x48, nearest, pivot, revision")
	quit(0)
