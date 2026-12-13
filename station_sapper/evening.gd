extends Node3D

# Sun, skylight, haze end distance, practical light multiplier.
const LOOKS := {
	"Day":[.68,.62,90.,0.],
	"A":[.35,.49,88.,.36],
	"B":[.145,.34,75.,.72],
	"C":[.22,.425,71.,1.24]
}
var preset := "Day"
@onready var level = get_parent()
@onready var sun: DirectionalLight3D = level.get_node("Lighting/Sun")
@onready var sky: WorldEnvironment = level.get_node("WorldEnvironment")
@onready var daylight := sun.basis
@onready var original := sky.environment
var lamps: Array[OmniLight3D] = []
var torch := preload("res://station_sapper/kit.gd").make("Torch")
var beam := SpotLight3D.new()
var spill := OmniLight3D.new()
var elapsed := 0.
var haze := Node3D.new()
var cone := MeshInstance3D.new()

func mist_material(shaft: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://station_sapper/mist.gdshader")
	mat.set_shader_parameter("drift",preload("res://station_sapper/megascans/slate_BaseColor.jpg"))
	mat.set_shader_parameter("shaft",shaft)
	mat.set_shader_parameter("strength",.086 if shaft else .145)
	return mat

func build_haze() -> void:
	add_child(haze)
	var layer := PlaneMesh.new()
	layer.size=Vector2(24,11)
	layer.material=mist_material(false)
	for p in [Vector3(117,.88,-4),Vector3(140,.72,-15),Vector3(162,1.1,-28),Vector3(134,31.2,-114)]:
		var patch := MeshInstance3D.new()
		patch.position=p
		patch.mesh=layer
		patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		haze.add_child(patch)
	var volume := CylinderMesh.new()
	volume.top_radius=.042
	volume.bottom_radius=1.07
	volume.height=3.12
	volume.cap_top=false
	volume.cap_bottom=false
	volume.material=mist_material(true)
	cone.mesh=volume
	cone.position.z=-1.73
	cone.rotation.x=PI*.5
	cone.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch.add_child(cone)


func _ready() -> void:
	for p in [Vector3(141,35.86,-91),Vector3(154,35.86,-120),Vector3(153,33.2,-102.8),Vector3(156.94,33.38,-110.9)]:
		var lamp := OmniLight3D.new()
		lamp.position=p
		lamp.light_color=Color("ffb871")
		lamp.omni_range=8. if p.y>35 else 4.8
		lamp.omni_attenuation=1.18
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=65.
		add_child(lamp)
		lamps.append(lamp)
	add_child(torch)
	torch.add_child(beam)
	torch.add_child(spill)
	beam.position.z=-.16
	beam.light_color=Color("ffe1ad")
	beam.light_energy=5.8
	beam.spot_angle=29
	beam.spot_angle_attenuation=2.2
	beam.spot_range=10
	beam.spot_attenuation=1.31
	beam.shadow_enabled=true
	beam.shadow_bias=.045
	spill.position.z=-.3
	spill.light_color=beam.light_color
	spill.light_energy=.34
	spill.omni_range=2.3
	build_haze()
	torch.hide()
	apply(level.lighting_preset)

func apply(key: String) -> void:
	preset=key
	haze.visible=key=="C"
	cone.visible=key!="Day"
	var data: Array=LOOKS[key]
	var env := original.duplicate() as Environment
	sky.environment=env
	sun.light_energy=data[0]
	sun.light_color=Color(1,.956,.88) if key=="Day" else Color("efc7a6")
	sun.basis=daylight if key=="Day" else Basis.from_euler(Vector3(deg_to_rad(-23),deg_to_rad(-58),0))
	env.ambient_light_energy=data[1]
	if key!="Day":
		env.ambient_light_color=Color("a9c2e0")
		env.fog_enabled=true
		env.fog_mode=Environment.FOG_MODE_DEPTH
		env.fog_depth_begin=45.5
		env.fog_depth_end=data[2]
		env.fog_depth_curve=1.4
		env.fog_light_color=Color("8597a8")
		env.fog_light_energy=.66
		env.fog_sky_affect=.38
	for lamp in lamps:
		lamp.visible=key!="Day"
		lamp.light_energy=float(data[3])*(3.7 if lamp.position.y>35 else 1.65)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:return
	var game=level.get_node_or_null("Gameplay/Ascent")
	if game and not game.active():return
	if event.physical_keycode==KEY_L:
		torch.visible=not torch.visible
	elif event.physical_keycode==KEY_V:
		apply(LOOKS.keys()[(LOOKS.keys().find(preset)+1)%LOOKS.size()])
	else:return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not torch.visible:return
	var player=level.player
	elapsed+=delta
	var dir: Vector3=-player.model.global_basis.z
	var game=level.get_node_or_null("Gameplay/Ascent")
	if game and game.active():
		var aim: Vector3=game.pointer_pos-player.position
		aim.y=0
		if aim.length()>.12:dir=aim.normalized()
	dir.y=-.29+.022*sin(elapsed*8.)*minf(1,player.velocity.length())
	torch.global_position=player.hand_position(false)+dir*.063
	var target:=Basis.looking_at(dir,Vector3.UP)
	torch.basis=torch.basis.slerp(target,1.-exp(-14.*delta)).orthonormalized()

func _physics_process(_delta: float) -> void:
	if not torch.visible or not cone.visible:return
	var start:=beam.global_position
	var ray:=PhysicsRayQueryParameters3D.create(start,start-torch.global_basis.z*3.12,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	var length:=3.12 if hit.is_empty() else start.distance_to(hit.position)
	cone.scale=Vector3.ONE*maxf(length/3.12,.01)
	cone.position.z=-.16-length*.5
