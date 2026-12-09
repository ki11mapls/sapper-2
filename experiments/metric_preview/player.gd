extends "res://experiments/painted_map/level_player.gd"

func _init() -> void:
	upright_sprites = true
	world_sprite_height = 1.8
	collision_radius_override = 0.30

func update_sprites(walking: bool) -> void:
	super.update_sprites(walking)
	instrument.visible = false
	shadow_instrument.visible = false

func _physics_process(delta: float) -> void:
	var direction = Vector3.ZERO
	if input_enabled and camera != null:
		var right = camera.global_basis.x
		var forward = -camera.global_basis.z
		right.y = 0
		forward.y = 0
		direction = right.normalized()*(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)))+forward.normalized()*(float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
	var before = global_position
	var grounded_before = is_on_floor()
	super._physics_process(delta)
	var moved = global_position-before
	moved.y = 0
	if direction.length()>0.1 and (grounded_before or is_on_floor()) and moved.dot(direction.normalized())<delta*1.5:
		try_step(direction.normalized())

func try_step(direction: Vector3) -> bool:
	# Traverse the modelled 16 cm doorstep without changing its visible geometry.
	var raised = global_transform
	raised.origin += Vector3.UP*0.22
	var advance = direction*0.16
	if test_move(raised,advance): return false
	raised.origin += advance
	var floor_hit = KinematicCollision3D.new()
	if not test_move(raised,Vector3.DOWN*0.26,floor_hit): return false
	var lift = 0.22+floor_hit.get_travel().y
	if lift<0.015 or lift>0.20 or floor_hit.get_normal().y<0.75: return false
	global_position = raised.origin+floor_hit.get_travel()+Vector3.UP*0.005
	velocity.y = 0
	return true
