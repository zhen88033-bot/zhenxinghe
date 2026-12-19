shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// 醒着时的星：位置和亮度照真的来，随时辰东升西落。UV=角，UV2=(星等, 随机相位)。网格由 工具/真实星空.gd 生成
#include "res://着色器/昼夜.gdshaderinc"
uniform float star_light = 1.0;
void vertex(){
	vec3 d=sky_turn*VERTEX;float k=star_night*(1.-star_dream),m=UV2.x;
	vec4 p=PROJECTION_MATRIX*VIEW_MATRIX*vec4(CAMERA_POSITION_WORLD+d*3000.,1.);
	float air=1./(max(d.y,0.)+.06);                                      // 越靠近地平线，隔的空气越厚：更暗、更黄、闪得更厉害
	float tw=1.+min(.035*air,.42)*sin(TIME*(5.+UV2.y*7.)+UV2.y*97.)*sin(TIME*(2.3+UV2.y*3.)+UV2.y*41.);
	float sz=(1.75+2.9*pow(10.,-.2*m))*max(VIEWPORT_SIZE.y,700.)/1000.;  // 亮星在眼里显得大一点
	float b=2.6*pow(10.,-.25*m)*pow(10.,-.07*(air-1.))*smoothstep(.0,.06,d.y);
	b/=1.+moon_light*.5*pow(2.2,m-1.);                                   // 月亮亮的晚上，暗星先看不见
	COLOR=vec4(pow(COLOR.rgb,vec3(1.8))*mix(vec3(1.),vec3(1.,.80,.60),clamp(air*.07-.1,0.,.8))*b*tw*star_light*k,1.);
	p.xy+=(UV*2.-1.)*sz*2.4/VIEWPORT_SIZE*p.w;p.z=0.;
	if(k<=0.||d.y<0.||p.w<=0.||dot(d,moon_dir)>cos(moon_size))p=vec4(2.,2.,2.,1.);
	POSITION=p;}
void fragment(){vec2 p=UV*2.-1.;float r=dot(p,p);if(r>1.)discard;ALBEDO=COLOR.rgb*(exp(-r*5.5)-.004);}
