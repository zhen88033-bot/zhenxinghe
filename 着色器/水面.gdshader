shader_type spatial;
#include "res://着色器/岸景倒影.gdshaderinc"
global uniform vec4 climate;
global uniform vec4 weather_sky;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 water_p;

// 忽略浮动原点的平移，保留模型的旋转和米制缩放。
void vertex() {
	water_p = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xz;
}

// 每格独立落点与间隔，涟漪在越过格子边界前消散。
vec2 raindrop(vec2 p, float t) {
	vec2 cell = floor(p);
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	h = fract((h.xxy + h.yzz) * h.zyx);
	vec2 v = fract(p) - (0.35 + h.xy * 0.30);
	float age = fract(t * (1.25 + h.x) + h.z);
	float r = length(v);
	float wave = r - age * 0.34;
	return v / max(0.001, r) * sin(wave * 86.0) * exp(-abs(wave) * 24.0)
		* smoothstep(0.0, 0.07, age) * (1.0 - age) * (1.0 - smoothstep(0.29, 0.35, r));
}

void fragment() {
	float wind = clamp(climate.x * 0.5, 0.0, 1.0);
	float ice = clamp(climate.w, 0.0, 1.0);
	float dist = length(VERTEX);
	vec2 p = water_p;
	vec4 base = texture(noise_tex, p * 0.018);
	vec4 frost_tex = texture(noise_tex, p.yx * 0.067);
	float frost = smoothstep(0.42, 0.72, base.y * 0.65 + frost_tex.z * 0.35);
	vec3 frozen = mix(vec3(0.19, 0.30, 0.38), vec3(0.45, 0.55, 0.61), frost);
	// 主风向的波峰被横波打散；短波传播慢，斜视时按像素覆盖的水面宽度滤掉。
	float t = TIME * (0.86 + wind * 0.72);
	vec2 along = vec2(dot(p, vec2(0.92, -0.39)), dot(p, vec2(0.39, 0.92)));
	vec2 swell = texture(noise_tex, along * vec2(0.012, 0.051) - t * vec2(0.001, 0.013)).rg - 0.5;
	vec2 cross_sea = texture(noise_tex, p * vec2(0.043, 0.146) + t * vec2(0.006, -0.021)).ba - 0.5;
	vec2 small = texture(noise_tex, along * vec2(0.12, 0.49) - t * vec2(0.009, 0.048)).gb - 0.5;
	vec2 slope = swell * vec2(0.033, 0.067) + cross_sea * vec2(0.046, 0.115) + small * vec2(0.055, 0.11);
	float footprint = length(fwidth(p));
	float crest = along.y * 7.2 + swell.x * 4.0 + cross_sea.y * 1.6 - t * 6.1;
	slope += vec2(0.009, 0.023) * sin(crest) * (1.0 - smoothstep(0.06, 0.34, footprint));
	float ripple = along.y * 21.7 + along.x * 3.9 - 12.5 * t + 6.0 * cross_sea.x + 3.0 * small.x;
	slope += vec2(0.006, 0.028) * sin(ripple) * (1.0 - smoothstep(0.025, 0.145, footprint));
	slope *= (0.8 + wind * 1.25) * (1.0 - smoothstep(80.0, 600.0, dist));
	float rain = weather_sky.y * (1.0 - smoothstep(0.025, 0.12, footprint));
	if (rain > 0.001) slope += rain * 0.26 * (raindrop(p * 1.6, TIME) + raindrop(p * 2.3 + 0.5, TIME));
	vec3 up = VIEW_MATRIX[1].xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(slope.x * (1.0 - ice), 1.0, slope.y * (1.0 - ice)));
	vec3 water = mix(vec3(0.012, 0.032, 0.036), vec3(0.017, 0.041, 0.041), smoothstep(0.23, 0.76, base.z));
	ALBEDO = mix(water, frozen, ice);
	ROUGHNESS = mix(0.055 + 0.13 * wind, mix(0.19, 0.62, frost), ice);
	SPECULAR = 0.36;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	vec3 ray = reflect(-VIEW, normalize(mix(up, NORMAL, 0.42)));
	vec4 bank = vec4(0.0);
	if (ice < 0.99 && dist < 180.0) {
		bank = bank_reflection(VERTEX, ray, up, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		bank.a *= (1.0 - ice) * (1.0 - smoothstep(110.0, 180.0, dist));
	}
	// 局部探针可能覆盖 RADIANCE。命中时按菲涅耳权重换掉环境高光，避免叠亮。
	float grazing = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	float reflected = bank.a * (0.021 + 0.88 * pow(grazing, 4.0));
	ALBEDO *= 1.0 - reflected;
	SPECULAR *= 1.0 - bank.a;
	ROUGHNESS = mix(ROUGHNESS, 0.92, bank.a);
	EMISSION = bank.rgb * reflected;
#endif
}
