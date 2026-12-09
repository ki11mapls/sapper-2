shader_type spatial;
render_mode diffuse_lambert;
uniform vec4 shallow : source_color = vec4(0.13, 0.19, 0.19, 1.0);
uniform vec4 ripple : source_color = vec4(0.27, 0.32, 0.29, 1.0);
varying vec3 world_position;
void vertex() { world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 cell = floor(world_position.xz * 22.0);
	float wave = sin(cell.x * 0.17 + cell.y * 0.23 + TIME * 0.9);
	float line = step(0.96, wave) * step(0.3, fract(sin(floor(cell.x / 7.0) * 45.17 + floor(cell.y / 3.0) * 17.43) * 985.2));
	ALBEDO = mix(shallow.rgb, ripple.rgb, line * 0.65);
	ROUGHNESS = 0.28;
	METALLIC = 0.25;
}
