extends Node3D
## Self-contained arcade obstacles. No link to buried signals or flags.
@onready var game = get_parent().get_parent()
var passages: Array[Dictionary] = []
var objects: Array[Dictionary] = []
const PROP_LAYER := 4
@export_range(.7,1.5,.05) var find_scale := 1.0
@export_range(.5,1.6,.05) var scar_scale := 1.0
@export_range(.1,.45,.01) var recoil_seconds := .24
@export_range(.5,3,.1) var dust_seconds := 1.8
@export_range(0,6,.1) var flash_energy := 3.0
@export_range(-40,0) var effects_db := -10.0

var paints := {}
var cylinder := CylinderMesh.new()
var stone := SphereMesh.new()
var templates: Array[Node3D] = []
var effects: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var tug := AudioStreamPlayer.new()
var boom := AudioStreamPlayer.new()

func _ready() -> void:
	rng.seed=6735
	cylinder.radial_segments=20
	cylinder.rings=1
	stone.radial_segments=7
	stone.rings=3
	for player in [tug,boom]:
		add_child(player)
		player.volume_db=effects_db
		player.stream=sound(player==boom)
	for i in 3:
		var root:=Node3D.new()
		add_child(root)
		root.hide()
		build(root,i)
		templates.append(root)

func sound(heavy:bool) -> AudioStreamWAV:
	var wav:=AudioStreamWAV.new()
	wav.mix_rate=22050
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	var samples:=int(wav.mix_rate*(1.15 if heavy else .21))
	var bytes:=PackedByteArray()
	bytes.resize(samples*2)
	var low:=0.0
	for i in samples:
		var t:=float(i)/wav.mix_rate
		var noise:=rng.randf_range(-1,1)
		low=lerpf(low,noise,.18)
		var v:=low*1.6+noise*.32*exp(-16*t)+.47*sin(TAU*(46+63*exp(-20*t))*t)
		if not heavy:v=.39*sin(TAU*(260+540*t)*t)+low+.55*noise*exp(-60*t)
		bytes.encode_s16(i*2,int(30000*clampf(v,-1,1)*exp((-4.8 if heavy else -17.0)*t)))
	wav.data=bytes
	return wav

func shape(parent:Node3D, mesh:Mesh, pos:Vector3, size:Vector3, color:String) -> MeshInstance3D:
	if not paints.has(color):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(color)
		mat.roughness=.91
		if mesh==cylinder:
			mat.metallic=.42
			mat.roughness=.62
		paints[color]=mat
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=paints[color]
	m.position=pos
	m.scale=size*Vector3(1,.5,1)
	parent.add_child(m)
	return m

func build(root:Node3D, kind:int) -> void:
	soil(root,false)
	var body:=Node3D.new()
	body.name="Housing"
	root.add_child(body)
	var radius:float=[.53,.39,.245][kind]
	var height:float=[.25,.62,1.43][kind]
	body.rotation.z=[-.09,.21,-.86][kind]
	body.position.y=[.04,.12,.19][kind]
	var top:=height*.5
	var width:=radius*2
	var base:String=["555839","444e50","58493b"][kind]
	shape(body,cylinder,Vector3.ZERO,Vector3(width,height,width),base)
	shape(body,cylinder,Vector3.UP*(top-.033),Vector3(width+.04,.07,width+.04),"8b5537")
	shape(body,cylinder,Vector3.UP*top,Vector3(width*.93,.04,width*.93),"99917a")
	shape(body,cylinder,Vector3.UP*(top+.018),Vector3(width*.84,.026,width*.84),base)
	if kind==2:
		var cap:=shape(body,stone,Vector3.UP*top,Vector3(.47,.35,.47),"706b52")
		cap.rotation.y=.33
	if kind!=0:
		shape(body,cylinder,Vector3.UP*(top-.19),Vector3(width+.012,.075,width+.012),"b09964")
		shape(body,cylinder,Vector3.UP*(top-.25),Vector3(width+.02,.04,width+.02),"372f29")
	for j in 10:
		var a:=rng.randf()*TAU
		var edge:=Vector3(cos(a),0,sin(a))
		var p:=edge*radius+Vector3.UP*(top-rng.randf_range(.04,height*.45))
		if j<4:p=edge*radius*.68+Vector3.UP*(top+.031)
		var fleck:=shape(body,stone,p,Vector3(.045,.018 if j<4 else .126,rng.randf_range(.07,.17)),["994f2b","b4a78b","493524"][j%3])
		fleck.rotation.y=-a

func soil(root:Node3D, burnt:bool) -> void:
	var radius:=.82 if burnt else .59
	shape(root,stone,Vector3.ZERO,Vector3(radius*2.35,.105,radius*2),"3d3027" if burnt else "755538")
	if burnt:shape(root,stone,Vector3.UP*.032,Vector3(1.37,.077,1.23),"201c1a")
	for i in 19:
		var a:=i*2.4
		var r:=radius*rng.randf_range(.8,1.3)
		var size:=rng.randf_range(.12,.42)
		var p:=Vector3(cos(a)*r,.014,sin(a)*r)
		var rock:=shape(root,stone,p,Vector3(size,size*.74,size*1.34),["574030","805737","976e47","47372b"][i%4])
		rock.rotation.y=-a

func build_passages(specs:Array) -> void:
	# Player collision only. Ground queries and the throw preview keep using layer 1.
	game.player.collision_mask |= PROP_LAYER
	for spec in specs:
		var center:Vector3=game.surface(spec.point)
		var group:Dictionary={"id":spec.id,"entrance":spec.get("entrance",false),"pos":center,"items":[]}
		passages.append(group)
		var count:=maxi(3,roundi(spec.span/(1.3*find_scale)))
		if count%2==0:count+=1
		var pitch:float=spec.span/count
		for i in count:
			var slot:=i-count/2
			var x:=center.x+slot*pitch
			var z:=center.z+.14*sin(slot*2.15)
			var pos:Vector3=game.surface([x,-z])
			var kind: int=int(spec.variant) if slot==0 else posmod(slot+int(spec.variant),3)
			var t:Dictionary={"id":"%s_%d"%[spec.id,slot],"variant":kind,"pos":pos,"scale":pitch/1.26}
			objects.append(t)
			group.items.append(t)
			register(t)
			show_result(t,false)

func is_open(group:Dictionary) -> bool:
	return group.items.any(func(t):return t.open)

func yard_accessible() -> bool:
	return passages.any(func(group):return group.entrance and is_open(group))

func open_ids() -> Array[String]:
	var ids:Array[String]=[]
	for t in objects:
		if t.open:ids.append(t.id)
	return ids

func restore_passages(ids:Array) -> void:
	for t in objects:show_result(t,t.id in ids)

func complete(t:Dictionary) -> void:
	if t.open:return
	show_result(t,true)
	burst(t.pos,true)
	game.notify("Проход открыт",2)

func register(t:Dictionary) -> void:
	var kind:int=t.variant
	var mount:=StaticBody3D.new()
	mount.collision_layer=PROP_LAYER
	mount.collision_mask=0
	add_child(mount)
	mount.name=t.id
	mount.position=t.pos
	var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(t.pos+Vector3.UP,t.pos-Vector3.UP,1))
	if not hit.is_empty():
		mount.basis=Basis(Quaternion(Vector3.UP,hit.normal))
	mount.rotate_object_local(Vector3.UP,.27*sin(kind*3.7))
	t.mount=mount
	t.node=templates[kind].duplicate()
	mount.add_child(t.node)
	t.node.scale=Vector3.ONE*t.scale
	# Match the circular footprint of the individual model including its soil base.
	var bounds:=CylinderShape3D.new()
	bounds.radius=.58*t.scale
	bounds.height=float([.33,.63,.94][kind])*t.scale
	var collision:=CollisionShape3D.new()
	collision.shape=bounds
	collision.position.y=bounds.height*.5-.09*t.scale
	mount.add_child(collision)
	t.collision=collision

func point(t:Dictionary) -> Vector3:
	return t.mount.to_global(Vector3.UP*float([.34,.61,.8][t.variant])*t.scale)

func show_result(t:Dictionary, finished:bool) -> void:
	t.open=finished
	t.node.visible=not finished
	t.collision.set_deferred("disabled",finished)
	if finished and not t.has("scar"):
		var scar:=Node3D.new()
		t.mount.add_child(scar)
		scar.scale=Vector3.ONE*scar_scale*t.scale*.68
		soil(scar,true)
		t.scar=scar
	if t.has("scar"):t.scar.visible=finished

func burst(pos:Vector3, large:bool) -> void:
	var root:=Node3D.new()
	add_child(root)
	root.position=pos
	var life:=dust_seconds if large else .34
	var bits: Array[Dictionary]=[]
	if large:
		boom.play()
		var light:=OmniLight3D.new()
		light.position.y=.8
		light.light_color=Color("ffb865")
		light.omni_range=5
		root.add_child(light)
		var flare:=Node3D.new()
		root.add_child(flare)
		for j in 11:
			var a:=j*2.4
			var flame:=shape(flare,stone,Vector3(.41*cos(a),.39,.41*sin(a)),Vector3(.47,1.25+.51*sin(j*4.1),.47),["ff972f","ffc550","f26722"][j%3])
			flame.rotation=Vector3(.87*sin(a),0,-.87*cos(a))
			flame.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var core:=shape(flare,stone,Vector3.UP*.56,Vector3(1.29,1.67,1.29),"fff4bb")
		core.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		effects.append({"root":root,"light":light,"flare":flare,"bits":bits,"life":life,"age":0.0})
	else:
		tug.play()
		effects.append({"root":root,"bits":bits,"life":life,"age":0.0})
	for i in (38 if large else 7):
		var plume:=large and i<10
		var a:=i*2.4
		var speed:=rng.randf_range(.5,1.8) if plume else rng.randf_range(1,4)
		var velocity:=Vector3(cos(a)*speed,rng.randf_range(2,6),sin(a)*speed)
		if not large:velocity*=.43
		if plume:velocity.y*=.44
		var size:=rng.randf_range(.55,1.12) if plume else rng.randf_range(.055,.185)
		var m:=shape(root,stone,Vector3.UP*.12,Vector3.ONE*size,["796451","a58b6a","64564a"][i%3] if plume else "583c27")
		if plume:
			var mat:StandardMaterial3D=m.material_override.duplicate()
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.material_override=mat
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.append({"mesh":m,"v":velocity,"plume":plume,"size":size})

func advance(delta:float) -> void:
	for i in range(effects.size()-1,-1,-1):
		var e:=effects[i]
		e.age+=delta
		var time:float=e.age
		if time>=e.life:
			e.root.queue_free()
			effects.remove_at(i)
			continue
		if e.has("light"):
			e.light.light_energy=flash_energy*exp(-17*time)
			e.flare.scale=Vector3.ONE*(.64+time*5)
			e.flare.visible=time<.115 and flash_energy>0
		for bit in e.bits:
			var m:MeshInstance3D=bit.mesh
			if bit.plume:
				var f:float=time/e.life
				m.position=bit.v*sqrt(time)*.78
				m.scale=Vector3(1,.52,1)*bit.size*(.26+2.6*sqrt(f))
				m.material_override.albedo_color.a=.57*(1-f)
			else:
				m.position=Vector3.UP*(.12-7*time*time)+bit.v*time
				m.visible=m.position.y>0
				m.rotate_x(8*delta)

func clear_effects() -> void:
	for e in effects:e.root.queue_free()
	effects.clear()
	boom.stop()
	tug.stop()
