shader_type spatial;
// 厂房局部坐标，旋转地块时分缝、车辙和标线一起转。
uniform vec3 base : source_color;
uniform vec3 lane : source_color;
uniform bool tiled;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz + vec2(0.0, -38.0);
}

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float stripe(float d, float half_width, float aa) {
	return 1.0 - smoothstep(half_width-aa, half_width+aa, abs(d));
}

void fragment() {
	vec2 p = pos;
	float aa = max(0.001, max(fwidth(p.x), fwidth(p.y)) * 0.6);
	bool store = p.x > 8.0;
	float size = tiled && !store ? 0.8 : 3.0;
	vec2 seam = abs(fract(p/size + 0.5) - 0.5)*size;
	float joint = stripe(min(seam.x,seam.y), 0.009, aa) * min(1.0, 0.018/aa);
	float speck = (grain(floor(p*115.0))-0.5) * (1.0-smoothstep(0.003,0.02,aa));
	float slab = grain(floor(p/size+0.5));
	vec3 col = store ? vec3(0.30,0.345,0.36) : base;
	float wear = 0.0;
	if (store) {
		// 叉车行车带与装车口禁停斜纹。三处实际码板位留空。
		float track = abs(p.x-14.6);
		col = mix(col, lane, 0.64 * stripe(track,1.75,aa));
		wear = stripe(track-0.58,0.14,aa+0.08);
		col = mix(col, vec3(0.95,0.64,0.105), stripe(track-1.75,0.056,aa));
		float apron = stripe(p.y+42.0,1.99,aa)*smoothstep(19.85,19.92,p.x);
		col = mix(col, mix(vec3(0.054),vec3(0.88,0.52,0.07),stripe(fract((p.x+p.y)*1.8)-0.5,0.24,aa*2.0)),apron*0.83);
	} else {
		float mid = abs(p.y+35.85);
		float path = stripe(mid,1.26,aa)*smoothstep(-15.85,-15.78,p.x)*(1.0-smoothstep(6.95,7.0,p.x));
		col = mix(col,lane,path);
		float arrow = abs(mod(p.x+1.5+mid*0.8,4.0)-2.0);
		col = mix(col,vec3(0.84,0.88,0.81),path*stripe(arrow,0.105,aa)*stripe(mid,0.49,aa));
		wear = stripe(mid-0.66,0.115,aa+0.09)*path;
	}
	float wall = min(min(21.9-abs(p.x),abs(p.x-8.0)),11.9-abs(p.y+38.0));
	col *= mix(0.46,1.0,smoothstep(0.0,0.85,wall));
	ALBEDO = col*(0.97+0.06*slab+0.18*speck-0.38*joint-0.14*wear);
	ROUGHNESS = 0.53+0.06*slab+0.16*speck+0.2*joint-0.09*wear;
}
