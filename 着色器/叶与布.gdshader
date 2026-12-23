shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
#define NO_GLOW
#include "res://着色器/材质.gdshaderinc"
uniform float wind = 1.0;
global uniform float town_light;
global uniform vec3 day_sun;
global uniform vec3 day_sun_dir;
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_mat=int(COLOR.a*255.+.5);COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;float g=(.6+.4*sin(TIME*.31+w.x*.05))*UV2.x*wind*(1.+climate.x*1.6);
	VERTEX.x+=g*(sin(TIME*1.5+w.x*.8+w.z*.6)*.07+.03);VERTEX.z+=g*sin(TIME*1.2+w.z*.9+w.y)*.05;v_world=w;}
void fragment(){vec3 a,em;float g;vec2 h;surface(v_mat,COLOR.rgb,UV,length(VERTEX),a,h,g,em);
	if(v_mat==8){a*=.75+.5*texture(noise_tex,v_local.xz*.6).x;
		if(UV.x>0.){float sd=abs(UV.y),fa=clamp(1.-fwidth(UV.x)*9.,0.,1.);  // 有叶脉的叶子：UV.x 从叶柄到叶尖，UV.y 从左到右
			a*=.80+.30*UV.x;a=mix(a,a*1.45+vec3(.010,.014,.004),fa*(smoothstep(.16,.02,sd)*.75+smoothstep(.55,1.,sin((UV.x-sd*.30)*44.))*.22));}
		a=mix(a,vec3(.92,.43,.025)*(.6+COLOR.g),climate.z);a=mix(a,vec3(.55,.62,.68),climate.w*.8);BACKLIGHT=a*vec3(.95,.90,.35);}  // 透过叶子的光偏黄
	if(v_mat==13){
		a=mix(a,vec3(.61,.68,.74),climate.w*smoothstep(.05,.55,UV2.x));
		BACKLIGHT=a*.38;}
	// 树冠的影子把整棵树罩黑，补上层层叶子透下来的日光，迎着太阳看最亮
	if(v_mat==8){float toward=max(dot(-(INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz,day_sun_dir),0.);
		EMISSION=a*vec3(1.,1.,.55)*day_sun*smoothstep(0.,.3,day_sun_dir.y)*(.22+.45*toward*toward)*town_light*(1.-climate.w*.7);}
	if(v_mat==8||v_mat==13)a*=1.-.23*climate.y;
	ALBEDO=a;ROUGHNESS=.85;SPECULAR=.2;NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);}
