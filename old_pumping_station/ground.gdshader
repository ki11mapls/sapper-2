shader_type spatial;

// Ground is linear RGB in the glTF COLOR_0 stream. Compatibility lights in sRGB.
void vertex() {
    if (OUTPUT_IS_SRGB) {
        COLOR.rgb = 1.055 * pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0/2.4)) - 0.055;
    }
}

void fragment() {
    ALBEDO = COLOR.rgb;
    ROUGHNESS = 0.96;
    SPECULAR = 0.13;
}
