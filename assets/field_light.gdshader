shader_type canvas_item;
render_mode unshaded;
uniform vec2 operator_position = vec2(0.5);
uniform vec2 direction = vec2(0.0,1.0);
uniform float clock = 0.0;
void fragment() {
	vec2 pixel = floor(UV * vec2(640.0,360.0));
	vec2 offset = (UV-operator_position)*vec2(1.7778,1.0);
	float radius = length(offset);
	float beam = max(0.0,dot(normalize(offset+vec2(0.0001)),direction));
	float falloff = smoothstep(0.12,0.7,radius) * (1.0-beam*0.42);
	float edge = smoothstep(0.3,0.8,length((UV-0.5)*vec2(1.4,1.0)));
	float dither = mod(pixel.x+pixel.y,2.0)*0.018;
	float fog = sin(UV.y*26.0+UV.x*8.0+clock*0.12)*0.018;
	COLOR=vec4(0.015,0.035,0.03,clamp(falloff*0.27+edge*0.12+fog+dither,0.0,0.42));
}
