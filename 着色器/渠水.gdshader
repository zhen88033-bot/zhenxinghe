shader_type spatial;
render_mode cull_disabled;

uniform vec2 travel = vec2(0.0, 1.0);
uniform vec4 depth_color : source_color = vec4(0.23, 0.31, 0.28, 1.0);
uniform vec4 highlight : source_color = vec4(0.56, 0.73, 0.68, 1.0);
varying vec2 water_pos;

void vertex() {
	water_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 axis = abs(travel.x) > 0.5 ? UV.yx : UV;
	float along = dot(water_pos, travel);
	float across = dot(water_pos, travel.yx);
	float phase = along * 27.0 - TIME * 8.0;
	float ripple = sin(phase + sin(across * 21.0 + along * 3.5 + TIME * 1.3) * 1.6);
	float cross_ripple = sin(along * 15.0 - across * 19.0 - TIME * 4.3);
	float glint = pow(max(0.0, ripple), 7.0) * (0.35 + 0.65 * max(cross_ripple, 0.0));
	float edge = smoothstep(0.62, 1.0, abs(axis.x * 2.0 - 1.0) + cross_ripple * 0.09);
	ALBEDO = mix(depth_color.rgb * vec3(0.68, 0.70, 0.61), highlight.rgb, glint * 0.11 + edge * 0.10);
	ROUGHNESS = 0.33 + edge * 0.18;
	SPECULAR = 0.44;
	NORMAL_MAP = vec3(0.5 + ripple * 0.055, 0.5 + cross_ripple * 0.047, 1.0);
	NORMAL_MAP_DEPTH = 0.48;
}
