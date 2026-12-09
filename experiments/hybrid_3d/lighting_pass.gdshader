shader_type spatial;
render_mode diffuse_lambert, specular_disabled, fog_disabled;
void fragment() {
	// Leave headroom for local lamps; the compositing shader compensates this gain.
	ALBEDO = vec3(0.25);
	ROUGHNESS = 1.0;
}
