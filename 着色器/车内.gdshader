shader_type spatial;
render_mode cull_disabled;
// 车内饰专用。顶点色 A 是材质编号，见 脚本/车内造型.gd；UV2.y 是烘好的遮蔽（1 敞亮，0 塞在角落里），没烘的写 0.8。
// UV.x：发光件多亮，缝线走了多长。
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform float lit = 0.0;      // 仪表背光、氛围灯：0 熄火，1 开着车灯
global uniform vec3 day_horizon;
global uniform vec3 day_zenith;
varying vec3 at;
varying vec3 facing;
varying flat int kind;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	kind = int(COLOR.a * 255.0 + 0.5);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

vec4 n4(vec2 p) { return texture(noise_tex, p); }

// 表面起伏，单位米
float relief(int k, vec2 p) {
	if (k == 0) return n4(p * 5.1).x * 0.00050 + n4(p * 13.0).y * 0.00022;
	if (k == 1 || k == 2) {
		float grain = abs(n4(p * 3.1).x - 0.5) + 0.6 * abs(n4(p * 6.7 + 0.3).y - 0.5);
		float h = grain * 0.0011 + n4(p * 0.35).z * 0.0012;
		if (k == 2) {
			vec2 q = p / 0.009;
			q.x += 0.5 * mod(floor(q.y), 2.0);
			h -= 0.0012 * smoothstep(0.24, 0.12, length(fract(q) - 0.5));
		}
		return h;
	}
	if (k == 3) return n4(p * 6.0).x * 0.0032 + n4(p * 2.3).y * 0.0016;
	if (k == 8) return 0.0;
	if (k == 11 || k == 16) return n4(p * 7.0).x * 0.00055;
	if (k == 12) return 0.0009 * smoothstep(0.25, 0.4, abs(fract(p.x / 0.016) - 0.5));
	if (k == 14) return 0.0004 * sin(p.y * 1800.0);
	return 0.0;
}

void fragment() {
	vec3 a = COLOR.rgb;
	vec3 em = vec3(0.0);
	vec3 side = abs(facing);
	vec2 p = side.y > 0.62 ? at.xz : (side.x > side.z ? at.zy : at.xy);
	vec2 gx = dFdx(p), gy = dFdy(p);
	float f = max(length(gx), length(gy)) + 1e-6;
	float near = clamp(1.5 - f * 420.0, 0.0, 1.0);
	float rough = 0.7, metal = 0.0, spec = 0.4, coat = 0.0;
	vec4 wide = n4(p * 0.33), mid = n4(p * 1.7 + 0.2);
	float ao = clamp(UV2.y, 0.0, 1.0);
	if (kind == 0) { a *= 0.90 + 0.20 * mid.x; rough = 0.62; spec = 0.35; }
	else if (kind == 1 || kind == 2) {   // 皮面：坐得多的地方磨得亮一点
		a *= 0.84 + 0.18 * wide.x + 0.14 * mid.y;
		rough = 0.46 + 0.16 * mid.x; spec = 0.45;
		if (kind == 2) {
			vec2 q = p / 0.009;
			q.x += 0.5 * mod(floor(q.y), 2.0);
			a *= mix(0.86, 1.0 - 0.75 * smoothstep(0.25, 0.14, length(fract(q) - 0.5)), near);
		}
	}
	else if (kind == 3) { a *= 0.60 + 0.65 * n4(p * 6.0).x + 0.18 * wide.y; rough = 1.0; spec = 0.08; }
	else if (kind == 4) {   // 缝线：一针一针断开
		float s = fract(UV.x / 0.011);
		if (near > 0.0 && s > 0.72) discard;
		a *= 0.80 + 0.35 * sin(s * 4.36); rough = 0.8;
	}
	else if (kind == 5) {   // 拉丝金属
		float br = n4(vec2(p.x * 0.4, p.y * 21.0)).x;
		a *= 0.86 + 0.24 * br; rough = 0.26 + 0.14 * br; metal = 0.92; spec = 0.6;
	}
	else if (kind == 6) { rough = 0.10; spec = 0.55; coat = 0.6; }
	else if (kind == 7) {   // 木饰面，纹顺着横向走
		float g1 = n4(vec2(p.x * 0.55, p.y * 9.0 + 0.6 * wide.x)).x, g2 = n4(vec2(p.x * 1.6, p.y * 31.0)).y;
		a *= 0.42 + 0.72 * smoothstep(0.25, 0.75, g1) + 0.24 * g2; rough = 0.34; coat = 0.8;
	}
	else if (kind == 8) {   // 碳纤斜纹
		vec2 q = p / 0.0040, c = floor(q);
		float over = step(2.0, mod(c.x + c.y, 4.0));
		float along = over > 0.5 ? fract(q.x) : fract(q.y);
		a *= mix(1.0, mix(0.55, 1.5, over) * (0.7 + 0.6 * sin(along * 3.14)), near);
		rough = 0.36; metal = 0.25; coat = 1.0;
	}
	else if (kind == 9) { em = a * UV.x * lit * 1.5; a = mix(a * 0.55 + 0.05, a * 0.2, lit); rough = 0.5; }
	else if (kind == 10) { em = a * UV.x * mix(1.0, 0.55, lit); a *= 0.05; rough = 0.12; spec = 0.5; }
	else if (kind == 11) { a *= 0.88 + 0.18 * mid.x; rough = 0.95; spec = 0.12; }
	else if (kind == 12) { a *= 0.8 + 0.3 * mid.x; rough = 0.92; spec = 0.12; }
	else if (kind == 13) { rough = 0.24; spec = 0.5; coat = 0.8; }
	else if (kind == 14) { a *= 0.85 + 0.2 * mid.x; rough = 0.8; spec = 0.2; }
	else if (kind == 16) { a *= 0.72 + 0.50 * mid.x; rough = 0.98; spec = 0.1; }
	if (near > 0.0) {
		float e = max(0.0005, 0.6 * f);
		float h0 = relief(kind, p);
		vec2 g = clamp(vec2(relief(kind, p + vec2(e, 0.0)) - h0, relief(kind, p + vec2(0.0, e)) - h0) / e, -0.6, 0.6) * near;
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), N = normalize(NORMAL);
		vec3 r1 = cross(dy, N), r2 = cross(N, dx);
		float det = dot(dx, r1);
		vec3 grad = sign(det) * (dot(g, gx) * r1 + dot(g, gy) * r2);
		NORMAL = normalize(abs(det) * N - grad);
	}
	// 座舱里来回反的那点光：天越亮越明显，深色内饰背光处也看得出形状
	vec3 bounce = (day_horizon * 0.30 + day_zenith * 0.16) * mix(0.35, 1.0, ao);
	ALBEDO = a;
	EMISSION = em + a * bounce * (1.0 - metal * 0.6);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.08;
	AO = mix(0.25, 1.0, ao);
	AO_LIGHT_AFFECT = 0.25;
}
