shader_type spatial;
render_mode cull_disabled;

void fragment() {
	float gray = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(vec3(gray), COLOR.rgb, 0.52);
	ROUGHNESS = 1.0;
}
