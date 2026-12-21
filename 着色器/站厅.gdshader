shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 paint : source_color;
uniform bool stone = false;
global uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
varying vec3 facing;

void vertex() {
	local_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	facing = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec2 p = local_pos.xz;
	float x = abs(p.x);
	float z = min(abs(p.y-11.),min(abs(p.y-2.),abs(p.y+4.)));
	float d = min(abs(x-3.),abs(x-7.));
	float light = 0.61 + 0.34*exp(-d*d*0.65);
	light *= 0.92 + 0.13*facing.z - 0.2*abs(facing.x);
	if (stone) {
		float ao = length(max(vec2(abs(x-4.6),z)-0.50,vec2(0.)));
		ao = min(ao,length(max(vec2(abs(x-1.),abs(p.y-4.))-vec2(0.24,0.9),vec2(0.))));
		ao = min(ao,length(max(vec2(abs(p.x+2.17),abs(p.y-9.))-vec2(0.9,0.9),vec2(0.))));
		light *= 1.0-0.48*exp(-ao*3.);
		light += 0.18*pow(1.-abs(VIEW.z),2.);
		light += 0.22*exp(-d*d*4.);
	}
	// 石材地面和墙：大块深浅、细麻点，远处淡掉
	vec2 uv = abs(facing.y) > .6 ? p : (abs(facing.x) > abs(facing.z) ? local_pos.zy : local_pos.xy);
	float f = max(fwidth(uv.x), fwidth(uv.y)) + 1e-4;
	vec4 big = texture(detail_noise, uv*.06+.2), fine = texture(detail_noise, uv*1.3+.5);
	float wear = (.93 + .12*big.x) * mix(1., .96 + .08*fine.y, clamp(1.4 - f/.04, 0., 1.));
	if (stone) wear *= .95 + .1*texture(detail_noise, uv*.37).z;
	ALBEDO = paint.rgb * light * wear;
}
