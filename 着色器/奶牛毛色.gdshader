shader_type spatial;

uniform sampler2D coat_tex : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float pattern = 0.0;
varying vec3 coat_pos;

void vertex() {
	coat_pos = VERTEX;
}

float marking(vec2 p, vec2 center, vec2 size) {
	vec2 d = p - center;
	d.y = atan(sin(d.y), cos(d.y));
	return 1.0 - length(d / size);
}

void fragment() {
	vec2 p = vec2(coat_pos.z, atan(coat_pos.x, coat_pos.y - 1.03));
	float shift = sin(pattern * 2.17);
	float flank = marking(p, vec2(-0.42 + shift * 0.19, 0.96), vec2(0.44, 0.91));
	flank = max(flank, marking(p, vec2(-0.17 + shift * 0.20, 1.25), vec2(0.26, 0.72)));
	float rump = marking(p, vec2(0.68, 0.86 - shift * 0.28), vec2(0.34, 0.93));
	float shoulder = marking(p, vec2(-0.53, -0.85 + shift * 0.31), vec2(0.51, 0.94));
	float saddle = marking(p, vec2(0.34 - shift * 0.16, -0.82), vec2(0.33, 0.96));
	float lobe = max(max(flank, rump), max(shoulder, saddle));
	float edge = sin(p.x * 23.0 + p.y * 5.0) * sin(p.y * 10.0 - p.x * 15.0);
	float black = smoothstep(-0.05, 0.015, lobe + edge * 0.075);
	float speckle = texture(coat_tex, p * vec2(42.0, 15.0)).g;
	vec3 cream = mix(vec3(0.49, 0.40, 0.30), vec3(0.73, 0.70, 0.64), smoothstep(0.64, 1.0, coat_pos.y));
	ALBEDO = mix(cream, vec3(0.031, 0.025, 0.022), black) * (0.95 + speckle * 0.10);
	ROUGHNESS = mix(0.83, 0.68, black);
	SPECULAR = 0.26;
}
