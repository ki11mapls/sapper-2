shader_type spatial;
uniform sampler2D road_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slate_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 slope;
varying vec3 palette;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	palette = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	TANGENT = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = world.xz;
	// Physical scan areas in metres. Mirror the non-repeating axis of Forest Path.
	vec2 path_uv = p / vec2(2.0, 4.0);
	path_uv.y = abs(mod(path_uv.y, 2.0) - 1.0);
	vec3 weights = pow(abs(slope),vec3(4.0));
	weights /= dot(weights,vec3(1.0));
	vec3 rock = texture(slate_color,world.zy/2.0).rgb * weights.x
		+ texture(slate_color,p/2.0).rgb * weights.y
		+ texture(slate_color,world.xy/2.0).rgb * weights.z;
	float ratio = palette.r / max(palette.g, 0.01);
	float trail = smoothstep(1.14, 1.245, ratio) * smoothstep(0.30, 0.43, palette.g);
	float rut = 1.0 - smoothstep(0.45, 0.56, palette.g);
	float grass = 1.0 - smoothstep(1.045, 1.135, ratio);
	float stone = smoothstep(0.14, 0.39, 1.0 - slope.y);
	float mottling = texture(floor_color,p/3.).r;
	float broad = texture(slate_color,p/14.).r;
	float variation = (mottling-.4)*3. + (broad-.5)*2.;
	trail = smoothstep(.08,.94,trail + variation*.33);
	grass = clamp(grass * 0.7 + 0.23 + variation * 0.18, 0.0, 1.0);
	vec3 soil = mix(texture(floor_color,p/3.0).rgb, texture(grass_color,p/0.89).rgb, grass);
	vec3 gravel = texture(road_color,p/2.0).rgb;
	vec3 track = mix(texture(path_color,path_uv).rgb*vec3(1.,1.26,1.39), gravel, clamp(.46 + .41*rut + variation*.27,.1,.97));
	track = mix(track,soil,.18 + .16*variation);
	track *= clamp(.93 + .48*variation,.61,1.27);
	float wet = (1.-smoothstep(-.36,.62,world.y+variation*.29));
	soil *= mix(vec3(1.),vec3(.54,.65,.59),wet);
	ALBEDO = mix(mix(soil * vec3(0.88,1.0,0.94),rock,stone), track * (1.0 - rut * 0.22), trail);
	vec3 soil_n = mix(texture(floor_normal,p/3.0).rgb,texture(grass_normal,p/0.89).rgb,grass);
	vec3 trail_n = texture(path_normal,path_uv).rgb;
	if(mod(p.y/4.,2.)<1.) trail_n.g = 1.-trail_n.g;
	vec3 track_n = mix(trail_n,texture(road_normal,p/2.0).rgb,0.32 + 0.65 * rut);
	NORMAL_MAP = mix(mix(soil_n,texture(slate_normal,p/2.0).rgb,stone),track_n,trail);
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = 0.92 - 0.23 * trail * rut - .37*wet;
	SPECULAR = 0.18;
}
