extends "res://station_sapper/core/player.gd"

# Cycle distances measured from the original Mixamo hip tracks in metres.
const WALK := 1.855 / 1.03333
const WALK_CYCLE := 1.40
const RUN_CYCLE := 2.634
const RUN := 2.307 / 0.73333
const TOP_SPEED := 4.30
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
	var clips := preload("stride.res").duplicate() as AnimationLibrary
	clips.add_animation("idle", preload("motion.res").get_animation("idle"))
	animator.add_animation_library("", clips)
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.play("idle")
	animator.advance(0)

func movement_speed(direction: Vector3, delta: float) -> float:
	if working or scanning or direction.is_zero_approx() or not Input.is_physical_key_pressed(KEY_SHIFT):
		running_time = 0.0
		return 0.0 if working else WALK
	running_time += delta
	return lerpf(RUN, TOP_SPEED, smoothstep(0.45, 0.9, running_time))

func animate_model(direction: Vector3, speed: float, _delta: float) -> void:
	var actual := minf(speed, get_position_delta().slide(Vector3.UP).length() / _delta)
	var clip := "idle"
	var rate := 1.0
	if actual > 0.12 and not direction.is_zero_approx():
		if actual < 2.5:
			clip = "walk"
			rate = actual / WALK_CYCLE
		else:
			clip = "run"
			rate = actual * .70 / RUN_CYCLE
	if animator.current_animation != clip:
		var phase := animator.current_animation_position / animator.current_animation_length
		var moving := clip != "idle" and animator.current_animation != "idle"
		animator.play(clip, 0.15)
		if moving:
			animator.seek(phase * animator.current_animation_length)
	animator.speed_scale = clampf(rate, 0.08, 1.8)
	animator.advance(_delta)
	pose.update(_delta, clip)
	update_rod()

var pose := preload("pose.gd").new()
var bones: Skeleton3D
var left: int
var right_hand: int

func _ready() -> void:
	super._ready()
	bones = model.get_child(0).get_node("Skeleton3D")
	pose.setup(self)
	instrument.hide()
	build_support()
	left = bones.find_bone("mixamorig_LeftHand")
	right_hand = bones.find_bone("mixamorig_RightHand")

func hand_position(right: bool) -> Vector3:
	var bone := right_hand if right else left
	return bones.to_global(bones.get_bone_global_pose(bone).origin) - Vector3.UP*.065

const NEAR_REACH := 1.18
const FAR_REACH := 1.67
const GRIP_SPAN := .285
var extension := 0.0
var support: Node3D
const STEM := 1.39
var deployed := false
var coil := Vector3.ZERO

func set_probe(world_pos: Vector3, active: bool) -> void:
	if not pose.cat:
		super.set_probe(world_pos,active)
		return
	deployed = active
	if not active: return
	var offset := (world_pos-global_position).slide(Vector3.UP)
	if offset.length() > .1: probe_direction = offset.normalized()
	coil = world_pos + Vector3.UP*.17
	extension = clampf(inverse_lerp(NEAR_REACH,FAR_REACH,offset.length()),0,1)

func probe_yaw() -> float:
	var yaw := super.probe_yaw()
	if not pose.cat: return yaw
	# Small sweeps come from the shoulders. Turn the feet past this angle.
	var offset := angle_difference(model.rotation.y,yaw)
	return yaw-clampf(offset,-.27,.27)

func build_support() -> void:
	# A rigid side handle joined to the original stem socket.
	var grip := instrument.get_child(2) as Node3D
	support = Node3D.new()
	grip.add_child(support)
	support.position = Vector3(-GRIP_SPAN,0,0)
	for crossbar in [true,false]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 12
		cylinder.height = Vector2(GRIP_SPAN,.057).length() if crossbar else .17
		cylinder.top_radius = .014 if crossbar else .023
		cylinder.bottom_radius = cylinder.top_radius
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#45483e") if crossbar else Color("#232722")
		material.roughness = .78
		cylinder.material = material
		var piece := MeshInstance3D.new()
		piece.mesh = cylinder
		support.add_child(piece)
		if crossbar:
			piece.rotation = Vector3(0,atan2(.057,GRIP_SPAN),-PI/2)
			piece.position = Vector3(GRIP_SPAN*.5,-.076,-.0285)

func support_offset() -> Vector3:
	return -probe_direction.cross(Vector3.UP)*GRIP_SPAN

func grip_target(two_hands: bool) -> Vector3:
	var side := probe_direction.cross(Vector3.UP)
	var center := coil + Vector3.UP*.116 - probe_direction*.057
	var lateral := side*.155
	# Lower the wrists as the rod extends. Project the rigid handle pair
	# onto the reachable area of both arms while preserving stem length.
	var rise := clampf(global_position.y+lerpf(1.34,1.095,extension)-center.y,.38,1.24)
	var forward := sqrt(STEM*STEM-rise*rise-lateral.length_squared())
	var desired := center + lateral + Vector3.UP*rise - probe_direction*forward
	var right := model.to_global(pose.point("RightArm"))-Vector3.UP*.065
	var left_shoulder := model.to_global(pose.point("LeftArm"))-Vector3.UP*.065-support_offset()
	for i in 4:
		desired = right+(desired-right).limit_length(.43)
		if two_hands:
			desired = left_shoulder+(desired-left_shoulder).limit_length(.43)
		desired = center+(desired-center).normalized()*STEM
	return desired

func update_rod() -> void:
	if not pose.cat:
		support.hide()
		if instrument.visible: super.update_rod()
		return
	support.visible = true
	instrument.visible = pose.scan > .01
	if not instrument.visible: return
	var grip := instrument.get_child(2) as Node3D
	var aim := (-model.global_basis.z).slerp(probe_direction,pose.scan).normalized()
	instrument.rotation.y = atan2(-aim.x,-aim.z)
	grip.global_position = hand_position(true)
	var start := grip.global_position + Vector3.DOWN*.076 + aim*.057
	var direction := (coil + Vector3.UP*.04 - start).normalized()
	var raised := (aim + Vector3.DOWN*.18).normalized()
	var end := start + raised.slerp(direction,pose.scan)*STEM
	head.global_position = end - Vector3.UP*.04
	shaft.global_position = (start+end)*.5
	shaft.scale.z = STEM
	shaft.look_at(end, Vector3.UP)
