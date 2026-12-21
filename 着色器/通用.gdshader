shader_type spatial;
// 城里方块拼的东西共用的材质：店里的柜台、货架、墙地顶，街上的站牌、地铁口、单车和大巴。
// 由 脚本/细节材质.gd 按颜色和种类发放，同一种只建一份。
// 种类：0 漆面、塑料 1 地砖 2 木 3 金属 4 墙面 5 吊顶 6 玻璃 7 水泥、石材
#include "res://着色器/细节.gdshaderinc"
global uniform vec4 climate;  // x 风 y 雨 z 秋 w 雪
global uniform float lamp_night;
uniform vec3 albedo : source_color = vec3(.8);
uniform int kind = 0;
uniform float self_lit = 0.;  // 店里不打灯，靠自己亮一点
uniform float glow = 0.;      // 灯、屏幕：发光强度
uniform bool outdoor = false; // 在外面的会积雪、淋湿
varying vec3 v_w;
varying vec3 v_wn;
void vertex(){v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;v_wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
	vec3 a=albedo,n=v_wn;float rough=.6,spec=.35,metal=0.,dr;
	vec2 uv=dplane(v_w,n);float f=max(fwidth(uv.x),fwidth(uv.y))+1e-4;
	bool up=n.y>.6;
	if(kind==1&&up){  // 地砖 60 厘米，有缝、每块深浅不同、亮
		vec2 t=dtiles(uv,vec2(.6),.005,f);
		a*=.90+.16*t.y;a=mix(a*vec3(.42,.40,.37),a,t.x);a=dwear(a,v_w,n,.5,dr);rough=mix(.75,.22,t.x)+dr;spec=.5;}
	else if(kind==2){  // 木：纹理沿长边走，一条一条深浅不同的板
		vec2 g=abs(n.y)>.6?v_w.xz:vec2(abs(n.x)>abs(n.z)?v_w.z:v_w.x,v_w.y);  // x 顺纹，y 横纹
		float gr=dgrain(g,f),plank=dh21(vec2(floor(g.y/.14),7.));
		a=mix(vec3(dot(a,vec3(.3,.55,.15))),a,.9)*(.74+.42*gr)*(.92+.14*plank);a=dwear(a,v_w,n,.35,dr);rough=.62+dr;spec=.3;}
	else if(kind==3){  // 金属：拉丝、发亮
		vec2 g=vec2(up?v_w.x:v_w.y,up?v_w.z*40.:(abs(n.x)>abs(n.z)?v_w.z:v_w.x)*40.);
		float br=texture(detail_noise,vec2(g.x*.4,g.y*.02)).x;a*=.88+.22*mix(.5,br,dfade(f,.02));a=dwear(a,v_w,n,.4,dr);
		rough=.34+dr;metal=.55;spec=.5;}
	else if(kind==4){  // 墙漆：哑光，刷子留下的深浅
		a=dwear(a,v_w,n,.8,dr);a*=.93+.07*dsm(uv*.6).x;rough=.82+dr;spec=.25;}
	else if(kind==5){  // 吊顶：60 厘米的矿棉板，板面有细孔
		vec2 t=dtiles(v_w.xz,vec2(.6),.012,f);float pore=texture(detail_noise,v_w.xz*2.3).y;
		a*=mix(.78,1.,t.x)*(.96+.06*mix(.5,pore,dfade(f,.02)));rough=.92;spec=.15;}
	else if(kind==6){  // 玻璃：很亮的反光，斜着看更亮
		float fr=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);a=mix(a,a*1.6+.04,fr);rough=.06;spec=.6;}
	else if(kind==7){  // 水泥、石材：大块的潮印和细麻点
		vec4 m=texture(detail_noise,uv*.23+.6);a*=.86+.18*m.x;a=dwear(a,v_w,n,.9,dr);
		a*=1.-.18*smoothstep(.62,.78,texture(detail_noise,uv*.04+.3).y);rough=.9+dr;spec=.2;}
	else{a=dwear(a,v_w,n,.6,dr);rough=.52+dr;}  // 漆面、塑料
	if(outdoor){
		float wet=climate.y*(.4+.6*smoothstep(.2,.8,n.y));
		a=mix(a,a*.62,wet*.6);rough=mix(rough,.12,wet*.8);
		// 雪只落在高处朝上的面（顶棚、车顶），棚子底下的地台、座椅不积
		a=mix(a,vec3(.86,.89,.93),climate.w*smoothstep(.55,.9,n.y)*smoothstep(1.2,2.,v_w.y)*.9);}
	ALBEDO=a;ROUGHNESS=clamp(rough,.04,1.);SPECULAR=spec;METALLIC=metal;
	EMISSION=albedo*self_lit+albedo*glow*mix(.35,1.,lamp_night);}
