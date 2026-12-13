@tool
extends Node3D

var player_controlled := false
var walk_amount := 0.0
var silhouette: ShaderMaterial
var silhouette_parts: Array[MeshInstance3D] = []
var silhouette_visible := false
var torso_gray := 0.66
var activity := 0.15
var route := Vector3.ZERO
var terrain: Node3D
var pace := 0.0
var origin: Vector3
var upper: Node3D
var right_arm: Node3D
var left_arm: Node3D
var legs: Array[Node3D] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
	if player_controlled:
		silhouette = ShaderMaterial.new()
		silhouette.shader = preload("res://hub/player_silhouette.gdshader")
	origin = position
	upper = Node3D.new()
	add_child(upper)
	_part(upper, Vector3(0, 1.10, 0), Vector3(0.65, 0.70, 0.40), torso_gray)
	_part(upper, Vector3(0, 1.68, 0), Vector3(0.43, 0.43, 0.43), 0.84)
	_part(upper, Vector3(0, 1.70, -0.224), Vector3(0.32, 0.10, 0.025), 0.19)
	_part(upper, Vector3(0, 1.15, 0.28), Vector3(0.50, 0.58, 0.25), 0.28)
	left_arm = _limb(upper, Vector3(-0.4, 1.385, 0), Vector3(0, -0.325, 0),
			Vector3(0.18, 0.65, 0.23), 0.48)
	right_arm = _limb(upper, Vector3(0.4, 1.385, -0.18), Vector3(0, -0.325, 0),
			Vector3(0.18, 0.65, 0.23), 0.48)
	for side in [-1, 1]:
		legs.append(_limb(self, Vector3(side * 0.19, 0.75, 0), Vector3(0, -0.35, 0),
				Vector3(0.23, 0.70, 0.28), 0.30))


func _part(parent: Node3D, at: Vector3, size: Vector3, gray: float) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(gray, gray, gray)
	material.roughness = 1.0
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	if player_controlled:
		silhouette_parts.append(instance)


func set_occlusion_silhouette(enabled: bool) -> void:
	if silhouette_visible == enabled:
		return
	silhouette_visible = enabled
	for part in silhouette_parts:
		part.material_overlay = silhouette if enabled else null


func _limb(parent: Node3D, pivot: Vector3, offset: Vector3, size: Vector3, gray: float) -> Node3D:
	var joint := Node3D.new()
	joint.position = pivot
	parent.add_child(joint)
	_part(joint, offset, size, gray)
	return joint

func _process(delta: float) -> void:
	pace += delta
	if player_controlled:
		var stride := sin(pace * 10.5) * 0.48 * walk_amount
		legs[0].rotation.x = stride
		legs[1].rotation.x = -stride
		return
	upper.rotation.y = sin(pace * 1.3) * activity * 0.3
	right_arm.rotation.x = sin(pace * 2.6) * activity - activity * 0.68
	left_arm.rotation.x = cos(pace * 2.2) * activity * 0.44
	if route.length_squared() > 0.1:
		position = origin + route * (1.0 - cos(pace * 0.32)) * 0.5
		if is_instance_valid(terrain):
			position.y = terrain.height_at(Vector2(position.x, position.z))
		var direction := route * sin(pace * 0.32)
		rotation.y = atan2(-direction.x, -direction.z)
		for i in range(2):
			legs[i].rotation.x = sin(pace * 8.0 + i * PI) * 0.37






