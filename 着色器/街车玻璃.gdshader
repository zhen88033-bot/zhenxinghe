shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// 街车的车窗玻璃：和车身同一张弧面，窗外的部分丢掉。前排看得清人，后排贴深色膜，斜着看映天光。
#include "街车窗.gdshaderinc"
uniform vec4 film = vec4(0.24, 0.40, 0.70, 0.78);  // 前风挡、前门、后门、后风挡挡掉多少光
uniform vec4 doors = vec4(99.0);
instance uniform float leaf : instance_index(7) = 0.0;   // 同 街车.gdshader
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float glass, wind;
	panes(local, UV, UV2.y, glass, wind);
	if (glass < 0.006) discard;
	if (leaf != 0.0) {
		bool mine = wind <= 0.0 && local.z > doors.x && local.z < min(doors.y, doors.z);
		float side = local.x < 0.0 ? 1.0 : 2.0;
		if (leaf < 0.0 ? !(mine && -leaf == side) : mine && mod(floor(leaf / side), 2.0) >= 1.0) discard;
	}
	float shade = local.z < cowl.y && wind > 0.0 ? film.x : wind > 0.0 ? film.w : local.z < posts.x ? film.y : film.z;
	// 四周一圈黑色釉边，前风挡上沿再压一条防晒带
	float frit = 1.0 - smoothstep(0.008, 0.020, glass);
	if (wind > 0.0 && local.z < cowl.y) shade = max(shade, 0.75 * smoothstep(0.14, 0.05, (cowl.y - local.z) / (cowl.y - cowl.x)));
	shade = max(shade, frit);
	vec3 color = vec3(0.012, 0.017, 0.019);
	if (wind > 0.0 && local.z > cowl.z) {   // 后风挡的除霜丝
		float s = abs(fract(local.z / 0.045) - 0.5) * 0.045;
		float w = fwidth(local.z) + 1e-5;
		shade = max(shade, 0.9 * (1.0 - smoothstep(0.0008, 0.0008 + w, s)) * (1.0 - smoothstep(0.004, 0.012, w)));
	}
	if (!FRONT_FACING) shade *= 0.35;   // 从车里往外看的那一面别再压暗一遍
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 4.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	color += vec3(0.10, 0.14, 0.18) * edge * smoothstep(-0.05, 0.4, ray.y);
	ALBEDO = color;
	ALPHA = clamp(mix(shade, 1.0, 0.75 * edge + 0.06), 0.0, 1.0);
	ROUGHNESS = 0.045;
	SPECULAR = 0.85;
}
