shader_type spatial;
render_mode diffuse_burley;
uniform vec4 base_color : source_color = vec4(0.41, 0.41, 0.41, 1.0);
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz / 4.0;
	vec2 derivative = max(fwidth(p), vec2(0.0001));
	vec2 grid = abs(fract(p - 0.5) - 0.5) / derivative;
	float line = 1.0 - min(min(grid.x, grid.y), 1.0);
	ALBEDO = base_color.rgb + vec3(line * 0.035);
	ROUGHNESS = 1.0;
}
