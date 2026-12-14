extends Node3D
# All geometry here is decorative. Coordinates on the bench are relative to its seat.
var game
var signs := []
var man: Node3D
var body: Node3D
var head: Node3D
var sleeve: Node3D
var elbow: Node3D
var drag := 0.
var cigarette: Node3D
var clock := 0.
var laugh := 0.
var cough := 0.
var surprise := 0.
var paints := {}
var bike: Node3D
var shot_time := 0.
var last_shot := ""
var saved_basis: Basis
var blend := 0.
const COAT="485851"
const CAP="494333"
const PANTS="383a39"
const SKIN="b5836a"
const HAIR="aaa59a"
const BOOT="362c26"
const STEEL="645846"
const PAINT="385c57"

func joint(parent,at):
	var n=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n

func mesh(parent,resource,at,color):
	var n=MeshInstance3D.new()
	n.mesh=resource
	parent.add_child(n)
	n.position=at
	if not paints.has(color):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(color)
		mat.roughness=.88
		paints[color]=mat
	n.material_override=paints[color]
	return n

func oval(parent,at,size,color):
	var sphere=SphereMesh.new()
	sphere.radial_segments=18
	sphere.rings=10
	var n=mesh(parent,sphere,at,color)
	n.scale=size
	return n

func box(parent,at,size,color):
	var b=BoxMesh.new()
	b.size=size
	return mesh(parent,b,at,color)

func rod(parent,a,b,r,color,r2=-1.):
	var tube=CylinderMesh.new()
	tube.radial_segments=12
	tube.height=a.distance_to(b)
	tube.bottom_radius=r
	tube.top_radius=r if r2<0 else r2
	var n=mesh(parent,tube,(a+b)*.5,color)
	n.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	return n

func build(session,locations):
	game=session
	name="StoryProps"
	for i in locations.size():
		var p=game.surface([locations[i].x,-locations[i].z])
		signs.append(p)
		signboard(p,i)
	man=joint(self,Vector3(144.14,30.574,-95.93))
	man.name="Operator"
	operator_model()
	bike=joint(self,Vector3(145.65,30.05,-95.52))
	bike.name="Roadster"
	bike.rotation=Vector3(-.14,-.38,0)
	roadster()
	game.level.director=self

func signboard(at,i):
	var n=joint(self,at)
	n.rotation=Vector3(.04,[.38,-.37,.54][i],[-.07,.04,-.11][i])
	rod(n,Vector3.DOWN*.18,Vector3.UP*1.52,.045,"69503b")
	var board=box(n,Vector3.UP*1.24,Vector3(1.09,.49,.038),"934b3c")
	# Mottled oxide and flaked paint in the box mesh's own UVs.
	var mat=board.material_override.duplicate()
	var noise=FastNoiseLite.new()
	noise.seed=183+i
	noise.frequency=.061
	var img=Image.create(256,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 256:
			var edge=min(min(x,255-x),min(y,127-y))
			var v=noise.get_noise_2d(x,y)
			var col=Color("90483a").lerp(Color("ac7660"),clampf(.42+v,0,1))
			if v>.48 or edge<3+v*12:col=Color("563b2b")
			elif edge>5 and edge<8 and v>-.28:col=Color("c4b393")
			img.set_pixel(x,y,col)
	img.generate_mipmaps()
	mat.albedo_color=Color.WHITE
	mat.albedo_texture=ImageTexture.create_from_image(img)
	board.material_override=mat
	for side in [-1,1]:
		var label=Label3D.new()
		label.text="ОСТОРОЖНО!\nМИНЫ" if i==1 else "МИНЫ"
		label.position=Vector3(0,1.24,.022*side)
		label.rotation.y=PI if side<0 else 0
		label.font_size=64
		label.pixel_size=.0021 if i==1 else .0041
		label.modulate=Color("dfd0a6")
		label.outline_size=0
		label.shaded=true
		n.add_child(label)
		for y in [1.05,1.43]:oval(n,Vector3(.46*side,y,.024),Vector3(.029,.029,.012),STEEL)

func operator_model():
	oval(man,Vector3(0,.098,0),Vector3(.39,.21,.265),PANTS)
	for side in [-1,1]:
		var x=side*.116
		var knee=Vector3(x*1.27,.045,.405)
		var ankle=Vector3(x*1.32,-.395,.46+side*.046)
		rod(man,Vector3(x,.097,0),knee,.103,PANTS,.083)
		oval(man,knee,Vector3(.17,.17,.17),PANTS)
		rod(man,knee,ankle,.084,PANTS,.062)
		rod(man,ankle,ankle+Vector3.UP*.11,.075,BOOT)
		oval(man,ankle+Vector3(0,-.045,.055),Vector3(.154,.127,.276),BOOT)
		box(man,ankle+Vector3(0,-.106,.054),Vector3(.14,.033,.25),"242321")
	body=joint(man,Vector3(0,.12,0))
	oval(body,Vector3(0,.235,0),Vector3(.445,.565,.31),COAT)
	rod(body,Vector3(0,.04,0),Vector3(0,.38,0),.21,COAT,.226).scale.z=.69
	oval(body,Vector3(0,.39,0),Vector3(.53,.225,.29),COAT)
	rod(body,Vector3(0,.408,0),Vector3(0,.56,.05),.091,SKIN)
	for side in [-1,1]:
		oval(body,Vector3(.07*side,.462,.093),Vector3(.112,.13,.057),CAP).rotation.z=side*-.42
		box(body,Vector3(.112*side,.30,.129),Vector3(.104,.09,.024),"414e49")
		box(body,Vector3(.112*side,.34,.145),Vector3(.111,.025,.014),COAT)
	for y in [.11,.2,.29,.38]:oval(body,Vector3(0,y,.158),Vector3(.021,.021,.014),STEEL)
	head=joint(body,Vector3(0,.566,.052))
	oval(head,Vector3(0,.022,0),Vector3(.218,.268,.218),SKIN)
	oval(head,Vector3(0,-.053,.04),Vector3(.204,.191,.184),HAIR)
	for side in [-1,1]:
		oval(head,Vector3(.105*side,.013,0),Vector3(.041,.074,.042),SKIN)
		oval(head,Vector3(.084*side,.04,-.012),Vector3(.065,.15,.15),HAIR)
		oval(head,Vector3(.044*side,.023,.099),Vector3(.027,.011,.014),"392c21")
		oval(head,Vector3(.045*side,.042,.098),Vector3(.061,.016,.023),HAIR).rotation.z=side*-.18
		oval(head,Vector3(.022*side,-.028,.138),Vector3(.067,.029,.023),"d0c8b7").rotation.z=side*-.2
	oval(head,Vector3(0,0,.118),Vector3(.046,.065,.065),SKIN)
	oval(head,Vector3(0,-.048,.13),Vector3(.054,.01,.012),BOOT)
	oval(head,Vector3(0,.118,-.012),Vector3(.254,.127,.265),CAP)
	oval(head,Vector3(0,.093,.092),Vector3(.233,.03,.184),"393627")
	for side in [-1,1]:
		var shoulder=Vector3(.21*side,.388,0)
		var pivot=Vector3(.245*side,.126,.09)
		var upper=rod(body,shoulder,pivot,.085,COAT,.071)
		var arm=joint(body,pivot)
		oval(arm,Vector3.ZERO,Vector3.ONE*.15,COAT)
		rod(arm,Vector3.ZERO,Vector3(0,0,.237),.074,COAT,.054)
		rod(arm,Vector3(0,0,.213),Vector3(0,0,.25),.057,CAP)
		oval(arm,Vector3(0,0,.29),Vector3(.092,.083,.134),SKIN)
		oval(arm,Vector3(-.038*side,.023,.292),Vector3(.041,.041,.08),SKIN)
		arm.rotation=Vector3(.37,-.34*side,0)
		if side==1:
			sleeve=upper
			elbow=arm
			cigarette=joint(arm,Vector3(-.026,.018,.327))
			rod(cigarette,Vector3.ZERO,Vector3(.064,0,.017),.005,"e4d7ba")
			oval(cigarette,Vector3(.064,0,.017),Vector3.ONE*.012,"cf572e")

func roadster():
	for x in [-.54,.54]:
		var hub=Vector3(x,.339,0)
		for radius in [.318,.294]:
			var ring=TorusMesh.new()
			ring.inner_radius=radius-(.021 if radius>.30 else .006)
			ring.outer_radius=2*radius-ring.inner_radius
			ring.rings=48
			ring.ring_segments=8
			mesh(bike,ring,hub,"292821" if radius>.30 else STEEL).rotation.x=PI/2
		for i in 16:
			rod(bike,hub,hub+Vector3.UP.rotated(Vector3.BACK,i*PI/8)*.29,.0028,"908774")
		rod(bike,hub-Vector3.BACK*.045,hub+Vector3.BACK*.045,.026,STEEL)
	var saddle=Vector3(-.225,.86,0)
	var crank=Vector3(-.09,.32,0)
	var front=Vector3(.355,.85,0)
	for pair in [[saddle,crank],[crank,front],[front,saddle],[saddle,Vector3(-.54,.34,0)],[crank,Vector3(-.54,.34,0)],[front,Vector3(.54,.34,0)]]:
		rod(bike,pair[0],pair[1],.017,PAINT)
	rod(bike,saddle,saddle+Vector3.UP*.095,.014,STEEL)
	oval(bike,saddle+Vector3.UP*.1,Vector3(.25,.075,.163),BOOT)
	var bar=Vector3(.348,1,0)
	rod(bike,front,bar,.016,STEEL)
	rod(bike,bar-Vector3.BACK*.24,bar+Vector3.BACK*.24,.013,STEEL)
	for s in [-1,1]:
		var end=bar+Vector3.BACK*.24*s
		rod(bike,end,end-Vector3.RIGHT*.116,.02,BOOT)
		rod(bike,crank,crank+Vector3(0,.125*s,.08*s),.013,STEEL)
		box(bike,crank+Vector3(0,.125*s,.11*s),Vector3(.07,.024,.094),BOOT)
		rod(bike,crank+Vector3(0,.078*s,.054),Vector3(-.54,.34+.024*s,.054),.006,BOOT)
	box(bike,Vector3(-.577,.744,0),Vector3(.45,.019,.152),STEEL)
	rod(bike,Vector3(-.54,.34,0),Vector3(-.7,.74,0),.01,STEEL)

func react(action):
	match action:
		"laugh","chuckle":laugh=1.65
		"cough":cough=1.35
		"surprise":surprise=1.4

func direct(dt,id,action,entry,ending):
	clock+=dt
	laugh=maxf(0,laugh-dt)
	cough=maxf(0,cough-dt)
	surprise=maxf(0,surprise-dt)
	var rel=game.player.position-man.position
	var yaw=clampf(atan2(rel.x,rel.z),-1.28,1.28) if rel.length()<7 else -.35
	if action!=last_shot:
		last_shot=action
		shot_time=0.
	shot_time+=dt
	if action=="slope" and shot_time<1.3:yaw=-1.18
	var motion=sin(clock*24)*minf(1,laugh)*.09+sin(clock*17)*minf(1,cough)*.07
	body.rotation.y=lerp_angle(body.rotation.y,yaw*.32,1-exp(-4*dt))
	body.rotation.x=.22+.022*sin(clock*1.85)+motion-.18*minf(1,surprise)
	head.rotation.y=lerp_angle(head.rotation.y,yaw*.68,1-exp(-6*dt))
	head.rotation.x=-.26-.12*minf(1,laugh+surprise)+motion
	var smoke=smoothstep(.55,.93,sin(clock*.9))*float(laugh+cough+surprise<=0)
	drag=lerpf(drag,smoke,1-exp(-7*dt))
	# Keep the cuff and the cigarette on the same hand as the head turns.
	var shoulder=Vector3(.21,.388,0)
	var mouth=head.transform*Vector3(.043,-.043,.18)
	var wrist=Vector3(.137,.023,.386).lerp(mouth,drag)
	var axis=(wrist-shoulder).normalized()
	var along=(shoulder.distance_squared_to(wrist)+.281**2-.31**2)/(2*shoulder.distance_to(wrist))
	var bend=Vector3(.52,-1,.37).slide(axis).normalized()
	elbow.position=shoulder+axis*along+bend*sqrt(maxf(0,.281**2-along**2))
	sleeve.position=(shoulder+elbow.position)*.5
	sleeve.quaternion=Quaternion(Vector3.UP,(elbow.position-shoulder).normalized())
	elbow.quaternion=Quaternion(Vector3.BACK,(wrist-elbow.position).normalized())
	var next="" if ending<0 else "end"
	if id=="van":next="van"
	if id=="operator":next="road" if action=="road" and shot_time<3.6 else "bench"
	frame(next,entry,dt)

func frame(shot,entry,dt):
	var cam=game.camera
	if shot=="" and blend==0:return
	if blend==0:saved_basis=cam.basis
	blend=move_toward(blend,0. if shot=="" else 1.,dt*1.7)
	var target=Vector3(26.55,1.86,-17.65)
	var eye=Vector3(29.8,3.54,-14.5)
	var size=5.1
	if shot=="bench":
		target=man.position.lerp(game.player.position,.4)+Vector3.UP*.32
		var offset=game.player.position-man.position
		var side=-1. if offset.x*offset.z>0 else 1.
		eye=target+Vector3(2.5*side,1.48,3.45)
		if entry=="ServiceGate":eye.x-=.55
		size=4.5
	elif shot=="road":
		# Follow the bicycle towards the north service drive.
		target=Vector3(141,29,-126)
		eye=Vector3(146,38,-115)
		size=12.
	elif shot=="end":
		target=Vector3(153,32,-105)
		eye=Vector3(145,35,-93)
		size=10.
	if shot=="":
		cam.basis=cam.basis.slerp(saved_basis,1-exp(-9*dt))
		var perspective=cam.projection==Camera3D.PROJECTION_PERSPECTIVE
		var distance=game.level.view_distance if perspective else 50.
		cam.position=cam.position.lerp(game.player.position+Vector3.UP*.9+saved_basis.z*distance,1-exp(-8*dt))
		cam.size=lerpf(cam.size,15./game.level.camera_zoom,1-exp(-8*dt))
		if blend==0:cam.basis=saved_basis
		return
	var basis=Basis.looking_at(target-eye)
	var speed=1-exp(-dt*(3.25 if shot in ["road","end"] else 5.))
	var ortho_distance=4.5 if shot=="van" else (5. if shot=="bench" else 24.)
	var dist=ortho_distance if cam.projection==Camera3D.PROJECTION_ORTHOGONAL else size*.57/tan(deg_to_rad(cam.fov*.5))
	cam.basis=cam.basis.slerp(basis,speed)
	cam.position=cam.position.lerp(target+cam.basis.z*dist,speed)
	cam.size=lerpf(cam.size,size,speed)
