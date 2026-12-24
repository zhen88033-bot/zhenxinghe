shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
// 一团火苗：竖着的面片始终朝着人。heat 是烧得多旺（0 灭了），seed 让每团烧得不一样
global uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
instance uniform float heat = 1.0;
instance uniform float seed = 0.0;
void vertex(){
	vec3 to=INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz;
	to.y=0.;to=normalize(to+vec3(1e-4,0.,0.));
	vec3 side=cross(vec3(0.,1.,0.),to);
	float s=mix(.35,1.,heat);
	vec3 w=MODEL_MATRIX[3].xyz+side*VERTEX.x*s+vec3(0.,1.,0.)*VERTEX.y*s*(.92+.12*sin(TIME*9.+seed*7.));
	VERTEX=(VIEW_MATRIX*vec4(w,1.)).xyz;
	MODELVIEW_MATRIX=mat4(1.);
}
void fragment(){
	vec2 p=vec2(UV.x-.5,1.-UV.y);
	float t=TIME+seed*13.;
	float n=texture(detail_noise,vec2(p.x*.55+seed*.37,p.y*.42-t*.62)).r*.6+texture(detail_noise,vec2(p.x*1.3-seed*.21,p.y*.9-t*1.15)).r*.4;
	p.x+=(n-.5)*.34*p.y;
	float body=1.-smoothstep(.0,.42*(1.-p.y*.78),abs(p.x));  // 底下宽，往上收尖
	float k=body*smoothstep(1.,.3,p.y+(n-.5)*.9)*smoothstep(0.,.06,p.y)*smoothstep(0.,.15,heat);
	k=smoothstep(.12,.72,k);
	ALBEDO=mix(vec3(.95,.12,.01),mix(vec3(1.,.27,.02),vec3(1.,.66,.16),smoothstep(.6,1.,k)),smoothstep(.1,.6,k))*1.15;
	ALPHA=smoothstep(0.,.55,k);
}
