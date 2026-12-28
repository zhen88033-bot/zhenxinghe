shader_type spatial;

global uniform vec4 climate;
uniform sampler2D grain_tex : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform vec4 base_tint : source_color = vec4(0.48, 0.40, 0.30, 1.0);
// 轮距、车辙半宽、车辙是否沿本地 X 轴、地面蓄湿系数。
instance uniform vec4 tracks = vec4(0.0);
varying vec2 ground_pos;
varying vec2 world_pos;

float soil_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float soil_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(soil_hash(cell), soil_hash(cell + vec2(1, 0)), f.x),
		mix(soil_hash(cell + vec2(0, 1)), soil_hash(cell + vec2(1)), f.x), f.y);
}

void vertex() {
	ground_pos = VERTEX.xz;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 grains = texture(grain_tex, world_pos * 3.2).rg;
	float patches = soil_noise(world_pos * 0.58);
	float clods = soil_noise(world_pos * 7.5);
	float grit = smoothstep(0.49, 0.75, grains.r);
	vec2 axis = mix(ground_pos, ground_pos.yx, tracks.z);
	float center = axis.x - 0.14 * sin(axis.y * 0.18);
	float width = abs(abs(center) - tracks.x * 0.5);
	float worn = (1.0 - smoothstep(tracks.y * 0.35, max(0.01, tracks.y), width)) * step(0.01, tracks.y);
	float puddle = smoothstep(0.57, 0.8, patches * 0.75 + clods * 0.25 + worn * 0.08 + tracks.w * 0.12);
	float damp = clamp(puddle * (0.30 + climate.y * 0.58), 0.0, 0.88);
	float tread = worn * (0.5 + 0.5 * sin(axis.y * 37.0 + axis.x * 14.0));
	vec3 dry = base_tint.rgb * (0.64 + patches * 0.25 + clods * 0.24 + grit * 0.15 - worn * 0.09 - tread * 0.045);
	ALBEDO = mix(dry, dry * vec3(0.62, 0.68, 0.69), damp);
	ALBEDO = mix(ALBEDO, mix(dry, vec3(0.58, 0.61, 0.62), 0.64), climate.w * (1.0 - worn * 0.50) * 0.63);
	ROUGHNESS = mix(0.94, 0.43, damp);
	SPECULAR = mix(0.19, 0.36, damp);
	NORMAL_MAP = vec3(0.5 + (grains.r - 0.5) * 0.22, 0.5 + (grains.g - 0.5) * 0.22, 1.0);
	NORMAL_MAP_DEPTH = 0.52;
}
