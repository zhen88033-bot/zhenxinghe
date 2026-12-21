shader_type spatial;
global uniform vec4 climate;
// 河、湖
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 v_p;
void vertex(){v_p=VERTEX;}
void fragment(){
	vec2 a=texture(noise_tex,v_p.xz*.021+TIME*vec2(.006,.003)).xy,b=texture(noise_tex,v_p.zx*.067-TIME*vec2(.008,.005)).xy;
	vec2 n=(a+b-1.)*.16*clamp(1.2-length(VERTEX)/900.,.15,1.);
	ALBEDO=vec3(.022,.038,.036);ROUGHNESS=.09;SPECULAR=.6;
	ALBEDO=mix(ALBEDO,vec3(.23,.35,.43)+.21*a.y+.14*smoothstep(.46,.49,b.x),climate.w);
	n*=1.-.94*climate.w;
	NORMAL=normalize((VIEW_MATRIX*vec4(n.x,1.,n.y,0.)).xyz);}
