class_name PhysicalFlag
extends Node2D

var elapsed=0.0
var sprite: Sprite2D
var flag_type="white"

func _ready() -> void:
	z_index=0
	sprite=Sprite2D.new()
	sprite.texture=GameArt.texture("equipment",0,0,3)
	var box=GameArt.bounds(sprite.texture)
	sprite.centered=false
	sprite.offset=-Vector2(box.position.x+box.size.x*0.13,box.end.y)
	sprite.scale=Vector2.ONE*(28.0/box.size.y)
	add_child(sprite)
	sprite.material=ShaderMaterial.new()
	sprite.material.shader=preload("res://assets/flag_color.gdshader")
	sprite.material.set_shader_parameter("flag_color",Color("d6d3be") if flag_type=="white" else Color("c84f40"))

func _process(delta: float) -> void:
	elapsed+=delta
	sprite.skew=sin(elapsed*3+position.x)*0.025
