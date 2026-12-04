shader_type canvas_item;
uniform vec4 flag_color : source_color=vec4(1.0);
void fragment(){
	vec4 c=texture(TEXTURE,UV);
	if(UV.x>0.24 && UV.y<0.65 && c.r>c.g*1.05 && c.r>c.b*1.2 && c.r>0.18){c.rgb=flag_color.rgb*(0.4+c.r*0.6);}
	COLOR=c;
}
