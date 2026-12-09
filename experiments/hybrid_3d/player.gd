extends CharacterBody3D
## Directional pixel sprites over a 3D capsule. No character mesh is constructed.
const ART = preload("res://field/art_catalog.gd")
const SHADOW_LAYER = 16
const SCREEN_HEIGHT = 1.85
const UPRIGHT_RADIUS = 0.56 # Covers the widest directional frame, including gear.
# Grip sockets measured on each idle/step frame, in source-image pixels.
const HAND_SOCKETS = [Vector2(8,63),Vector2(43,61),Vector2(39,77),Vector2(81,78),Vector2(55,82),Vector2(91,79),Vector2(25,96),Vector2(56,96)]
const DETECTOR_GRIP = Vector2(58,10)
const DETECTOR_COIL = Vector2(24,50)
var camera: Camera3D
var sprite: Sprite3D
var instrument: Sprite3D
var shadow_body: Sprite3D
var shadow_instrument: Sprite3D
var lamp: SpotLight3D
var heading = Vector3(0.8,0,0.6).normalized()
var elapsed = 0.0
var input_enabled = true
var frame_index = 0
var detector_coil_world = Vector3.ZERO
var body_height = 1.62
var body_collision: CollisionShape3D
var upright_sprites = false
var world_sprite_height = 0.0
var collision_radius_override = 0.0

func build(_world: Node3D) -> void:
	name = "Explorer"
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	body_collision = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.radius = collision_radius_override if collision_radius_override > 0 else (UPRIGHT_RADIUS if upright_sprites else 0.24)
	capsule.height = body_height
	body_collision.shape = capsule
	body_collision.position.y = body_height*0.5
	add_child(body_collision)
	sprite = make_sprite()
	sprite.name = "DirectionalCharacter"
	sprite.position.y = 0.04
	instrument = make_sprite()
	instrument.name = "DetectorSprite"
	instrument.texture = ART.texture("equipment",0,0,2)
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instrument.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_body = make_sprite()
	shadow_instrument = make_sprite()
	for item in [shadow_body,shadow_instrument]:
		item.layers = SHADOW_LAYER
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	lamp = SpotLight3D.new()
	lamp.layers = 1048575
	lamp.light_cull_mask = 1
	lamp.shadow_caster_mask = 1
	lamp.shadow_bias = 0.03
	lamp.shadow_normal_bias = 0.3
	lamp.position = Vector3(0,1.0,0)
	lamp.light_color = Color("ffdb91")
	lamp.light_energy = 2.8
	lamp.spot_range = 8
	lamp.spot_angle = 31
	lamp.spot_angle_attenuation = 0.55
	lamp.shadow_enabled = true
	add_child(lamp)
	update_sprites(false)

func make_sprite() -> Sprite3D:
	var item = Sprite3D.new()
	item.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	item.layers = 2
	item.shaded = true
	item.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	item.alpha_scissor_threshold = 0.5
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(item)
	return item

func facing_index() -> int:
	if camera == null: return 0
	var horizontal = heading.dot(camera.global_basis.x)
	var vertical = heading.dot(camera.global_basis.y)
	if absf(horizontal) > absf(vertical): return 1 if horizontal > 0 else 3
	return 2 if vertical > 0 else 0

func update_sprites(walking: bool) -> void:
	frame_index = facing_index()*2+(int(elapsed*8)%2 if walking else 0)
	sprite.texture = ART.texture("sapper",0,0,frame_index)
	var bounds = ART.bounds(sprite.texture)
	var drawn_height = world_sprite_height if upright_sprites and world_sprite_height > 0 else SCREEN_HEIGHT
	sprite.pixel_size = drawn_height/bounds.size.y
	var dimensions = sprite.texture.get_size()
	sprite.offset = Vector2(dimensions.x*0.5-bounds.get_center().x,bounds.end.y-dimensions.y*0.5)
	if camera == null: return
	# Stand vertically over the feet. A camera-facing card leans through nearby
	# obstacles even when the upright physics capsule has already stopped.
	# Compensate for camera elevation so the drawn screen size stays unchanged.
	if upright_sprites:
		var vertical_scale = 1.0 if world_sprite_height > 0 else 1.0/maxf(camera.global_basis.y.y,0.1)
		sprite.global_basis = Basis(camera.global_basis.x,Vector3.UP*vertical_scale,camera.global_basis.x.cross(Vector3.UP).normalized())
		var height = drawn_height*vertical_scale+sprite.position.y
		if not is_equal_approx(body_height,height):
			body_height = height
			body_collision.shape.height = body_height
			body_collision.position.y = body_height*0.5
	else:
		sprite.global_basis = camera.global_basis
	lamp.rotation = Vector3(-0.42,atan2(heading.x,heading.z)+PI,0)
	lamp.position = Vector3(0,body_height*0.58 if upright_sprites else 1.2,0)+heading*0.3
	var socket: Vector2 = HAND_SOCKETS[frame_index]
	var hand_pixel = Vector2(socket.x-dimensions.x*0.5+sprite.offset.x,dimensions.y*0.5-socket.y+sprite.offset.y)
	var hand = sprite.global_position+(sprite.global_basis.x*hand_pixel.x+sprite.global_basis.y*hand_pixel.y)*sprite.pixel_size
	# In the rear view the hand/body must occlude the detector, not the reverse.
	# The handle loop extends past the grip, so allow for its depth as well.
	var rear_depth = -0.35 if upright_sprites else -0.18
	hand += camera.global_basis.z*(rear_depth if facing_index() == 2 else 0.04)
	var operator_right = heading.cross(Vector3.UP).normalized()
	var coil = global_position+heading*1.4+operator_right*0.8+Vector3(0,0.18,0)
	detector_coil_world = coil
	var delta = coil-hand
	var target = Vector2(delta.dot(camera.global_basis.x),delta.dot(camera.global_basis.y))
	var handle = DETECTOR_GRIP
	var tip = DETECTOR_COIL
	var source = Vector2(tip.x-handle.x,handle.y-tip.y)
	instrument.pixel_size = target.length()/source.length()
	var plane = camera.global_basis*Basis(Vector3.BACK,target.angle()-source.angle())
	# Preserve the screen drawing while interpolating real depth from grip to coil.
	# A constant-depth billboard otherwise pushes the near coil under the ground.
	var depth = delta.dot(camera.global_basis.z)/(source.length_squared()*instrument.pixel_size)
	plane.x += camera.global_basis.z*(depth*source.x)
	plane.y += camera.global_basis.z*(depth*source.y)
	plane.z = plane.x.cross(plane.y).normalized()
	instrument.global_basis = plane
	var tool_size = instrument.texture.get_size()
	var pivot = Vector2(handle.x-tool_size.x*0.5,tool_size.y*0.5-handle.y)
	instrument.global_position = hand-instrument.global_basis.x*pivot.x*instrument.pixel_size-instrument.global_basis.y*pivot.y*instrument.pixel_size
	for pair in [[sprite,shadow_body],[instrument,shadow_instrument]]:
		pair[1].texture = pair[0].texture
		pair[1].pixel_size = pair[0].pixel_size
		pair[1].offset = pair[0].offset
		pair[1].global_transform = pair[0].global_transform

func set_shadow_visible(value: bool) -> void:
	shadow_body.visible = value
	shadow_instrument.visible = value

func _physics_process(delta: float) -> void:
	elapsed += delta
	var movement = Vector3.ZERO
	if input_enabled and camera != null:
		var input = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
		var right = camera.global_basis.x
		right.y = 0
		var forward = -camera.global_basis.z
		forward.y = 0
		movement = (right.normalized()*input.x+forward.normalized()*input.y).normalized()
		var mouse = get_viewport().get_mouse_position()
		var aim = Plane(Vector3.UP,0.6).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
		if aim != null:
			var direction: Vector3 = aim-global_position
			direction.y = 0
			if direction.length() > 0.5: heading = heading.lerp(direction.normalized(),minf(1,delta*12)).normalized()
	var speed = 4.0 if input_enabled and Input.is_physical_key_pressed(KEY_SHIFT) else 2.5
	velocity.x = movement.x*speed
	velocity.z = movement.z*speed
	if not is_on_floor(): velocity.y -= 18*delta
	else: velocity.y = -0.1
	move_and_slide()
	update_sprites(movement.length() > 0.1)
