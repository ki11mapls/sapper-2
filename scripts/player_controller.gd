class_name PlayerController
extends CharacterBody2D

var grid: WorldGrid
var speed = 100.0
var frozen = false
var heading = Vector2.DOWN
var elapsed = 0.0
var atlas: Texture2D = preload("res://assets/atlas.png")
var held_item = -1
var tool_power = false
var tool_coil=Vector2.ZERO

func _ready() -> void:
	collision_layer=2
	collision_mask=1
	motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	var shape = CollisionShape2D.new()
	var body = CircleShape2D.new()
	body.radius = 6
	shape.shape = body
	add_child(shape)
	z_index = 5

func _physics_process(delta: float) -> void:
	elapsed += delta
	var direction = Vector2.ZERO
	if not frozen:
		direction = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()
		var aim = get_global_mouse_position()-global_position
		if aim.length() > 5:
			heading = aim.normalized()
	velocity = direction * speed
	move_and_slide()
	queue_redraw()

func _draw() -> void:
	var facing = 0
	if absf(heading.x)>absf(heading.y):
		facing = 1 if heading.x>0 else 3
	elif heading.y<0:
		facing=2
	var frame = facing*2 + (int(elapsed*8)%2 if velocity.length()>1 else 0)
	var idle_offset=1 if velocity.length()<1 and sin(elapsed*2)>0.8 else 0
	draw_texture_rect_region(atlas,Rect2(-16,-25-idle_offset,32,32),Rect2(frame*32,32,32,32))
	draw_line(heading*12+Vector2(0,-5),heading*17+Vector2(0,-5),Color(0.7,0.8,0.5,0.6))
	if held_item==0:
		var coil=tool_coil if tool_coil!=Vector2.ZERO else heading.rotated(sin(elapsed*3)*0.28)*30
		draw_line(Vector2(5,-9),coil,Color("686e62"),2)
		draw_arc(coil,8,0,TAU,12,Color("9b9d7c") if tool_power else Color("434c43"),2)
		draw_rect(Rect2(3,-14,7,9),Color("485c47"))
	elif held_item==1:
		draw_line(Vector2(6,-6),Vector2(10,-21),Color("b8aa85"))
		draw_colored_polygon(PackedVector2Array([Vector2(10,-21),Vector2(19,-18),Vector2(10,-15)]),Color("b28a63"))
	elif held_item==2:
		draw_circle(Vector2(9,-9),6,Color("8c8062"))
		draw_circle(Vector2(9,-9),3,Color("343f35"))
	elif held_item==3:
		draw_rect(Rect2(4,-17,13,9),Color("b7b08c"))
		draw_line(Vector2(8,-16),Vector2(11,-9),Color("6c735e"))
