shader_type canvas_item;
render_mode unshaded;

// 封面背景：不露任何实景，只有一片深夜里被雾半遮住的星河，慢慢流动。
// 不知道这是哪里、是梦还是真——世界要等玩家进去了才揭晓。

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(17.1, 9.2);  // 每层转个角度，免得露出方格
		a *= 0.5;
	}
	return v;
}

// 一层星：每格最多一颗，按像素算大小，窗口多大星点都一样细。
float stars(vec2 p, float scale, float keep, float px, float t) {
	vec2 q = p * scale;
	vec2 cell = floor(q);
	float h = hash(cell);
	if (h > keep) return 0.0;
	vec2 at = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.7 + 0.15;
	float d = length(fract(q) - at) / scale / px;
	float r = 0.55 + 1.1 * hash(cell + 1.7);
	float twinkle = 0.55 + 0.45 * sin(t * (0.6 + 2.2 * hash(cell + 5.3)) + h * 40.0);
	return exp(-d * d / (r * r)) * twinkle * (0.35 + 0.65 * hash(cell + 9.9));
}

void fragment() {
	vec2 uv = UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float px = SCREEN_PIXEL_SIZE.y;  // 以屏高为 1 时一个像素多长
	float t = TIME;
	vec2 p = vec2(uv.x * aspect, uv.y);

	// 底色：几乎全黑的靛蓝，右上方隐约透一点光。
	vec2 glowAt = vec2(0.7 * aspect, 0.34);
	vec3 c = mix(vec3(0.004, 0.006, 0.02), vec3(0.03, 0.036, 0.078),
		exp(-dot(p - glowAt, p - glowAt) * 2.2));

	// 星河沿一条斜线流过，坐标随时间顺着河缓缓漂移。
	float angle = -0.52;
	vec2 dir = vec2(cos(angle), sin(angle));
	vec2 nrm = vec2(-dir.y, dir.x);
	vec2 rel = p - glowAt;
	vec2 river = vec2(dot(rel, dir) + t * 0.006, dot(rel, nrm));
	float wobble = (fbm(vec2(river.x * 1.4, 3.0)) - 0.5) * 0.22;
	float across = river.y + wobble;
	float width = 0.13 + 0.06 * fbm(vec2(river.x * 0.9, 8.0));
	float band = exp(-across * across / (width * width));
	float clouds = fbm(river * vec2(2.2, 5.0));
	float dust = smoothstep(0.42, 0.7, fbm(river * vec2(3.0, 9.0) + 11.0));
	float glow = band * (0.35 + 0.9 * clouds) * (1.0 - 0.75 * dust * band);
	float core = exp(-across * across / (width * width * 0.18));
	vec3 riverCol = mix(vec3(0.16, 0.2, 0.36), vec3(0.42, 0.38, 0.44), core * clouds);
	c += riverCol * glow * 0.5;

	// 星：河里密，河外稀。
	vec2 sp = river;
	float s = stars(sp, 34.0, 0.06 + 0.6 * band, px, t)
		+ stars(sp + 4.7, 71.0, 0.05 + 0.5 * band * (1.0 - dust), px, t) * 0.8
		+ stars(p + 9.1, 13.0, 0.12, px, t) * 1.2;
	c += vec3(0.78, 0.83, 1.0) * s;

	// 一颗比别的都亮的星，很慢地明灭，像有什么在那边等着。
	vec2 lone = (p - glowAt - vec2(0.06, -0.05)) / px;
	float pulse = 0.65 + 0.35 * sin(t * 0.7);
	float halo = exp(-length(lone) / 9.0) * 0.5 + exp(-dot(lone, lone) / 3.0);
	float rays = exp(-abs(lone.x) / 1.2) * exp(-abs(lone.y) / 26.0)
		+ exp(-abs(lone.y) / 1.2) * exp(-abs(lone.x) / 26.0);
	c += vec3(0.86, 0.9, 1.0) * (halo + rays * 0.35) * pulse;

	// 雾从底下漫上来，把河的一半遮住，看不清远处有什么。
	vec2 mp = p * vec2(1.3, 2.4);
	float mist = fbm(mp + vec2(t * 0.012, t * 0.004));
	mist = smoothstep(0.3, 0.8, mist + 0.6 * smoothstep(0.3, 1.0, uv.y) - 0.12);
	vec3 mistCol = vec3(0.05, 0.065, 0.11) + vec3(0.06, 0.065, 0.1) * band;
	c = mix(c, mistCol, mist * 0.85);
	c = mix(c, vec3(0.006, 0.008, 0.02), smoothstep(0.72, 1.0, uv.y) * 0.85);

	// 左边压暗给菜单留地方，四角收暗。
	float shade = 1.0 - smoothstep(0.12, 0.58, uv.x);
	float edge = smoothstep(0.65, 1.12, length((uv - 0.5) * vec2(1.38, 1.68)));
	c = mix(c, vec3(0.006, 0.01, 0.028), 0.8 * shade);
	c *= 1.0 - 0.5 * edge;
	// 一点颗粒，免得暗部出色阶。
	c += (hash(FRAGCOORD.xy + fract(t) * 91.0) - 0.5) * 0.012;
	COLOR = vec4(max(c, vec3(0.0)), COLOR.a);  // 跟着加载幕一起淡出
}
