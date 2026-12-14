extends SubViewport

# Faceplate coordinates are shared by the Blender model and the dialogue UI.
const UNIT := .00026
const FRAME := Vector2(1440,760)
const CENTER := Vector2(420,305)
const SCREEN_DEPTH := 22.
var camera := Camera3D.new()
var pitch := 0.
var previous := -1.

func _ready():
	size=Vector2i(FRAME*1.5)
	own_world_3d=true
	transparent_bg=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(preload("orion.scn").instantiate())
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=FRAME.y*UNIT
	camera.near=.01
	camera.far=2.
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("d9e8ff")
	camera.environment.ambient_light_energy=.55
	light(Vector3(-.6,.8,.65),Color("fff1db"),1.9)
	light(Vector3(.9,.35,.3),Color("c0daff"),1.)
	light(Vector3(.25,.55,-.9),Color("e1f4ff"),2.1)

func light(dir,color,energy):
	var lamp=DirectionalLight3D.new()
	add_child(lamp)
	lamp.light_color=color
	lamp.light_energy=energy
	lamp.basis=Basis.looking_at(-dir.normalized())

func pose(amount):
	if previous==amount:return
	previous=amount
	pitch=deg_to_rad(lerpf(21.,10.,amount))
	camera.rotation.x=-pitch
	camera.position=Vector3(0,(285.-CENTER.y)*UNIT,SCREEN_DEPTH*UNIT)+camera.basis.z*.6
	if amount>0 and DisplayServer.get_name()!="headless":
		render_target_update_mode=SubViewport.UPDATE_ONCE

func frame():
	var extent=Vector2(FRAME.x,FRAME.y/cos(pitch))
	return Rect2(CENTER-extent*.5,extent)
