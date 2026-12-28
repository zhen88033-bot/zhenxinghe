shader_type spatial;


float ripple(vec2 p) {
	return 0.0028 * sin(length(p) * 32.0 - TIME * 3.2)
		+ 0.0013 * sin(dot(p, vec2(19.0, 13.0)) + TIME * 1.8);
}

void fragment() {
	vec2 p = (UV - 0.5) * 1.5;
	float r = length(p);
	if (r > 0.735) discard;
	// 落水点在出水嘴前方，边缘靠石壁处波幅衰减。
	p.y -= 0.18;
	float wave = ripple(p);
	float dx = (ripple(p + vec2(0.005, 0.0)) - wave) / 0.005;
	float dz = (ripple(p + vec2(0.0, 0.005)) - wave) / 0.005;
	NORMAL = normalize(mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(-dx, 1.0, -dz));
	float rim = smoothstep(0.44,0.72,r);
	ALBEDO = mix(vec3(0.023,0.065,0.066),vec3(0.095,0.143,0.102),rim) + wave*1.4;
	float crest = pow(max(0.0,sin(length(p)*32.0-TIME*3.2)),8.0);
	ALBEDO += vec3(0.036,0.075,0.070)*crest*(1.0-rim);
	ALBEDO *= 1.0-0.48*rim;
	ROUGHNESS = mix(0.11,0.25,rim);
	SPECULAR = 0.43;
}
