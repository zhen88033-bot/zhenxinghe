shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.54, 0.49, 0.43, 1.0);
uniform vec4 deposit_color : source_color = vec4(0.33, 0.28, 0.24, 1.0);
uniform vec2 panel_size = vec2(1.45, 1.20);
uniform float seams : hint_range(0.0, 1.0) = 0.5;
uniform float stain : hint_range(0.0, 1.0) = 0.55;
varying vec2 local_floor;

float key(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float field(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(key(cell), key(cell+vec2(1,0)), f.x),
		mix(key(cell+vec2(0,1)), key(cell+vec2(1,1)), f.x), f.y);
}

void vertex() {
	local_floor = VERTEX.xz;
}

void fragment() {
	vec2 p = local_floor;
	vec2 row = p / panel_size;
	row.x += mod(floor(row.y), 2.0) * 0.5;
	float panel = key(floor(row));
	vec2 margins = (0.5-abs(fract(row)-0.5)) * panel_size;
	float edge = min(margins.x,margins.y);
	float aa = min(0.07,0.5*length(fwidth(p)));
	float joint = 1.0-smoothstep(0.008-aa,0.024+aa,edge);
	float patch = field(p*0.55) * 0.72 + field(p*2.5) * 0.28;
	float footprint = length(fwidth(p));
	float grit = (field(p*36.0)-0.5) * (1.0-smoothstep(0.015,0.095,footprint));
	float discoloration = field(p*1.85+vec2(7.1,9.3));
	float grit_mark = field(p*8.5);
	float joint_dirt = (1.0-smoothstep(0.022,0.085,min(margins.x,margins.y))) * (0.3+patch*0.7);
	vec3 surface_color = mix(base_color.rgb, deposit_color.rgb, smoothstep(0.28,0.83,patch*0.8+discoloration*0.2)*stain);
	ALBEDO = surface_color*(0.84+panel*0.18*seams+grit_mark*0.16+grit*0.31);
	ALBEDO *= 1.0-seams*(joint*0.41+joint_dirt*0.19);
	// 低洼处沉积矿粉，板缝附近保留较深的湿痕。
	float damp = smoothstep(0.67,0.89,patch + joint_dirt*0.16 + grit_mark*0.08);
	ALBEDO *= 1.0 - 0.34*damp;
	AO = 1.0 - joint_dirt*seams*0.42;
	ROUGHNESS = clamp(0.81+grit*0.14+discoloration*0.15-damp*0.31,0.0,1.0);
	SPECULAR = 0.22;
}
