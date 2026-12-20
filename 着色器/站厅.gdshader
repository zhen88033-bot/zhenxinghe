shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 paint : source_color;
uniform bool stone = false;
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
	ALBEDO = paint.rgb * light;
}
