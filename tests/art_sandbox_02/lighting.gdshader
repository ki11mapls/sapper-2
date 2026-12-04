shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform bool shelter = false;
uniform bool lamp = true;
uniform float clock = 5.0;
uniform float flash = 0.0;
uniform vec2 operator_position = vec2(0.5);
uniform vec2 direction = vec2(0.0, 1.0);
uniform float ambient_gain : hint_range(0.2, 1.8) = 1.0;
uniform float contrast_gain : hint_range(0.6, 1.6) = 1.0;
uniform float character_gain : hint_range(0.0, 1.5) = 0.0;
uniform vec2 world_extent = vec2(640.0, 360.0);
void fragment() {
    vec2 uv = SCREEN_UV;
    vec2 offset = (uv - operator_position) * vec2(1.7778, 1.0);
    float flashlight = lamp ? max(0.0, dot(normalize(offset + vec2(0.0001)), direction)) * exp(-length(offset) * 4.0) : 0.0;
    float fog = sin(uv.y * 24.0 + uv.x * 9.0 + clock * 0.15) * 0.025;
    float flicker = sin(clock * 0.35) * 0.025 + sin(clock * 7.0) * 0.006;
    float shade = clamp(0.36 - flashlight * 0.23 + fog + flicker, 0.0, 0.8);
    vec3 source = texture(screen_texture, uv).rgb;
    vec3 lit = mix(source, vec3(0.018, 0.04, 0.035), shade) * ambient_gain;
    vec2 body_center = operator_position - vec2(0.0, 20.0) / world_extent;
    vec2 dist_world = (uv - body_center) * world_extent;
    float local = exp(-dot(dist_world, dist_world) / (42.0 * 42.0));
    lit += source * character_gain * local;
    lit = (lit - vec3(0.18)) * contrast_gain + vec3(0.18);
    COLOR = vec4(clamp(lit, vec3(0.0), vec3(1.0)), 1.0);
}
