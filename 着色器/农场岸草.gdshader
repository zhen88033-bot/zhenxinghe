shader_type spatial;
render_mode cull_disabled;

global uniform vec4 climate;
uniform float root_height = 0.0;
uniform float stem_height = 0.7;

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float tip = clamp((VERTEX.y - root_height) / stem_height, 0.0, 1.0);
	float wind = 0.04 + 0.037 * sin(dot(p, vec2(0.61, 0.32)) + TIME * 1.65);
	VERTEX.xz += vec2(wind, wind * 0.48) * tip * tip * (1.0 + climate.x);
}

void fragment() {
	vec3 plant = COLOR.rgb * vec3(0.54, 0.61, 0.48);
	plant = mix(plant, plant * vec3(1.15, 0.77, 0.61), max(climate.z,climate.w));
	ALBEDO = plant;
	ROUGHNESS = 0.87;
	SPECULAR = 0.22;
	BACKLIGHT = ALBEDO * 0.22;
}
