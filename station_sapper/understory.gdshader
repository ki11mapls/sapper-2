shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap;
uniform sampler2D opacity : filter_linear_mipmap;
void fragment() {
	ALBEDO = texture(leaves, UV).rgb * 1.36 + vec3(.103,.134,.042);
	ALPHA = texture(opacity, UV).r;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.88;
}
