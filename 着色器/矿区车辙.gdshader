shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 deposit : source_color = vec4(0.27,0.23,0.18,1.0);
uniform float route_length = 1.0;

float key(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0),fract(p));
	return mix(mix(key(i),key(i+vec2(1,0)),f.x),
		mix(key(i+vec2(0,1)),key(i+vec2(1,1)),f.x),f.y);
}

void fragment() {
	float lateral = UV.x - 0.5;
	float dist = UV.y * route_length;
	float wobble = (grain(vec2(dist*0.48,0.1))-0.5)*0.037;
	float tracks = abs(abs(lateral+wobble)-0.245);
	float profile = 1.0-smoothstep(0.043,0.104,tracks);
	float scatter = (1.0-smoothstep(0.30,0.49,abs(lateral))) * 0.12;
	float continuity = smoothstep(0.0,1.4,min(dist,route_length-dist));
	float noise = grain(vec2(UV.x*32.0,dist*2.8));
	float tread = smoothstep(0.41,0.68,fract(dist*4.4+abs(lateral)*1.6));
	float close_view = 1.0-smoothstep(0.055,0.20,fwidth(dist));
	ALBEDO = deposit.rgb;
	ALPHA = (scatter+profile*(0.26+noise*0.34+tread*0.11*close_view))*continuity;
	ROUGHNESS = 0.99;
	SPECULAR = 0.09;
}
