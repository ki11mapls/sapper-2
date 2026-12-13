shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D drift : repeat_enable, filter_linear_mipmap;
uniform bool shaft = false;
uniform float strength = 0.13;
void fragment(){
	if(shaft){
		float t = UV.y;
		ALBEDO = vec3(1.,.79,.49);
		ALPHA = strength * pow(abs(dot(normalize(NORMAL),VIEW)),2.) * smoothstep(.0,.08,t) * (1.-smoothstep(.06,.98,t));
	}else{
		vec2 p = UV*vec2(2.,1.)+vec2(TIME*.006,0.);
		float v = texture(drift,p).g;
		float fade = 1.-smoothstep(.11,.5,length(UV-.5));
		ALBEDO = vec3(.54,.62,.68);
		ALPHA = strength*fade*(.48+v);
	}
}
