shader_type spatial;
render_mode cull_back;

uniform vec4 grass_color : source_color = vec4(0.34, 0.39, 0.22, 1.0);
uniform vec4 soil_color : source_color = vec4(0.46, 0.39, 0.26, 1.0);
instance uniform vec2 patch_size = vec2(20.0);

varying vec2 field_pos;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1, 0)), f.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1)), f.x), f.y);
}

void vertex() {
	field_pos = VERTEX.xz + MODEL_MATRIX[3].xz;
}

void fragment() {
	vec2 edge = min(UV, vec2(1.0) - UV) * patch_size;
	float inset = min(edge.x, edge.y);
	float uneven = 2.8 * grain(field_pos * 0.42) + 0.4 * grain(field_pos * 2.1);
	float border = smoothstep(0.0, 2.3, inset - uneven);
	if (border < hash21(floor(field_pos * 58.0))) {
		discard;
	}
	float patches = grain(field_pos * 0.29);
	float clumps = grain(field_pos * 2.5);
	float fine = grain(field_pos * 28.0);
	float dry = smoothstep(0.46, 0.74, patches * 0.69 + clumps * 0.23);
	ALBEDO = mix(grass_color.rgb, soil_color.rgb, dry) * (0.84 + clumps * 0.23 + fine * 0.12);
	ROUGHNESS = 0.92;
	SPECULAR = 0.14;
}
