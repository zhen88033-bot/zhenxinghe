shader_type spatial;
render_mode cull_disabled;

uniform vec2 travel = vec2(0.0, 1.0);
uniform vec4 depth_color : source_color = vec4(0.23, 0.31, 0.28, 1.0);
uniform vec4 highlight : source_color = vec4(0.56, 0.73, 0.68, 1.0);

void fragment() {
	vec2 axis = abs(travel.x) > 0.5 ? UV.yx : UV;
	float ripple = sin(axis.y * 55.0 - TIME * 6.0 + sin(axis.x * 11.0 + TIME * 2.1) * 1.2);
	float glint = pow(max(0.0, ripple), 9.0);
	float edge = smoothstep(0.68, 1.0, abs(axis.x * 2.0 - 1.0));
	ALBEDO = mix(depth_color.rgb, highlight.rgb, glint * 0.47 + edge * 0.19);
	ROUGHNESS = 0.26 + edge * 0.14;
	METALLIC = 0.13;
	NORMAL_MAP = vec3(0.5 + ripple * 0.096, 0.5 + sin(axis.y * 48.0 - TIME * 5.0) * 0.10, 1.0);
	NORMAL_MAP_DEPTH = 0.46;
}
