shader_type spatial;
global uniform vec4 climate;
// 村子以外的大地：田、山、城里的地面。田的画法和村子周围是同一套，接得上
// 顶点色 r=城里 g=山 b=公园
#define NO_GLOW
#include "res://着色器/材质.gdshaderinc"
#include "res://着色器/地面.gdshaderinc"
uniform vec2 offset = vec2(0.0);  // 换算成村子里的坐标，田垄才对得上
varying vec2 v_city;
void vertex(){v_city=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-detail_origin.xz;v_local=VERTEX;v_lnormal=NORMAL;v_world=VERTEX+vec3(offset.x,0.,offset.y);v_mat=17;}
void fragment(){
	if(dug(v_city))discard;
	vec3 a,em;float g;vec2 h;surface(17,vec3(.2),UV,length(VERTEX),a,h,g,em);
	vec2 p=v_local.xz;float f=max(fwidth(p.x),fwidth(p.y));
	vec4 n=tn(p*.0031),m=tn(p*.021+.3),b=texture(noise_tex,p*.00071),t=texture(noise_tex,p*.23);
	vec3 grass=mix(vec3(.040,.066,.022),vec3(.088,.092,.038),n.y)*(.6+.5*m.x+.3*t.y);
	float dry=smoothstep(.36,.72,.52*n.w+.32*m.z+.16*t.x);
	grass=mix(grass,vec3(.19,.141,.052)*(.55+.8*t.z),dry*.33+climate.z*.56);
	grass*=.82+.36*t.w;
	// 山：阴坡长草木，陡处露石头
	float up=normalize(v_lnormal).y,big=texture(noise_tex,p*.00023+.4).x*.6+b.y*.4;
	vec3 hill=mix(vec3(.066,.078,.034),vec3(.125,.108,.066),smoothstep(.35,.65,big))*(.65+.5*n.x+.2*m.y);
	// 迎光坡干黄，背坡草密。沿等高线露出断续的岩层。
	float sunny=smoothstep(-.25,.32,v_lnormal.z+(m.z-.5)*.18);
	hill=mix(hill,grass*1.15,(1.-sunny)*.64);
	hill*=mix(vec3(1.),vec3(1.52,1.09,.75),sunny*.38+climate.z*.56);
	float stone=1.-smoothstep(.75,.96,up+(n.x-.5)*.22+(m.w-.5)*.075);
	float seam=sin(v_local.y*2.7+n.z*11.+m.x*2.);
	vec3 rock=vec3(.158,.136,.111)*(.56+.51*n.z+.32*t.x-.18*smoothstep(.6,.94,seam));
	hill=mix(hill,rock,stone);
	a=mix(a,hill,COLOR.g);
	// 城里：方砖地，夹着草坪和土
	vec2 pg=vec2(0.);float pr=0.;
	vec3 pave=vec3(.150,.144,.134)*(.72+.35*n.x+.22*m.y);
	if(COLOR.r>.02&&f<.6)gpaver(p,vec2(.6),.010,f,false,pave,pg,pr);
	vec3 town=mix(pave,grass*.95,smoothstep(.54,.60,m.z*.55+n.w*.45));
	float c=smoothstep(.25,.6,COLOR.r+(n.x-.5)*.35+(b.x-.5)*.3);
	a=mix(a,town,c);
	// 公园的草养得勤：更绿，走近了看得出一根根的草叶
	vec2 lg=vec2(0.);
	if(COLOR.b>.01){vec3 turf=mix(vec3(.036,.074,.018),vec3(.070,.092,.028),smoothstep(.25,.8,n.y*.6+m.x*.4))*(.72+.42*m.y);
		turf=mix(turf,vec3(.19,.141,.052)*(.55+.8*t.z),dry*.10+climate.z*.56);
		if(f<.11)ggrass(p,f,.10,vec3(.060,.046,.030),turf,lg);
		a=mix(a,turf,COLOR.b);lg*=COLOR.b*(1.-climate.w*.8);}
	float snow=climate.w*smoothstep(.42,.92,up)*(.65+.29*m.x);
	float paved=c*(1.-COLOR.b);
	float wet=climate.y*mix(.34+.19*m.x,smoothstep(.48,.6,t.y*.32+m.x*.68),paved);
	ALBEDO=mix(a*(1.-wet*.48),vec3(.71,.79,.87),snow);
	ROUGHNESS=mix(.95,.09,wet);SPECULAR=.15+.5*wet;
	EMISSION=a*vec3(1.,.62,.32)*.09*c*lamp_night;
	float relief=(t.z-.5)*.008+stone*COLOR.g*(.013*seam+.027*m.y);
	vec2 slope=h*(1.-COLOR.g)+vec2(dFdx(relief),dFdy(relief))*(1.-smoothstep(.035,.28,f));
	slope*=(1.-paved)*(1.-snow*.7);
	pg*=paved*(1.-smoothstep(.54,.60,m.z*.55+n.w*.45))*(1.-wet*.8)*(1.-snow*.7);
	pg+=lg;slope+=vec2(dot(pg,dFdx(p)),dot(pg,dFdy(p)));
	NORMAL=bump(normalize(NORMAL),VERTEX,slope.x,slope.y);}
