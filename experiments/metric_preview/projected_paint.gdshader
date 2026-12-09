shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform sampler2D artwork : source_color, filter_nearest, repeat_disable;
uniform mat4 reference_view;
uniform float inv_tan_vertical;
uniform float aspect;
varying vec3 world_point;
void vertex() { world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 p = (reference_view * vec4(world_point,1.0)).xyz;
	vec2 uv = vec2(0.5 + p.x / -p.z * inv_tan_vertical / aspect * 0.5, 0.5 - p.y / -p.z * inv_tan_vertical * 0.5);
	ALBEDO = texture(artwork,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
	ROUGHNESS = 1.0;
}
