shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// 每颗星是一个总是朝向镜头的小方片。UV=角，UV2=(大小, 随机相位)
#include "res://着色器/昼夜.gdshaderinc"
uniform samplerCube sky_cube : filter_linear_mipmap;
uniform bool near_belt = false;
uniform float star_size = 1.0;
uniform float star_light = 1.0;
varying float vs;
void vertex(){vec3 w=near_belt?VERTEX:CAMERA_POSITION_WORLD+VERTEX*3000.;vec3 d=normalize(w-CAMERA_POSITION_WORLD);
	vec4 c4=PROJECTION_MATRIX*VIEW_MATRIX*vec4(w,1.);
	float tw=1.+COLOR.a*.55*sin(TIME*(1.4+UV2.y*3.)+UV2.y*97.)*smoothstep(1.,.2,d.y);
	vec3 c=pow(COLOR.rgb*1.25,vec3(1.6));float ext=smoothstep(.0,.28,d.y);
	if(!near_belt){vec3 g=textureLod(sky_cube,d,2.).rgb;float l=dot(g,vec3(.3,.5,.2));c*=.55+min(l*3.2,1.5);c=mix(c,c*(.4+g/(l+.02)),.28);}
	float sz=UV2.x*8.*star_size*VIEWPORT_SIZE.y/1000.,k=1.;if(sz<1.7){k=sz*sz/2.89;sz=1.7;}
	vs=sz;COLOR=vec4(c*tw*ext*k*2.6*star_light*star_night*star_dream,1.);
	c4.xy+=(UV*2.-1.)*sz*2.4/VIEWPORT_SIZE*c4.w;c4.z=0.;
	if(d.y<-.02||c4.w<=0.)c4=vec4(2.,2.,2.,1.);POSITION=c4;}
void fragment(){vec2 p=UV*2.-1.;float r=dot(p,p);if(r>1.)discard;float a=exp(-r*5.5)-.004,x=0.;
	if(vs>5.5)x=exp(-abs(p.x)*26.)*exp(-p.y*p.y*5.)+exp(-abs(p.y)*26.)*exp(-p.x*p.x*5.);
	ALBEDO=COLOR.rgb*(a+x*.22*(1.-r));}
