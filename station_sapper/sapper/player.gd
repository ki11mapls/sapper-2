extends "res://station_sapper/core/player.gd"

# Cycle distances measured from the original Mixamo hip tracks in metres.
const WALK := 1.855 / 1.03333
const RUN := 2.307 / 0.73333
const SPRINT := 3.033 / 0.53333
var animator: AnimationPlayer
var running_time := 0.0

func build_model() -> void:
	var body: Node3D = preload("res://station_sapper/sapper/sapper.fbx").instantiate()
	body.scale = Vector3.ONE * 100.0
	body.rotation.y = PI
	model.add_child(body)
	var suit := StandardMaterial3D.new()
	suit.albedo_texture = preload("albedo.jpg")
	suit.normal_enabled = true
	suit.normal_texture = preload("normal.jpg")
	suit.roughness_texture = preload("roughness.jpg")
	suit.metallic_texture = preload("metallic.jpg")
	suit.metallic = 1.0
	body.get_node("Skeleton3D/material").material_override = suit
	animator = body.get_node("AnimationPlayer")
	animator.remove_animation_library("")
	animator.add_animation_library("", preload("motion.res"))
	animator.play("idle")
	animator.advance(0)

func movement_speed(direction: Vector3, delta: float) -> float:
	if working or scanning or direction.is_zero_approx() or not Input.is_physical_key_pressed(KEY_SHIFT):
		running_time = 0.0
		return 0.0 if working else WALK
	running_time += delta
	return lerpf(RUN, SPRINT, smoothstep(0.45, 0.9, running_time))

func animate_model(direction: Vector3, speed: float, _delta: float) -> void:
	var actual := minf(speed, get_position_delta().length() / _delta)
	var clip := "idle"
	var rate := 1.0
	if actual > 0.12 and not direction.is_zero_approx():
		if actual < 2.5:
			clip = "walk"
			rate = actual / WALK
		elif actual < 4.2:
			clip = "run"
			rate = actual / RUN
		else:
			clip = "sprint"
			rate = actual / SPRINT
	if animator.current_animation != clip:
		var phase := animator.current_animation_position / animator.current_animation_length
		var moving := clip != "idle" and animator.current_animation != "idle"
		animator.play(clip, 0.15)
		if moving:
			animator.seek(phase * animator.current_animation_length)
	animator.speed_scale = clampf(rate, 0.35, 1.35)

var bones: Skeleton3D
var left: int
var right_hand: int

func _ready() -> void:
	super._ready()
	bones = model.get_child(0).get_node("Skeleton3D")
	left = bones.find_bone("mixamorig_LeftHand")
	right_hand = bones.find_bone("mixamorig_RightHand")

func hand_position(right: bool) -> Vector3:
	var bone := right_hand if right else left
	return bones.to_global(bones.get_bone_global_pose(bone).origin) - Vector3.UP*.065

func _process(_delta: float) -> void:
	if instrument.visible: update_rod()
