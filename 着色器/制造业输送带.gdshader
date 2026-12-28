shader_type spatial;
uniform vec3 rubber : source_color;
uniform float offset;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
}

void fragment() {
	// 接缝间距与货物节距一致，停机时由厂子保留当前相位。
	float travel = pos.x - offset;
	float aa = max(0.001, fwidth(travel));
	float joint = abs(mod(travel,0.9)-0.45);
	float groove = (1.0-smoothstep(0.008,0.008+aa,joint))*min(1.0,0.016/aa);
	float ribs = cos(travel*314.159)*(1.0-smoothstep(0.003,0.012,aa));
	float edge = smoothstep(0.278,0.29,abs(pos.y));
	float mark = 1.0-smoothstep(0.07,0.07+aa,joint);
	ALBEDO = mix(rubber*(1.0-0.55*groove+0.05*ribs),vec3(0.89,0.62,0.16),edge*mark);
	ROUGHNESS = 0.63+0.08*ribs;
}
