extends PlayerController
const Art=preload("res://field/art_catalog.gd")
var held_flag: Sprite2D
func _ready() -> void:
	super._ready()
	held_flag=Sprite2D.new()
	held_flag.texture=Art.texture("equipment",0,0,3)
	var box=Art.bounds(held_flag.texture)
	held_flag.scale=Vector2.ONE*(18/box.size.y)
	held_flag.position=Vector2(10,-12)
	held_flag.material=ShaderMaterial.new()
	held_flag.material.shader=preload("res://assets/flag_color.gdshader")
	add_child(held_flag)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	held_flag.visible=held_item in [1,2]
	held_flag.material.set_shader_parameter("flag_color",Color("d6d3be") if held_item==1 else Color("c84f40"))

func _draw() -> void:
	var direction=0
	if absf(heading.x)>absf(heading.y): direction=1 if heading.x>0 else 3
	elif heading.y<0: direction=2
	var frame=direction*2+(int(elapsed*8)%2 if velocity.length()>1 else 0)
	var texture=Art.texture("sapper",128,2,frame)
	var box=Art.bounds(texture)
	var factor=46.5/maxf(box.size.y,1)
	var origin=Vector2(-box.get_center().x*factor,5-box.end.y*factor)
	draw_texture_rect(texture,Rect2(origin,texture.get_size()*factor),false)
	if held_item>=0:
		if held_item in [1,2]: return
		var indices=[2,3,3,1]
		if held_item<indices.size():
			var tool=Art.texture("equipment",128,3,indices[held_item])
			var bounds=Art.bounds(tool)
			var size=34.0 if held_item==0 else 16.0
			var k=size/maxf(bounds.size.y,1)
			var anchor=Vector2(9,-10)
			if held_item==0:
				var handle=Vector2(bounds.end.x-2,bounds.position.y+2)
				var coil=Vector2(bounds.position.x+bounds.size.x*0.18,bounds.end.y-bounds.size.y*0.10)
				var hand=Vector2(5,-12)
				var target=(tool_coil if tool_coil!=Vector2.ZERO else heading*30)-hand
				var delta=coil-handle
				var scale_factor=target.length()/maxf(delta.length(),1)
				draw_set_transform(hand,target.angle()-delta.angle(),Vector2.ONE*scale_factor)
				draw_texture(tool,-handle)
				draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
				return
			draw_texture_rect(tool,Rect2(anchor-bounds.get_center()*k,tool.get_size()*k),false)

