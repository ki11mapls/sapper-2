shader_type spatial;
uniform sampler2D mineral : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color;
uniform int kind;
varying vec3 p;
varying vec3 n;
varying float height;

void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n = MODEL_NORMAL_MATRIX*NORMAL;
	height = VERTEX.y;
}

void fragment(){
	vec3 w = pow(abs(normalize(n)),vec3(6.));
	w /= dot(w,vec3(1.));
	vec3 grit = texture(mineral,p.zy*.5).rgb*w.x + texture(mineral,p.xz*.5).rgb*w.y + texture(mineral,p.xy*.5).rgb*w.z;
	vec2 uv = abs(n.y)>.65 ? p.xz : vec2(abs(n.x)>abs(n.z)?p.z:p.x,p.y);
	float dirt = texture(grain,uv/3.).r;
	float grainy = texture(grain,uv/3.+.41).r;
	float patch = texture(mineral,uv*.077).g;
	float stain = smoothstep(.19,.42,patch*.68+grit.r*.32+dirt*.45);
	vec3 base = tint * .71;
	if(kind==1 || kind==4){
		vec2 b = uv/vec2(.26,.084);
		b.x += mod(floor(b.y),2.)*.5;
		vec2 edge = abs(fract(b)-.5);
		float joint = smoothstep(.39,.5,max(edge.x*.89,edge.y));
		vec3 bricks = mix(vec3(.38,.202,.128),vec3(.47,.42,.33),joint);
		if(kind==4){
			float flake = smoothstep(.49,.65,patch*.51+grit.r*.29+dirt*.34);
			base = mix(bricks,base,flake);
		} else base = mix(base,bricks,(1.-smoothstep(.37,.51,patch*.7+grit.r*.3+dirt*.32))*(1.-w.y));
		if(kind==1) base *= mix(vec3(.42,.49,.32),vec3(1.),smoothstep(-.8,.56,height+dirt));
	}
	if(kind==2){
		vec2 gap=abs(fract(uv/2.)-.5);
		base *= 1.-.44*smoothstep(.492,.5,max(gap.x,gap.y));
	}
	if(kind==3){
		float rust = smoothstep( .82,1.07,dirt+grainy*.47+patch*.47);
		base = mix(base,vec3(.36,.195,.121),rust*.8);
	}
	float k = kind==3 ? .42 : (kind==5 ? .21 : 1.);
	ALBEDO = base * mix(vec3(1.),clamp(.26+grit*.84+dirt*.63+stain*.13,vec3(.33),vec3(1.54)),k);
	ROUGHNESS = .91;
	SPECULAR = .19;
}
