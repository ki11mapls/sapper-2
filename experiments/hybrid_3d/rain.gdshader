shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	VERTEX.y -= mod(TIME * 7.0 + INSTANCE_CUSTOM.x * 9.0, 9.0);
	VERTEX.x -= mod(TIME * 1.2 + INSTANCE_CUSTOM.x * 1.54, 1.54);
}
void fragment() {
	ALBEDO = vec3(0.48, 0.58, 0.62);
	ALPHA = 0.18;
}
