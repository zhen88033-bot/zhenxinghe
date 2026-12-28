shader_type spatial;
render_mode cull_disabled;

// 圆筒本地 +Y 为袋口，锚点不动，越靠近尾端摆幅越大。
void vertex() {
	float t = UV.y;
	VERTEX.x -= t*t*(0.42 + 0.12*sin(TIME*2.3-t*4.0));
	VERTEX.z += t*(0.14*sin(TIME*3.1-t*5.0)+0.05*sin(TIME*5.7-t*8.0));
}

void fragment() {
	float band = mod(floor(UV.y*5.0),2.0);
	float thread = sin(UV.x*150.8)*0.04;
	ALBEDO = mix(vec3(0.77,0.093,0.016),vec3(0.85,0.80,0.65),band)*(0.96+thread);
	ROUGHNESS = 0.88;
}
