extends Area3D

var indicator: MeshInstance3D

func show_indicator(enabled: bool) -> void:
	if not OS.is_debug_build(): return
	if indicator == null and enabled:
		var marker := SphereMesh.new()
		marker.radius = 0.53
		marker.height = 1.1
		marker.radial_segments = 4
		marker.rings = 1
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color("#ff292e")
		paint.no_depth_test = true
		indicator = MeshInstance3D.new()
		indicator.name = "DebugMineIndicator"
		indicator.mesh = marker
		indicator.material_override = paint
		indicator.position.y = 0.67
		indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(indicator)
	if indicator != null: indicator.visible = enabled
