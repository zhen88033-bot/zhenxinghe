// 只在 Forward+ 读取不透明场景，未命中时保留环境贴图反射。
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D water_screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D water_depth : hint_depth_texture, filter_nearest, repeat_disable;

vec4 bank_reflection(vec3 pos, vec3 ray, vec3 up, mat4 proj, mat4 inv_proj) {
	if (dot(ray, up) < 0.005 || ray.z > -0.06) return vec4(0.0);
	vec4 start = proj * vec4(pos, 1.0);
	vec4 end_p = proj * vec4(pos + ray * 1600.0, 1.0);
	vec3 a = start.xyz / start.w;
	vec3 b = end_p.xyz / end_p.w;
	// 在屏幕空间等距前进，反向 Z 越大越靠近相机。
	vec3 step_p = (b - a) / 16.0;
	vec3 q = a;
	for (int i = 0; i < 16; i++) {
		q += step_p;
		if (max(abs(q.x), abs(q.y)) >= 1.0) break;
		if (textureLod(water_depth, q.xy * 0.5 + 0.5, 0.0).r <= q.z) continue;
		vec3 delta = step_p;
		for (int j = 0; j < 6; j++) {
			delta *= 0.5;
			vec3 mid = q - delta;
			if (textureLod(water_depth, mid.xy * 0.5 + 0.5, 0.0).r > mid.z) q = mid;
		}
		vec2 uv = q.xy * 0.5 + 0.5;
		float z = textureLod(water_depth, uv, 0.0).r;
		vec4 hit = inv_proj * vec4(q.xy, z, 1.0);
		float height = dot(hit.xyz / hit.w - pos, up);
		float fade = smoothstep(0.0, 0.16, height) * (1.0 - smoothstep(0.88, 1.0, max(abs(q.x), abs(q.y))));
		fade *= 1.0 - smoothstep(0.03, 0.22, (z - q.z) / max(z, 0.000001));
		return vec4(textureLod(water_screen, uv, 0.0).rgb, fade);
	}
	return vec4(0.0);
}
#endif
