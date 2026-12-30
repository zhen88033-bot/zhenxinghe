// 街车的车窗、立柱、门缝都按车身上的精确位置算，不按顶点插值，离多远、减了面也不走样。
// 数值由 脚本/街车造型.gd 按车型填，单位米。车头朝 -Z。
uniform vec4 cowl = vec4(99.0);   // 前风挡的下沿、上沿，后风挡的上沿、下沿，都是 z
uniform vec4 flank = vec4(99.0);  // 侧窗前端、后端的 z，后端往前斜多少，上沿离车顶多高
uniform vec4 posts = vec4(99.0);  // 侧窗立柱的 z
// 镜座附近的半宽、高度，以及沿车长方向的内收率、升高率。
uniform vec4 pillar_plane = vec4(0.0);

float front_pillar(vec3 p, float inner) {
	if (pillar_plane.x == 0.0) return inner;
	float run = p.z - cowl.x - 0.13;
	vec2 line = pillar_plane.xy + vec2(-pillar_plane.z, pillar_plane.w) * run;
	return dot(vec2(line.x - abs(p.x), p.y - line.y), vec2(0.66, 0.75));
}

float rmin(float a, float b, float r) {   // 两个「里面为正」的距离取交，拐角带圆角
	vec2 u = max(vec2(r - a, r - b), 0.0);
	return max(r, min(a, b)) - length(u);
}

// uv：离腰线多高、离车顶中线多低；inner：离前柱那条线多远，往里为正。
// 返回到窗边的距离（窗里为正）。glass 是到玻璃边的，立柱处为负
float panes(vec3 p, vec2 uv, float inner, out float glass, out float wind) {
	float x2 = p.x * p.x;
	// 风挡上下沿中间往外弧；陡的风挡在 z 上一共没多长，弧度和圆角跟着缩
	float a = cowl.y - cowl.x, b = cowl.w - cowl.z;
	float pillar = front_pillar(p, inner);
	float front = rmin(rmin(p.z - cowl.x - 0.19 * a * x2, cowl.y - 0.06 * a * x2 - p.z, 0.07 * a), pillar - 0.04, 0.10 * a);
	float back = rmin(rmin(p.z - cowl.z - 0.07 * b * x2, cowl.w - 0.15 * b * x2 - p.z, 0.08 * b), inner - 0.05, 0.11 * b);
	float leading = pillar_plane.x > 0.0 ? -pillar - 0.04 : -inner - 0.04 + 2.5 * max(p.z - cowl.y - 0.04, 0.0);
	float side = rmin(rmin(uv.x - 0.03, uv.y - flank.w, 0.05), leading, pillar_plane.x > 0.0 ? 0.085 : 0.04);
	side = rmin(side, rmin(p.z - flank.x, flank.y - flank.z * uv.x - p.z, 0.02), 0.05);
	vec4 d = abs(vec4(p.z) - posts);
	float post = min(min(d.x, d.y), min(d.z, d.w)) - 0.034;
	wind = max(front, back);
	glass = max(wind, min(side, post));
	return max(wind, side);
}
