shader_type spatial;
#include "res://着色器/岸景倒影.gdshaderinc"

global uniform vec4 climate;
global uniform vec4 weather_sky;
global uniform vec3 day_sun_dir;
global uniform vec3 day_zenith;
global uniform vec3 day_horizon;
global uniform float star_night;
uniform sampler2D ripple_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 half_size = vec2(21.2, 9.7);
uniform bool frozen = false;
varying vec2 pond_pos;

void vertex() {
	pond_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = pond_pos;
	float t = TIME;
	vec2 wave_a = texture(ripple_tex, p * vec2(0.082, 0.14) + (frozen ? 0.0 : t) * vec2(0.019, -0.012)).rg;
	vec2 wave_b = texture(ripple_tex, p * vec2(0.27, 0.39) - t * vec2(0.027, 0.015)).gr;
	vec2 slope = (wave_a - 0.5) * 0.18 + (wave_b - 0.5) * (0.11 + climate.x * 0.11);
	float drift = sin(dot(p, vec2(0.76, 0.41)) + t * 0.61) * 2.8;
	drift += sin(dot(p, vec2(-0.43, 1.21)) - t * 0.36) * 2.1;
	float flow = sin(dot(p, vec2(2.1, 5.7)) + drift - t * 2.5);
	float cross_wave = sin(dot(p, vec2(3.6, -3.2)) - drift * 0.74 + t * 1.8);
	float chop = sin(dot(p, vec2(8.1, -3.4)) + t * 3.1 + wave_a.r * 5.0);
	slope += vec2(flow * 0.019 + cross_wave * 0.044 + chop * 0.023, flow * 0.038 - cross_wave * 0.024 - chop * 0.019);
	if (weather_sky.y > 0.01 && !frozen) {
		vec2 cell = floor(p * 4.5);
		float phase = fract(dot(cell, vec2(0.06711, 0.28511)));
		float age = fract(t * 1.83 + phase);
		vec2 center = fract(phase * vec2(27.13, 53.67)) * 0.29 + 0.36;
		vec2 offset = fract(p * 4.5) - center;
		float delta = length(offset) - age * 0.34;
		float ring = sin(delta * 70.0) * exp(-abs(delta) * 34.0) * (1.0 - age);
		slope += normalize(offset + vec2(0.00001)) * ring * 0.15 * weather_sky.y;
	}
	vec2 rim = half_size - abs(p);
	float depth = min(rim.x, rim.y) + (wave_a.x - 0.5) * 0.48;
	float shallows = 1.0 - smoothstep(0.18, 2.5, depth);
	if (frozen) {
		vec2 frost = texture(ripple_tex, p * 0.24).rg;
		float fissures = 1.0 - smoothstep(0.003, 0.015, abs(frost.x - 0.51));
		float snow = max(shallows * 0.45, smoothstep(0.50, 0.69, frost.y));
		ALBEDO = mix(vec3(0.16, 0.25, 0.29), vec3(0.57, 0.64, 0.67), snow);
		ALBEDO += fissures * (1.0 - snow) * 0.06;
		ROUGHNESS = mix(0.24, 0.83, snow);
		SPECULAR = 0.46;
	} else {
		// 近岸的短波被塘埂削弱，水面更容易看清浅滩。
		slope *= mix(0.85, 0.38, shallows);
		vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
		vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
		vec3 mirror = reflect(-eye, n);
		float fresnel = 0.025 + 0.82 * pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 4.0);
		vec3 sky = mix(day_horizon, day_zenith, smoothstep(0.0, 0.83, mirror.y));
		float silt = texture(ripple_tex, p * 0.77).r;
		vec3 water = mix(vec3(0.012, 0.043, 0.032), vec3(0.098, 0.114, 0.060) * (0.68 + silt * 0.60), shallows);
		float edge = (1.0 - smoothstep(0.06, 0.26, abs(depth - 0.13))) * smoothstep(0.44, 0.64, wave_b.x);
		ALBEDO = water * (0.96 + flow * 0.024 + cross_wave * 0.029 + chop * 0.018) + vec3(0.035, 0.039, 0.021) * edge;
		EMISSION = sky * fresnel * mix(0.16, 0.025, star_night);
		NORMAL = normalize(mat3(VIEW_MATRIX) * n);
		float glint = pow(max(0.0, dot(mirror, day_sun_dir)), 84.0);
		EMISSION += vec3(0.37, 0.31, 0.20) * glint * smoothstep(0.0, 0.18, day_sun_dir.y);
		ROUGHNESS = 0.10 + climate.x * 0.13;
		SPECULAR = 0.36;
	}
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	vec4 bank = vec4(0.0);
	if (!frozen && length(VERTEX) < 90.0) {
		vec3 up = VIEW_MATRIX[1].xyz;
		vec3 ray = reflect(-VIEW, normalize(mix(up, NORMAL, 0.56)));
		bank = bank_reflection(VERTEX, ray, up, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		bank.a *= 1.0 - smoothstep(55.0, 90.0, length(VERTEX));
	}
	// 局部探针可能覆盖 RADIANCE。命中时按菲涅耳权重换掉环境高光，避免叠亮。
	float grazing = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float reflected = bank.a * (0.021 + 0.88 * pow(grazing, 4.0));
	ALBEDO *= 1.0 - reflected;
	SPECULAR *= 1.0 - bank.a;
	ROUGHNESS = mix(ROUGHNESS, 0.92, bank.a);
	EMISSION = EMISSION * (1.0 - bank.a) + bank.rgb * reflected;
#endif
}
