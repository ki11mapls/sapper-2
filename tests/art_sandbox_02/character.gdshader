shader_type canvas_item;
render_mode unshaded;
uniform bool binary_alpha = true;
void fragment() {
    vec4 source = texture(TEXTURE, UV);
    // Display-only threshold. The raw-derived PNG files retain original alpha.
    if (binary_alpha) source.a = step(0.5, source.a);
    COLOR = source;
}
