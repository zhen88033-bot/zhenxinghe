shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
global uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
instance uniform float phase = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= .18 + 1.1 * smoothstep(0., .32, phase) + .36 * phase;
}

void fragment() {
	vec2 p = UV - .5;
	vec2 q = p * (.042 - phase * .021) + vec2(seed, phase * .045);
	float n = texture(detail_noise, q).r * .55 + texture(detail_noise, q*2.5).r * .3 + texture(detail_noise,q*5. - phase*.11).r * .15;
	float d = length(p)*2. + (n-.5)*.8;
	float hot = clamp(1.44 - d*.77 - n*.9 - phase*1.05, 0., 1.);
	vec3 coal = mix(vec3(.034,.026,.023), vec3(1.1,.095,.006), smoothstep(.03,.42,hot));
	ALBEDO = mix(coal, vec3(3.4,1.9,.48), smoothstep(.42,.91,hot));
	ALPHA = (1. - smoothstep(.72,.96,d)) * (1. - smoothstep(.4,1.,phase));
}
