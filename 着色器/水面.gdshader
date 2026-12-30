shader_type spatial;
#include "res://着色器/岸景倒影.gdshaderinc"
// 河湖保持原来的连续网格；以世界米制生成不同波长的波面法线，避免远行原点平移时跳纹。
global uniform vec4 climate;
global uniform vec4 weather_sky;
global uniform vec3 day_sun_dir;
global uniform vec3 day_sun;
global uniform vec3 day_horizon;
global uniform vec3 day_zenith;
global uniform vec3 day_glow;
global uniform float star_night;
global uniform vec3 moon_dir;
global uniform float moon_light;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 water_p;

void vertex() {
	water_p = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xz;
}

// 相位导数就是波面坡度。按像素覆盖的波长衰减，防止远处细波闪烁。
vec2 wave_slope(vec2 p, vec2 direction, float k, float amplitude, float phase) {
	float a = dot(p, direction) * k + phase;
	float footprint = max(abs(dFdx(a)), abs(dFdy(a)));
	float filter = 1.0 - smoothstep(0.55, 2.65, footprint);
	return direction * (amplitude * k * cos(a) * filter);
}

float water_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 雨滴形成由内向外扩散、逐渐消失的环形波。每格的位置、相位都不相同。
vec2 rain_slope(vec2 p, float t, float scale) {
	vec2 g = p * scale;
	vec2 cell = floor(g);
	float h = water_hash(cell);
	float age = fract(t * mix(1.4, 2.2, h) + h);
	vec2 center = vec2(0.32) + vec2(water_hash(cell + vec2(31.0, 7.0)), water_hash(cell + vec2(8.0, 19.0))) * 0.36;
	vec2 delta = fract(g) - center;
	float radius = length(delta);
	float ring = radius - age * 0.30;
	float crest = sin(ring * 90.0) * exp(-abs(ring) * 48.0);
	return delta / max(radius, 0.001) * crest * (1.0 - age) * 0.15;
}

void fragment() {
	vec2 p = water_p;
	float wind = clamp(climate.x * 0.5, 0.0, 1.0);
	float ice = clamp(climate.w, 0.0, 1.0);
	float rain = clamp(weather_sky.y, 0.0, 1.0) * (1.0 - ice);
	float eye_distance = length(VERTEX);
	vec3 up = VIEW_MATRIX[1].xyz;
	float alive = 1.0 - ice;
	float t = TIME * mix(0.82, 1.42, wind) * alive;

	// 慢长波、交叉风浪和短毛细波叠加；缓慢漂移的噪声使波峰不成为整齐的平行条纹。
	vec4 broad = texture(noise_tex, p * 0.019 + t * vec2(0.003, -0.002));
	vec4 ripples = texture(noise_tex, p * 0.105 + t * vec2(-0.010, 0.006));
	vec4 micro = texture(noise_tex, p * 0.48 + t * vec2(0.018, 0.013));
	float bend = (broad.r - 0.5) * 4.0 + (ripples.b - 0.5) * 0.8;
	float swell = mix(0.71, 1.42, wind);
	vec2 slope = vec2(0.0);
	slope += wave_slope(p, vec2(0.88, 0.475), 0.83, 0.066, -t * 0.93 + bend);
	slope += wave_slope(p, vec2(-0.34, 0.94), 1.47, 0.032, -t * 1.31 - bend * 0.7);
	slope += wave_slope(p, vec2(0.61, -0.793), 3.65, 0.014, -t * 2.11 + bend * 1.15);
	slope += wave_slope(p, vec2(0.98, 0.2), 7.9, 0.0055, -t * 3.5 - bend);
	slope += wave_slope(p, vec2(-0.70, 0.714), 13.3, 0.0028, t * 4.2 + bend * 1.3);
	slope *= swell;
	float near_water = 1.0 - smoothstep(30.0, 180.0, eye_distance);
	slope += (ripples.rg - 0.5) * mix(0.105, 0.19, wind);
	slope += (micro.gb - 0.5) * 0.075 * near_water;
	near_water *= 1.0 - smoothstep(0.025, 0.12, length(fwidth(p)));
	if (rain > 0.01 && near_water > 0.01) {
		slope += (rain_slope(p, TIME, 2.6) + rain_slope(p + vec2(2.0, 5.7), TIME + 0.31, 3.6)) * rain * near_water;
	}
	slope *= alive * mix(0.2, 1.0, 1.0 - smoothstep(150.0, 1000.0, eye_distance));

	// 色彩来自悬浮泥沙的低频变化、水对光的吸收以及实际天空的掠射反光。
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 mirror = reflect(-eye, n);
	float cos_theta = clamp(dot(n, eye), 0.0, 1.0);
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - cos_theta, 5.0);
	float water_tint = smoothstep(0.15, 0.86, broad.z * 0.72 + ripples.r * 0.28);
	vec3 body = mix(vec3(0.018, 0.041, 0.039), vec3(0.037, 0.073, 0.061), water_tint);
	body *= mix(0.95, 1.045, ripples.g);
	float frost = smoothstep(0.42, 0.74, broad.y * 0.64 + ripples.b * 0.36);
	vec3 frozen = mix(vec3(0.18, 0.28, 0.35), vec3(0.43, 0.54, 0.61), frost);
	ALBEDO = mix(body, frozen, ice);
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	// PBR/SSR 仍负责实际场景倒影，这里只补没有 SSR 时的天空色与水的角度关系。
	float sky_height = max(mirror.y, 0.0);
	float sun_toward = max(dot(mirror, day_sun_dir), 0.0);
	vec3 sky = mix(day_zenith, day_horizon, exp(-sky_height * 4.2));
	sky += day_glow * (0.18 * pow(sun_toward, 6.0) + 0.22 * exp(-sky_height * 7.5) * pow(sun_toward, 3.0));
	sky = mix(sky, vec3(0.115, 0.142, 0.185) * 0.65, rain * 0.85);
	sky = mix(sky, vec3(0.008, 0.012, 0.020), star_night);
	// 小面积破碎的日/月倒影，不把整片水染成镜面。
	float sun_sparkle = pow(sun_toward, mix(220.0, 92.0, wind + rain * 0.2));
	float moon_sparkle = pow(max(dot(mirror, moon_dir), 0.0), 260.0) * moon_light;
	EMISSION = (sky * fresnel * 0.37 + day_sun * sun_sparkle * 0.22 * (1.0 - rain) +
		vec3(0.07, 0.09, 0.13) * moon_sparkle) * alive;
	ROUGHNESS = mix(mix(0.075, 0.19, clamp(wind * 0.78 + rain * 0.42, 0.0, 1.0)), mix(0.20, 0.65, frost), ice);
	SPECULAR = mix(0.32, 0.36, ice);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	vec3 ray = reflect(-VIEW, normalize(mix(up, NORMAL, 0.42)));
	vec4 bank = vec4(0.0);
	if (ice < 0.99 && eye_distance < 180.0) {
		bank = bank_reflection(VERTEX, ray, up, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		bank.a *= (1.0 - ice) * (1.0 - smoothstep(110.0, 180.0, eye_distance));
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
