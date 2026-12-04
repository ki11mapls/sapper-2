shader_type canvas_item;
render_mode unshaded;
uniform bool shelter=true;
uniform bool lamp=true;
uniform float clock=0.0;
uniform float flash=0.0;
uniform vec2 operator_position=vec2(0.5);
uniform vec2 direction=vec2(0.0,1.0);
void fragment(){
	vec2 uv=floor(UV*vec2(640.0,360.0))/vec2(640.0,360.0);
	vec2 offset=(uv-operator_position)*vec2(1.7778,1.0);
	float flashlight=lamp ? max(0.0,dot(normalize(offset+0.0001),direction))*exp(-length(offset)*4.0) : 0.0;
	float local=exp(-length((uv-vec2(0.635,0.36))*vec2(1.78,1.0))*6.0);
	float fog=sin(uv.y*24.0+uv.x*9.0+clock*0.15)*0.025;
	float flicker=sin(clock*0.35)*0.025+sin(clock*7.0)*0.006;
	float shade=shelter ? 0.68-local*0.57 : 0.36-flashlight*0.23+fog+flicker;
	vec3 tint=shelter ? vec3(0.055,0.035,0.012) : vec3(0.018,0.04,0.035);
	COLOR=vec4(mix(tint,vec3(0.85,0.8,0.6),flash),clamp(shade+flash*0.5,0.0,0.8));
}
