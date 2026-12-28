shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

global uniform vec4 climate;
uniform sampler2D film_tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 film_pos;

void vertex() {
	film_pos = VERTEX;
	// 每道拱条固定膜面，横跨两条拱之间才有细微鼓动。
	float span = sin(UV.x * 14.0 * PI);
	float bay = span * span;
	float fixed_edge = sin(UV.y * PI);
	VERTEX += NORMAL * bay * fixed_edge * (0.018 + 0.015 * sin(TIME * 2.0 + VERTEX.x * 1.7)) * (1.0 + climate.x);
}

void fragment() {
	vec2 film = texture(film_tex, vec2(film_pos.x * 1.3, UV.y * 16.0)).rg;
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	float seams = 1.0 - smoothstep(0.006, 0.028, abs(fract(UV.x * 14.0 + 0.5) - 0.5));
	float dust = smoothstep(0.67, 1.0, UV.y) * (0.43 + 0.57 * film.x);
	float streak = texture(film_tex, vec2(film_pos.x * 8.0, UV.y * 0.73 - TIME * 0.14)).r;
	float wet = climate.y * smoothstep(0.50, 0.77, streak) * smoothstep(0.04, 0.24, UV.y);
	ALBEDO = mix(vec3(0.62, 0.70, 0.66), vec3(0.56, 0.53, 0.39), dust);
	ROUGHNESS = mix(0.29 + dust * 0.39, 0.19, wet);
	SPECULAR = 0.56 + wet * 0.16;
	ALPHA = clamp(0.12 + edge * 0.36 + dust * 0.24 + seams * 0.19 + (film.y - 0.5) * 0.08 + wet * 0.16, 0.1, 0.8);
}
