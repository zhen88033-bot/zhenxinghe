shader_type spatial;
render_mode cull_disabled;
// 路上的车共用：车漆、灯、格栅、轮胎、号牌、司机都在这一份里画，按顶点颜色 a 里的编号分。
// 车身（40）的门缝、灯腔、格栅按车身坐标算，边缘是像素级的，不随减面走样。
#include "街车窗.gdshaderinc"
instance uniform float glow : instance_index(0) = 1.0;          // 行车灯：白天 0.05，夜里 1
instance uniform float wheel_angle : instance_index(1) = 0.0;
instance uniform vec4 coat : source_color, instance_index(2) = vec4(0.0);  // 给了就换车漆颜色，同款车共用一份网格
instance uniform vec4 trim : source_color, instance_index(3) = vec4(0.0);  // 给了就是双色车身的下半截（出租车）
instance uniform float signal : instance_index(4) = 0.0;        // 1 刹车，2 左转，4 右转，可以相加
instance uniform float crew : instance_index(5) = 0.0;          // 0 没人，1 只有司机，2 起副驾也有人；没人的车不亮灯，0.3 只亮灯（里头坐着真人物）
instance uniform float plate : instance_index(6) = 0.0;         // 号牌的种子
instance uniform float leaf : instance_index(7) = 0.0;          // 0 整辆；1 左前门开着、2 右前门开着（可相加），那块不画；-1、-2 只画左、右前门
instance uniform float bare : instance_index(8) = 0.0;          // 1 不画车厢里那套粗的座椅仪表台，另有 车内_X.scn
instance uniform float steer : instance_index(9) = 0.0;         // 前轮打了多少，往左为正
instance uniform float bus_gate : instance_index(10) = 0.0;
instance uniform float bus_request : instance_index(11) = 0.0;
global uniform float lamp_night;
global uniform vec4 climate;
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform vec4 ends = vec4(-99.0, 99.0, 0.27, 0.9);   // 车头、车尾的 z，下护板高度，半个车宽
uniform vec4 arches = vec4(99.0, 99.0, 0.33, 0.38); // 前后轮心的 z，轮心高，轮拱半径
uniform vec4 doors = vec4(99.0);    // 前门前缝、前后门之间、后门后缝，w 是车门缝往上到离车顶多高
uniform vec4 lamp = vec4(0.0);      // 大灯：从里到外的横向起止，里端的下沿、上沿
uniform vec4 tail = vec4(0.0);      // 尾灯：同上
uniform vec4 sweep = vec4(0.0);     // 大灯外端抬高多少、收窄多少，尾灯外端抬高多少，贯穿灯带半高
uniform vec4 mouth = vec4(0.0);     // 格栅：上半宽、下半宽、下沿、上沿
uniform vec4 chin = vec4(0.0);      // 下进气口：半宽、下沿、上沿，竖向雾灯槽的横向位置
uniform vec4 boot = vec4(99.0);     // 尾门：半宽、起始的 z、下沿高度，后保险杠黑色部分的高度
uniform int face = 0;               // 0 横条格栅，1 蜂窝，2 新能源封闭式，3 货车
varying flat int part;
varying vec3 local;
varying vec3 eye;     // 镜头在车身坐标里的位置，灯腔、格栅的深度靠它
varying vec3 hub;     // 轮子上的点，转动之前相对轴心的位置

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float grain(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}

void vertex() {
	part = int(COLOR.a * 255.0 + 0.5);
	hub = vec3(0.0);
	// 轮子顶点的 UV2 记录轴心的 Y、Z，车身为零。
	if (UV2.x > 0.0) {
		hub = vec3(VERTEX.x, VERTEX.yz - UV2);
		float c = cos(wheel_angle), s = sin(wheel_angle);
		mat2 roll = mat2(vec2(c, -s), vec2(s, c));
		VERTEX.yz = roll * (VERTEX.yz - UV2) + UV2;
		NORMAL.yz = roll * NORMAL.yz;
		if (UV2.y < 0.0 && steer != 0.0) {   // 前轮绕自己的立轴转向
			vec3 pin = vec3(sign(VERTEX.x) * (ends.w - 0.11), 0.0, UV2.y);
			float cs = cos(steer), sn = sin(steer);
			vec3 v = VERTEX - pin;
			VERTEX = vec3(cs * v.x + sn * v.z, v.y, cs * v.z - sn * v.x) + pin;
			NORMAL = vec3(cs * NORMAL.x + sn * NORMAL.z, NORMAL.y, cs * NORMAL.z - sn * NORMAL.x);
		}
	}
	if (bare > 0.5 && (part == 49 || part == 50)) VERTEX = vec3(0.0, 0.4, 0.0);
	// 42 司机，43 副驾：没人时收成一个点
	if ((part == 42 && crew < 0.5) || (part == 43 && crew < 1.5)) VERTEX = vec3(0.0, 0.4, 0.0);
	local = VERTEX;
	eye = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

// 按高度 h（米）在画面上的变化压出凹凸
vec3 dent(vec3 n, vec3 v, float h) {
	vec3 dx = dFdx(v), dy = dFdy(v);
	vec3 r1 = cross(dy, n), r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - g);
}

float stripe(float d, float w) {   // 半宽 w 的一道细线，远了自己淡掉
	float aa = fwidth(d) + 1e-5;
	return (1.0 - smoothstep(w, w + aa, abs(d))) * (1.0 - smoothstep(0.012, 0.04, aa));
}

float inside(float d) {   // 里面为正的距离变成遮罩
	float aa = fwidth(d) + 1e-5;
	return smoothstep(-0.5 * aa, 0.5 * aa, d);
}

float glyph(vec2 q, float index) {   // q 在一个字格里 0..1，y 向下
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return 0.0;
	vec2 cell = vec2(mod(index, 8.0), floor(index / 8.0));
	return texture(marks, (cell + clamp(q, 0.02, 0.98)) / vec2(8.0, 5.0)).r;
}

void fragment() {
	if (leaf != 0.0) {
		vec3 p = local;
		float past = min(doors.y, doors.z);
		vec2 arc = vec2(p.z - arches.x, p.y - arches.z);
		bool mine = p.z > doors.x && p.z < past && p.y > ends.z + 0.035;
		if (part == 40) {
			bool below_pillar = front_pillar(p, UV2.y) < (pillar_plane.x > 0.0 ? -0.018 : 0.02);
			mine = mine && UV.y > doors.w && below_pillar && length(arc) > arches.w + 0.02;
		}
		else mine = mine && abs(p.x) > ends.w * 0.955 && hub == vec3(0.0) && part != 42 && part != 43;   // 后视镜、把手
		float side = p.x < 0.0 ? 1.0 : 2.0;
		if (leaf < 0.0 ? !(mine && -leaf == side) : mine && mod(floor(leaf / side), 2.0) >= 1.0) discard;
	}
	vec3 color = COLOR.rgb;
	int kind = part;
	bool paint = part == 40 || part == 41;
	bool running = crew > 0.2;
	bool brake = mod(signal, 2.0) >= 1.0;
	float beat = step(0.5, fract(TIME * 1.45));
	bool right = local.x > 0.0;
	bool turn = beat > 0.5 && mod(floor(signal / (right ? 4.0 : 2.0)), 2.0) >= 1.0;
	float beam = glow * float(running);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float rough = 0.82, spec = 0.16, metal = 0.0, coatv = 0.0, shut = 1.0;
	vec3 lit = vec3(0.0);

	if (paint) {
		if (coat.a > 0.5) color = coat.rgb;
		kind = 21;
	}
	if (part == 40) {
		vec3 p = local;
		float x = abs(p.x), y = p.y;
		vec3 look = normalize(eye - p);   // 从这一点看向镜头
		look /= max(abs(look.z), 0.35);
		if (!FRONT_FACING) {   // 车厢里：顶棚浅灰，腰线下是深色门板
			color = UV.x > 0.0 ? vec3(0.20, 0.195, 0.18) * (1.0 + 1.6 * bare) : vec3(0.022, 0.023, 0.025);
			kind = 49;
			paint = false;
			float g, wd;
			panes(p, UV, UV2.y, g, wd);
			if (g > 0.006) discard;
		} else {
			float g, wd;
			float pane = panes(p, UV, UV2.y, g, wd);
			if (g > 0.006) discard;
			if (trim.a > 0.5 && UV.x < -0.15) color = trim.rgb;
			float sill = ends.z;
			float seam = 0.0;
			// 车门：一个圆角框减去后轮拱，中间再分一道
			vec2 q = vec2(p.z - arches.y, y - arches.z);
			float arch = min(length(q), length(vec2(p.z - arches.x, y - arches.z))) - arches.w;
			float door = rmin(rmin(p.z - doors.x, min(doors.z - p.z, length(q) - arches.w - 0.045), 0.05), min(y - sill - 0.035, UV.y - doors.w), 0.06);
			seam = max(seam, stripe(door, 0.0026));
			if (door > 0.0) seam = max(seam, stripe(p.z - doors.y, 0.0026));
			// 机盖、尾门、保险杠、充电口
			float hood = rmin(mix(0.70, 0.86, clamp((p.z - ends.x) / (cowl.x - ends.x), 0.0, 1.0)) * ends.w - x, min(p.z - ends.x - 0.075, cowl.x + 0.19 * (cowl.y - cowl.x) * x * x - 0.035 - p.z), 0.08);
			if (face != 3 && y > lamp.w + 0.01 && p.z < cowl.y) seam = max(seam, stripe(hood, 0.0028));
			float lid = rmin(boot.x - x, min(p.z - boot.y, y - boot.z), 0.07);
			if (p.z > boot.y - 0.05 && x < boot.x + 0.05) seam = max(seam, stripe(lid, 0.0028));
			if (face != 3) {
				float nose = p.z - ends.x, rump = ends.y - p.z;
				if (nose > 0.3 && nose < arches.x - ends.x) seam = max(seam, stripe(y - lamp.z - sweep.x * 0.55 + 0.02, 0.0022));
				if (rump > 0.3 && rump < ends.y - arches.y) seam = max(seam, stripe(y - tail.z - sweep.z * 0.3 + 0.03, 0.0022));
				if (right) {
					vec2 cap = abs(vec2(p.z - arches.y - 0.12, y - arches.z - arches.w - 0.13)) - vec2(0.045);
					seam = max(seam, stripe(length(max(cap, 0.0)) - 0.025, 0.0018));
				}
			}
			color *= 1.0 - 0.9 * seam;
			// 泥点灰尘：越靠下越多，轮子后头最重
			float dust = smoothstep(0.62, 0.22, y) * (0.10 + 0.22 * grain(vec2(p.z * 9.0, y * 14.0)) * grain(vec2(p.z * 31.0, y * 27.0)));
			color = mix(color, vec3(0.20, 0.18, 0.15), dust);
			spec = 0.6;
			// 黑色塑料件：下护板、越野车轮眉、风挡下沿的导水槽、后保险杠下半截
			float black = inside(sill - y);
			if (face == 1) black = max(black, inside(0.055 - arch) * step(y, arches.z + arches.w + 0.06));
			if (wd > -0.07 * (cowl.y - cowl.x) && p.z < cowl.x + 0.19 * (cowl.y - cowl.x) * x * x + 0.01 && x < ends.w * 0.86) black = 1.0;
			float back = ends.y - p.z;
			if (back < 0.45) black = max(black, inside(rmin(boot.w - y, 0.66 * ends.w - x, 0.05)));
			// 门窗外圈的黑胶条，侧窗下沿一道亮条
			float rubber = inside(pane + 0.012);
			float bright = (wd < -0.05 && face != 2) ? inside(pane + 0.026) * step(UV.x, 0.045) : 0.0;
			// 车头
			float ahead = p.z - ends.x;
			float reach = x + ahead * 0.72;       // 顺着车角拐过去的长度
			if (ahead < 0.95 && lamp.y > 0.0) {
				// 格栅
				float hw = mix(mouth.y, mouth.x, clamp((y - mouth.z) / max(mouth.w - mouth.z, 0.01), 0.0, 1.0));
				float g1 = rmin(hw - x, min(y - mouth.z, mouth.w - y), 0.03);
				float g2 = rmin(chin.x + (y - chin.y) * 0.25 - x, min(y - chin.y, chin.z - y), 0.025);
				float vent = clamp((y - chin.y) / 0.20, 0.0, 1.0);
				float slot = rmin(mix(0.124, 0.062, vent) - abs(reach - chin.w + 0.05 - vent * 0.085), min(y - chin.y - 0.012, chin.z + 0.10 - y), 0.036);
				float hole = max(max(g1, g2), slot);
				if (hole > -0.014 && ahead < 0.45) {
					vec2 c = vec2(p.x, y) - look.xy * 0.035;   // 往里退一点，看着有深度
					float bar;
					if (g1 > g2 && face == 1) {
						vec2 h = vec2(c.x / 0.05, c.y / 0.029);
						h.x += 0.5 * mod(floor(h.y), 2.0);
						vec2 f = abs(fract(h) - 0.5);
						bar = smoothstep(0.34, 0.42, max(f.x, f.y * 0.9 + f.x * 0.25));
					} else {
						float f = abs(fract(c.y / (g1 > g2 ? 0.036 : 0.03)) - 0.5);
						bar = smoothstep(0.35, 0.46, f);
					}
					float far = smoothstep(0.004, 0.02, fwidth(y));
					bar = mix(bar, 0.4, far);
					if (slot > max(g1, g2)) bar = 0.0;
					vec3 inner = mix(vec3(0.004), g1 > g2 && face != 1 ? vec3(0.32, 0.34, 0.36) : vec3(0.035), bar);
					color = mix(color, inner, inside(hole));
					float rim = g1 > g2 ? inside(g1 + 0.014) - inside(g1) : 0.0;
					if (rim > 0.3) {
						color = face == 1 ? vec3(0.03) : vec3(0.62, 0.64, 0.66);
						metal = face == 1 ? 0.0 : 0.85;
					}
					if (hole > 0.0) {
						paint = false;
						kind = 21;
						metal = g1 > g2 && face != 1 ? 0.5 * bar : 0.0;
						shut = mix(0.35, 1.0, bar);
					}
					if (slot > 0.004) {
						float blade = inside(0.009 - abs(reach - chin.w - 0.02 - 0.055 * vent)) * inside(slot - 0.018);
						color += vec3(0.34, 0.38, 0.41) * blade;
						if (running) lit += vec3(1.0, 0.95, 0.86) * blade * (0.25 + 1.2 * glow);
					}
				}
				if (face == 2) {   // 封闭前脸上的贯穿灯带
					float t = sweep.w - abs(y - mix(lamp.z, lamp.w, 0.72));
					if (x < lamp.x + 0.02 && ahead < 0.4 && t > -0.004) {
						color = mix(color, vec3(0.02), inside(t + 0.004));
						paint = false;
						if (running) lit += vec3(1.0, 0.96, 0.9) * inside(t - 0.002) * (0.9 + 1.6 * glow);
						else color = mix(color, vec3(0.55), inside(t - 0.002));
					}
				}
				// 大灯：一整块透明罩子，里面黑底、两颗透镜、上沿一条日行灯
				float t = clamp((reach - lamp.x) / (lamp.y - lamp.x), 0.0, 1.0);
				float low = lamp.z + sweep.x * t * 0.75, high = lamp.w + sweep.x * t - sweep.y * t * t;
				float d = rmin(rmin(reach - lamp.x - (y - low) * 0.35, lamp.y - reach, 0.03), min(y - low, high - y), 0.02);
				if (d > -0.004) {
					paint = false;
					kind = 21;
					rough = 0.05;
					spec = 0.9;
					vec3 glassy = vec3(0.018, 0.020, 0.024);
					float mid = 0.46 * low + 0.54 * high - 0.006;
					for (int i = 0; i < 2; i++) {
						vec2 c = vec2(reach - mix(lamp.x, lamp.y, 0.26 + 0.27 * float(i)), y - mid) - look.xy * 0.014 * vec2(right ? 1.0 : -1.0, 1.0);
						float r = length(c), size = 0.036;
						if (face == 3) size = 0.048;
						float bowl = inside(size - r), lens = inside(size * 0.72 - r);
						glassy = mix(glassy, vec3(0.42, 0.44, 0.47) * (0.55 + 0.45 * c.y / size), bowl);
						glassy = mix(glassy, vec3(0.05, 0.06, 0.08) + 0.7 * smoothstep(0.35, 0.0, length(c / size - vec2(-0.22, 0.28))) + 0.16 * smoothstep(0.35, 0.72, r / size), lens);
						lit += vec3(1.0, 0.94, 0.82) * lens * beam * beam * 5.0 * inside(d - 0.004);
					}
					// 灯腔底下的细肋
					float rib = smoothstep(0.3, 0.45, abs(fract(reach / 0.011) - 0.5)) * (1.0 - smoothstep(0.003, 0.008, fwidth(reach)));
					glassy += vec3(0.05) * rib * inside(low + 0.022 - y);
					float strip = inside(min(d - 0.006, 0.019 - max(high - y, 0.0))) ;
					float signalled = step(0.52, t);
					vec3 bulb = turn ? vec3(1.0, 0.42, 0.04) : vec3(1.0, 0.97, 0.92);
					glassy = mix(glassy, vec3(0.62, 0.64, 0.66), strip * 0.75);
					if (turn) lit += bulb * strip * signalled * 4.5;
					if (running && !(turn && signalled > 0.5)) lit += bulb * strip * (1.1 + 1.6 * glow);
					color = mix(vec3(0.006), glassy, inside(d - 0.003));
				}
			}
			// 车尾
			float along = x + back * 0.72;
			if (back < 0.95 && tail.y > 0.0) {
				float t = clamp((along - tail.x) / (tail.y - tail.x), 0.0, 1.0);
				float low = tail.z + sweep.z * t * 0.4, high = tail.w + sweep.z * t;
				float d = rmin(rmin(along - tail.x + (y - low) * 0.25, tail.y - along, 0.03), min(y - low, high - y), 0.022);
				float link = sweep.w > 0.0 && x < tail.x + 0.04 && back < 0.5 ? sweep.w - abs(y - mix(tail.z, tail.w, 0.62)) : -1.0;
				if (max(d, link) > -0.004) {
					paint = false;
					kind = 21;
					rough = 0.06;
					spec = 0.9;
					vec3 lens = vec3(0.20, 0.006, 0.010);
					float fin = smoothstep(0.25, 0.4, abs(fract(along / 0.013) - 0.5)) * (1.0 - smoothstep(0.003, 0.009, fwidth(along)));
					lens *= 0.65 + 0.7 * fin;
					float tube = max(inside(0.006 - abs(d - 0.017)), inside(link - 0.006));
					float core = inside(d - 0.034);
					// 下边一格白的是倒车灯，挨着的是转向灯
					float foot = core * inside(low + 0.40 * (high - low) - y);
					float white = foot * step(t, 0.34);
					float amber = foot * step(0.34, t);
					lens = mix(lens, vec3(0.55, 0.56, 0.58), white);
					lens = mix(lens, vec3(0.42, 0.14, 0.02), amber * 0.8);
					lens = mix(lens, vec3(0.42, 0.02, 0.02), tube);
					lit += vec3(1.0, 0.035, 0.02) * tube * (beam * 1.8 + 0.10 * float(running));
					if (brake) lit += vec3(1.0, 0.03, 0.02) * (core * (1.0 - foot) * 3.2 + tube * 2.6);
					if (turn) lit += vec3(1.0, 0.38, 0.03) * amber * 5.0;
					color = mix(vec3(0.02), lens, inside(max(d, link) - 0.002));
				}
				// 保险杠上的反光片
				float dot_ = rmin(0.075 - abs(along - tail.x - 0.24), 0.013 - abs(y - boot.w - 0.05), 0.008);
				if (dot_ > 0.0) {
					color = vec3(0.32, 0.012, 0.012);
					paint = false;
					rough = 0.2;
				}
			}
			if (black > 0.0 && lit == vec3(0.0) && kind == 21 && paint) {
				color = mix(color, vec3(0.013, 0.014, 0.016) + 0.012 * grain(p.zy * 160.0) + dust * 0.10, black);
				if (black > 0.5) { kind = 0; paint = false; rough = 0.68; spec = 0.35; }
			}
			if (bright > 0.5) { color = vec3(0.60, 0.62, 0.64); paint = false; metal = 0.9; rough = 0.2; kind = 21; }
			if (rubber > 0.5) {   // 胶条是哑的，立柱是钢琴黑
				color = vec3(0.006, 0.007, 0.008);
				paint = false;
				kind = 21;
				metal = 0.0;
				rough = pane > 0.02 ? 0.12 : 0.6;
			}
		}
	}

	if (kind == 31) {
		// 深色隔热玻璃，沿上缘加深，斜视时增强天空反光。
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float sky = smoothstep(0.03, 0.32, ray.y);
		color *= 0.23 + 0.46 * sky;
		color += vec3(0.05, 0.08, 0.11) * (0.14 + edge) * sky;  // 街上反射.gd 提供实时反射，这里只补天光底色
		rough = 0.06;
		spec = 1.0;
	} else if (kind == 11) {
		lit += color * UV.x * glow;
		color = mix(color * 0.75, color * 0.32, lamp_night);
		rough = 0.2;
		spec = 0.52;
	} else if (kind == 26) {
		lit += color * UV.x * 0.9;   // 屏幕、指示灯，一直亮
		color *= 0.2;
		rough = 0.15;
	} else if (part == 44) {
		// 单独的红灯：高位刹车灯、货车和两轮车的尾灯
		lit += vec3(1.0, 0.04, 0.02) * (brake ? 3.4 : 1.2 * glow * UV.x);
		color = vec3(0.26, 0.008, 0.010);
		rough = 0.12;
		spec = 0.8;
	} else if (part == 45) {
		// 号牌：蓝底白字，UV.x 到 2 以上的是新能源绿牌，多一位
		bool green = UV.x > 1.5;
		vec2 q = vec2(green ? UV.x - 2.0 : UV.x, UV.y);
		vec3 base = green ? mix(vec3(0.10, 0.46, 0.22), vec3(0.72, 0.86, 0.76), smoothstep(0.05, 0.75, q.y)) : vec3(0.010, 0.060, 0.42);
		vec3 ink = green ? vec3(0.012) : vec3(0.86);
		float seed = floor(plate + 0.5) + 3.0;
		float slots = green ? 8.0 : 7.0;
		float gap = 0.035;
		float wide = (0.90 - gap) / slots;
		float at = q.x - 0.05;
		float slot = floor(at / wide);
		if (at > 2.0 * wide + gap) slot = floor((at - gap) / wide);
		else if (slot >= 2.0) slot = -1.0;
		float left = slot * wide + (slot >= 2.0 ? gap : 0.0);
		float ink_at = 0.0;
		if (slot >= 0.0 && slot < slots) {
			float roll = hash(seed * 7.13 + slot * 3.7);
			float mark = floor(roll * 10.0);
			if (slot == 0.0) mark = 34.0;
			else if (slot == 1.0) mark = 10.0;
			else if (slot == 2.0 && green) mark = 13.0;
			else if (slot < 5.0 && hash(seed * 1.9 + slot * 11.0) > 0.68) mark = 10.0 + floor(roll * 23.99);
			ink_at = glyph(vec2((at - left) / wide * 1.06 - 0.03, (1.0 - q.y - 0.15) / 0.70), mark);
		}
		ink_at = max(ink_at, inside(0.011 - length((q - vec2(0.05 + 2.0 * wide + gap * 0.5, 0.5)) * vec2(1.0, 0.32))));
		vec2 rim = min(q, 1.0 - q) * vec2(0.44, 0.14);
		float line = min(rim.x, rim.y);
		ink_at = max(ink_at, inside(0.0022 - abs(line - 0.0055)));
		color = mix(base, ink, ink_at);
		rough = 0.35;
		spec = 0.6;
		lit += color * beam * 0.10 * step(0.0, local.z);   // 后牌照灯
	} else if (part == 46) {
		// 轮胎：hub 是没转之前的位置，胎面有花纹沟，胎侧有字圈
		float radius = length(hub.yz), a = atan(hub.z, hub.y);
		float worn = grain(vec2(a * 18.0, hub.x * 60.0));
		color = vec3(0.016, 0.0165, 0.018) * (0.85 + 0.4 * worn);
		float size = UV2.x;
		float side = smoothstep(0.985, 0.955, radius / size);
		float block = a * size / 0.034;
		float w = fwidth(block);
		float near = 1.0 - smoothstep(0.25, 0.7, w);
		float lane = UV.x;    // 胎面上的横向位置 0..1
		float cut = smoothstep(0.40, 0.46, abs(fract(block + abs(lane - 0.5) * 2.2) - 0.5)) * step(0.16, abs(lane - 0.5));
		cut = max(cut, smoothstep(0.012, 0.004, abs(abs(lane - 0.5) - 0.16)) + smoothstep(0.012, 0.004, abs(lane - 0.5)));
		float tread = (1.0 - side) * near;
		color *= 1.0 - 0.75 * clamp(cut, 0.0, 1.0) * tread;
		float ring = side * near;
		float word = step(0.45, hash(floor(a * 26.0))) * step(0.12, fract(a * 26.0)) * step(0.5, sin(a * 2.0));
		float band = inside(0.0045 * 1.6 - abs(radius - size * 0.865));
		color += vec3(0.030) * word * band * ring;
		color += vec3(0.012) * ring * stripe(radius - size * 0.925, 0.0015);
		color = mix(color, vec3(0.11, 0.10, 0.085), 0.10 + 0.10 * worn - 0.07 * side);
		rough = 0.88 - 0.12 * side - climate.y * 0.35;
		spec = 0.3;
	} else if (part == 47) {
		// 铝合金轮毂，凹处发暗
		metal = 0.82;
		rough = 0.30;
		spec = 0.6;
		color *= 0.55 + 0.45 * UV.x;
		shut = 0.35 + 0.65 * UV.x;
		color = mix(color, vec3(0.13, 0.115, 0.10), 0.12);
	} else if (part == 42 || part == 43) {
		// 司机和乘客，UV.x 为 1 的是上衣
		float seed = floor(crew) * 5.3 + (part == 43 ? 2.7 : 0.0);
		if (UV.x > 0.5) color = 0.05 + 0.42 * vec3(hash(seed), hash(seed + 1.7), hash(seed + 3.1));
		rough = 0.9;
		shut = 0.55;
		color *= 0.75;
	} else if (kind == 49) {
		rough = 0.92;
		shut = 0.5;
		color *= 0.75;
	} else if (part == 48) {
		// 红白相间的反光贴
		float s = fract(UV.x);
		color = s < 0.5 ? vec3(0.42, 0.012, 0.015) : vec3(0.74);
		rough = 0.3;
		spec = 0.7;
	} else if (part == 50) {
		// 皮座垫、把套：细纹理的黑色软料
		color *= 0.85 + 0.3 * grain(local.zx * 220.0);
		rough = 0.62;
		spec = 0.4;
	} else if (part == 51) {
		// 公交橡胶地板的细纹在远处渐隐，避免走动时闪烁。
		vec2 p = local.xz * 105.0;
		float detail = 1.0 - smoothstep(0.45, 1.15, max(fwidth(p.x), fwidth(p.y)));
		color *= 1.0 + (grain(p) - 0.5) * 0.35 * detail;
		rough = 0.88;
		spec = 0.18;
	} else if (part == 52) {
		lit = color * mix(0.18, 1.45, lamp_night);
		rough = 0.45;
	} else if (part == 53) {
		vec3 amber = vec3(1.0, 0.32, 0.035);
		vec3 green = vec3(0.075, 1.0, 0.32);
		color = mix(amber, green, step(0.9, bus_gate)) * 0.24;
		float active = step(0.01, bus_gate);
		lit = color * active * mix(1.0 + beat * 4.0, 4.0, step(0.9, bus_gate));
	} else if (part == 54) {
		lit = vec3(1.0, 0.12, 0.035) * bus_request * 2.1;
		rough = 0.48;
	} else if (part == 55) {
		lit = vec3(1.0, 0.36, 0.035) * float(turn) * 2.8;
		rough = 0.18;
		spec = 0.62;
	} else if (kind == 21 || kind == 29) {
		if (paint) {
			// 清漆层：底漆带一点金属粉，朝天的面映一点天光，地平线附近最亮。
			vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
			float horizon = 1.0 - smoothstep(0.0, 0.21, abs(ray.y - 0.12));
			float chroma = max(color.r, max(color.g, color.b)) - min(color.r, min(color.g, color.b));
			color *= mix(1.0, 0.62, edge) * (0.61 + 0.36 * smoothstep(-0.33, 0.24, ray.y));
			color += vec3(0.10, 0.125, 0.16) * (0.15 + edge) * (smoothstep(0.0, 0.5, ray.y) + 1.35 * horizon);
			metal = 0.10 + 0.25 * chroma;
			rough = 0.245 - climate.y * 0.07;
			spec = 0.6;
			coatv = 1.0;
		} else if (part != 40) {
			color += vec3(0.035, 0.041, 0.054) * edge;
			rough = 0.29 - climate.y * 0.12;
			spec = 0.52;
			if (kind == 29 || UV2.x > 0.0) {
				metal = 0.7;
				color *= 0.85;
				rough = 0.2;
			}
		}
	}
	ALBEDO = color;
	EMISSION = lit;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	CLEARCOAT = coatv;
	CLEARCOAT_ROUGHNESS = 0.06;
	AO = shut;
	AO_LIGHT_AFFECT = 1.0;
}
