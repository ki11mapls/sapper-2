extends RefCounted

# Applied immediately after sampling the full-body animation in physics time.
var actor: CharacterBody3D
var skeleton: Skeleton3D
var model: Node3D
var indices := {}
var clock := 0.0
var rest := 0.0
var wait := 5.0
var variation := 0
var gesture := 0.0
var pace := 0.0
var random := RandomNumberGenerator.new()

func setup(player) -> void:
	actor = player
	skeleton = player.bones
	model = player.model
	for i in skeleton.get_bone_count():
		indices[skeleton.get_bone_name(i).trim_prefix("mixamorig_")] = i

func point(key: String) -> Vector3:
	return model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(indices[key]).origin))

func rotate(key: String, delta: Basis) -> void:
	var i: int = indices[key]
	var parent := skeleton.get_bone_parent(i)
	# Express the model-space rotation in the parent bone's frame. Writing
	# full global transforms here accumulates scale on unkeyed channels.
	var parent_basis := skeleton.get_bone_global_pose(parent).basis
	var axes := (model.global_basis.inverse()*skeleton.global_basis*parent_basis).orthonormalized().get_rotation_quaternion()
	var turn := axes.inverse()*delta.get_rotation_quaternion()*axes
	skeleton.set_bone_pose_rotation(i,(turn*skeleton.get_bone_pose_rotation(i)).normalized())

func update(dt: float, clip: String) -> void:
	clock += dt
	var idle: bool = clip == "idle" and not actor.working and actor.enabled and not is_instance_valid(flag)
	rest = move_toward(rest, float(idle), dt * 5)
	pace = lerpf(pace, .09 if clip == "walk" else .035, 1-exp(-9*dt))
	if idle:
		wait -= dt
		if wait <= 0:
			variation = (variation + random.randi_range(1,3)) % 4
			gesture = 1.8
			wait = random.randf_range(6,13)
	gesture = maxf(0, gesture-dt*(1 if idle else 6))
	var pulse := pow(sin(PI*gesture/1.8),2)*rest
	var glance := pulse*(.38 if variation==0 else -.34) if variation<2 else 0.0
	var shift := pulse if variation==2 else 0.0
	var breath := sin(clock*1.72) * rest
	rotate("Spine", Basis(Vector3.RIGHT,-pace-.013*breath)*Basis(Vector3.BACK,.05*shift))
	rotate("Spine2", Basis(Vector3.UP,glance*.24)*Basis(Vector3.RIGHT,.008*breath))
	rotate("Head", Basis(Vector3.UP,glance+.022*sin(clock*.9)*rest)*Basis(Vector3.RIGHT,-.028*rest))
	if shift > 0:
		rotate("LeftFoot",Basis(Vector3.UP,.085*shift))
	if variation==3:
		rotate("LeftForeArm",Basis(Vector3.RIGHT,.22*pulse))

	scan = move_toward(scan, float(actor.deployed), dt*4.5)
	if scan > 0:
		var aim: Vector3 = model.global_basis.inverse()*actor.probe_direction
		var turn := clampf(atan2(-aim.x,-aim.z),-.65,.65)
		var lean := lerpf(.035,.41,actor.extension)
		rotate("Spine",Basis(Vector3.RIGHT,-lean*scan)*Basis(Vector3.UP,turn*.42*scan))
		rotate("Spine2",Basis(Vector3.UP,turn*.48*scan))
		rotate("Head",Basis(Vector3.RIGHT,lerpf(-.34,.04,actor.extension)*scan))
		var goal := model.to_local(actor.grip_target(not is_instance_valid(flag)))
		reach("Left",goal+model.global_basis.inverse()*actor.support_offset()+Vector3.UP*.065,scan)
	place_motion(dt)
	if scan > 0:
		reach("Right",model.to_local(actor.grip_target(not is_instance_valid(flag)))+Vector3.UP*.065,scan)
	rope_motion(dt)

var scan := 0.0

# Analytic two-link IK with an outward elbow pole in character space.
func reach(side: String, goal: Vector3, weight: float) -> void:
	if weight <= .001: return
	var arm := side+"Arm"
	var fore := side+"ForeArm"
	var hand := side+"Hand"
	var shoulder := point(arm)
	var elbow := point(fore)
	var wrist := point(hand)
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var line := wrist.lerp(goal,weight)-shoulder
	if a < .001 or b < .001 or line.length_squared() < .000001: return
	var axis := line.normalized()
	var d := clampf(line.length(),absf(a-b)+.004,a+b-.002)
	var along := (a*a-b*b+d*d)/(2*d)
	var pole := Vector3(.65 if side=="Right" else -.65,-1,.85)
	var normal := pole.slide(axis)
	if normal.length_squared() < .0001: normal = Vector3.RIGHT.slide(axis)
	var offset := normal.normalized()*sqrt(maxf(0,a*a-along*along))
	var bend := shoulder+axis*along+offset
	rotate(arm,Basis(Quaternion((elbow-shoulder).normalized(),(bend-shoulder).normalized())).slerp(Basis.IDENTITY,1-smoothstep(0,.35,weight)))
	var pivot := point(fore)
	rotate(fore,Basis(Quaternion((point(hand)-pivot).normalized(),(shoulder+axis*d-pivot).normalized())))

var rope := 0.0
var windup := 0.0
var release := 0.0
var pull := 0.0
var cat: Node
var cast_start := Vector3(.16,-.12,-.27)

# Wrist targets relative to the moving shoulder. Keep an arc over the
# shoulder instead of interpolating through the chest on release.
func cast_path(t: float) -> Vector3:
	var high := Vector3(.21,.33,-.03)
	var extended := Vector3(.055,.075,-.44)
	var finish := Vector3(-.09,-.18,-.36)
	if t < .09:
		return cast_start.lerp(high,smoothstep(0,.09,t))
	if t < .18:
		return high.lerp(extended,smoothstep(.09,.18,t))
	return extended.lerp(finish,smoothstep(.18,.34,t))

func rope_motion(dt: float) -> void:
	if not cat: return
	var active: bool = cat.head.visible and not actor.deployed
	rope = move_toward(rope,float(active),dt*6)
	var flying: bool = cat.phase == cat.Phase.FLIGHT
	var charging: bool = cat.phase == cat.Phase.CHARGE
	var pulling: bool = cat.phase == cat.Phase.PULL
	windup = move_toward(windup,float(charging),dt*(6.5 if flying else 3.8))
	release = smoothstep(.015,.18,cat.clock)*(1-smoothstep(.24,.51,cat.clock)) if flying else move_toward(release,0.,dt*6)
	pull = move_toward(pull,float(pulling),dt*6)
	var weight := rope*(1-scan)
	if weight <= .001: return
	var effort := sin(PI*cat.kick/cat.finds.recoil_seconds)
	var twist := -.52*windup+.43*release
	rotate("Spine",Basis(Vector3.RIGHT,weight*(.11*windup+.17*effort-.27*release-.05*pull)))
	rotate("Spine2",Basis(Vector3.UP,weight*twist))
	rotate("Head",Basis(Vector3.UP,-weight*twist*.65))
	var shoulder := point("RightArm")
	var hold := Vector3(.34,1.22,-.27)
	var raised := Vector3(.24,.22+.065*cat.charge,.19)
	hold = hold.lerp(shoulder+raised,smoothstep(0,1,windup))
	if flying:
		hold = (shoulder+cast_path(cat.clock)).lerp(hold,smoothstep(.32,.53,cat.clock))
	hold = hold.lerp(Vector3(.12,1.21,-.46),pull)
	hold.z += effort*.22
	hold.y += .012*sin(clock*1.9)
	var guide := Vector3(-.21,1.30,-.31)
	guide = guide.lerp(Vector3(-.18,1.38,-.50),windup)
	guide = guide.lerp(Vector3(-.37,1.09,.04),release)
	guide = guide.lerp(Vector3(-.05,1.16,-.41+.18*effort),pull)
	reach("Right",hold,weight)
	reach("Left",guide,weight)
	# Save the solved wrist before AnimationPlayer samples the next frame.
	if not flying:
		cast_start = point("RightHand")-shoulder

var flag: Node3D
var placement := 0.0

func place(marker: Node3D) -> void:
	# Ownership, route links and saving remain with the accepted world marker.
	# Move only its mesh so restore/removal never creates a second flag.
	if is_instance_valid(flag):
		flag.position = Vector3.ZERO
		flag.show()
	flag = marker.get_child(0)
	flag.hide()
	placement = 0.0

func place_motion(dt: float) -> void:
	if not is_instance_valid(flag): return
	placement += dt
	var down := smoothstep(.08,.51,placement)
	var weight := smoothstep(0,.19,placement)*(1-smoothstep(.53,.9,placement))
	var offset := model.to_local(flag.get_parent_node_3d().global_position)
	var side := clampf(offset.x,-.4,.4)
	rotate("Spine",Basis(Vector3.RIGHT,-.31*down*weight))
	rotate("Spine2",Basis(Vector3.UP,-side*.5*weight))
	rotate("Head",Basis(Vector3.RIGHT,-.15*weight))
	var goal := Vector3(-.32,1.26,-.29).lerp(Vector3(-.19+side*.4,.84,-.51),down)
	reach("Left",goal,weight)
	if placement > .11: flag.show()
	var held: Vector3 = actor.hand_position(false)-Vector3.UP*.74
	flag.position = flag.get_parent_node_3d().to_local(held)*(1-smoothstep(.28,.53,placement))
	if placement >= .9: flag = null
