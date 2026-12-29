shader_type spatial;
render_mode unshaded, cull_disabled;
// 车内后视镜的镜面：左右反过来贴上小视口的画面，四周压一道细黑边。
uniform sampler2D scene : source_color, filter_linear, repeat_disable;
uniform bool rounded = false;
uniform vec2 size = vec2(0.23, 0.062);
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 uv = vec2(at.z, at.y) / size + 0.5;
	if (rounded && dot(pow(abs(uv * 2.0 - 1.0), vec2(3.64)), vec2(1.0)) > 1.0) discard;
	vec2 e = min(uv, 1.0 - uv) * size;
	ALBEDO = texture(scene, vec2(1.0 - uv.x, 1.0 - uv.y)).rgb * vec3(0.90, 0.95, 0.97) * smoothstep(0.0, 0.0025, min(e.x, e.y));
}
