extends "res://experiments/hybrid_3d/player.gd"
## A billboard has no meaningful body normal. Sample the level at body heights.
const LIGHT_SHADER = preload("res://experiments/painted_map/actor_lighting.gdshader")
var level_environment: Environment
var sun: DirectionalLight3D
var local_lights: Array[OmniLight3D] = []
var body_material: ShaderMaterial
var tool_material: ShaderMaterial
var upper_tint = Color.WHITE
var lower_tint = Color.WHITE

func _init() -> void:
	upright_sprites = true

func configure_lighting(value: Environment, directional: DirectionalLight3D, lamps: Array[OmniLight3D]) -> void:
	level_environment = value
	sun = directional
	local_lights = lamps
	body_material = ShaderMaterial.new()
	body_material.shader = LIGHT_SHADER
	tool_material = ShaderMaterial.new()
	tool_material.shader = LIGHT_SHADER
	sprite.material_override = body_material
	instrument.material_override = tool_material
	refresh_level_lighting()

func unobstructed(from: Vector3, to: Vector3) -> bool:
	# Only visible light-blocking geometry, not invisible map/bank boundaries.
	var query = PhysicsRayQueryParameters3D.create(from,to,4)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func sample_level_light(point: Vector3) -> Color:
	var result = level_environment.ambient_light_color * level_environment.ambient_light_energy
	if is_instance_valid(sun) and sun.visible:
		var direction = sun.global_basis.z.normalized()
		var visibility = 1.0 if not sun.shadow_enabled or unobstructed(point,point+direction*40) else 0.12
		result += sun.light_color * sun.light_energy * visibility * 0.7
	for light in local_lights:
		if not light.visible: continue
		var distance = point.distance_to(light.global_position)
		if distance >= light.omni_range: continue
		var visibility = 1.0 if not light.shadow_enabled or unobstructed(point,light.global_position) else 0.0
		var attenuation = pow(1.0-distance/light.omni_range,2.0)
		result += light.light_color * light.light_energy * attenuation * visibility
	# The pixel art stores sRGB colors; convert irradiance to a display-space gain.
	return Color(sqrt(clampf(result.r,0.03,1.35)),sqrt(clampf(result.g,0.03,1.35)),sqrt(clampf(result.b,0.03,1.35)),1)

func refresh_level_lighting() -> void:
	if level_environment == null or body_material == null: return
	upper_tint = sample_level_light(global_position+Vector3(0,body_height*0.85,0))
	lower_tint = sample_level_light(global_position+Vector3(0,body_height*0.25,0))
	body_material.set_shader_parameter("sprite_texture",sprite.texture)
	body_material.set_shader_parameter("upper_light",upper_tint)
	body_material.set_shader_parameter("lower_light",lower_tint)
	tool_material.set_shader_parameter("sprite_texture",instrument.texture)
	tool_material.set_shader_parameter("upper_light",upper_tint.lerp(lower_tint,0.6))
	tool_material.set_shader_parameter("lower_light",lower_tint)

func update_sprites(walking: bool) -> void:
	super.update_sprites(walking)
	refresh_level_lighting()
