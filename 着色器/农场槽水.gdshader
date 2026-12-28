shader_type spatial;

global uniform vec3 day_horizon;
global uniform vec3 day_zenith;
global uniform float star_night;
global uniform vec4 weather_sky;
uniform vec4 trough_color : source_color = vec4(0.27, 0.36, 0.31, 1.0);
uniform vec2 impact = vec2(0.0);
instance uniform float disturbance = 8.0;
instance uniform float inflow = 0.0;
varying vec2 water_pos;

float ripples(vec2 p) {
	float t = TIME;
	float d = length(p - impact);
	float ring = sin(d * 43.0 - disturbance * 23.0) * exp(-abs(d - disturbance * 0.56) * 14.0);
	float pour = sin(d * 56.0 - t * 20.0) * exp(-d * 5.0);
	float rain = sin(length(fract(p * 5.0) - 0.5) * 22.0 - t * 11.0 + dot(floor(p * 5.0), vec2(1.3, 3.1)));
	return sin(p.x * 14.0 + p.y * 11.0 + t * 1.1) * 0.0014
		+ ring * exp(-disturbance * 0.9) * 0.0045
		+ inflow * pour * 0.0041
		+ weather_sky.y * rain * 0.0014;
}

void vertex() {
	water_pos = VERTEX.xz;
}

void fragment() {
	const float STEP = 0.009;
	float y = ripples(water_pos);
	vec3 n = normalize(vec3(y - ripples(water_pos + vec2(STEP, 0.0)), STEP, y - ripples(water_pos + vec2(0.0, STEP))));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	float rim = smoothstep(0.38, 0.49, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = trough_color.rgb * mix(0.76, 0.50, rim) + max(y, 0.0) * 1.4;
	vec3 reflected = reflect(-normalize(mat3(INV_VIEW_MATRIX) * VIEW), n);
	vec3 sky = mix(day_horizon, day_zenith, smoothstep(0.0, 0.7, reflected.y));
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = sky * (0.008 + fresnel * 0.13) * (1.0 - 0.95 * star_night);
	ROUGHNESS = 0.23 + rim * 0.16;
	SPECULAR = 0.55;
}
