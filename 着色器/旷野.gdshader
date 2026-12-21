shader_type spatial;
global uniform vec4 climate;
// 村子以外的大地：田、山、城里的地面。田的画法和村子周围是同一套，接得上
// 顶点色 r=城里 g=山 b=公园
#include "res://着色器/材质.gdshaderinc"
uniform vec2 offset = vec2(0.0);  // 换算成村子里的坐标，田垄才对得上
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_world=VERTEX+vec3(offset.x,0.,offset.y);v_mat=17;}
void fragment(){
	vec3 a,em;float g;vec2 h;surface(17,vec3(.2),UV,length(VERTEX),a,h,g,em);
	vec2 p=v_local.xz;float f=max(fwidth(p.x),fwidth(p.y));
	vec4 n=tn(p*.0031),m=tn(p*.021+.3),b=texture(noise_tex,p*.00071),t=texture(noise_tex,p*.23);
	vec3 grass=mix(vec3(.040,.066,.022),vec3(.088,.092,.038),n.y)*(.6+.5*m.x+.3*t.y);
	// 山：阴坡长草木，陡处露石头
	float up=normalize(v_lnormal).y,big=texture(noise_tex,p*.00023+.4).x*.6+b.y*.4;
	vec3 hill=mix(vec3(.066,.078,.034),vec3(.125,.108,.066),smoothstep(.35,.65,big))*(.65+.5*n.x+.2*m.y);
	hill=mix(hill,vec3(.150,.135,.118)*(.6+.6*n.z),smoothstep(.93,.74,up+(n.x-.5)*.2));
	a=mix(a,hill,COLOR.g);
	// 城里：方砖地，夹着草坪和土
	vec2 q=abs(fract(p/.6)-.5);float gap=smoothstep(.5-.02-f*.8,.5,max(q.x,q.y))*clamp(1.-f*4.,0.,1.);
	vec3 pave=vec3(.150,.144,.134)*(.72+.35*n.x+.22*m.y)*(1.-.35*gap);
	vec3 town=mix(pave,grass*.95,smoothstep(.54,.60,m.z*.55+n.w*.45));
	float c=smoothstep(.25,.6,COLOR.r+(n.x-.5)*.35+(b.x-.5)*.3);
	a=mix(a,town,c);a=mix(a,grass,COLOR.b);
	float snow=climate.w*smoothstep(.42,.92,up)*(.65+.29*m.x);
	float wet=climate.y*c*smoothstep(.48,.6,t.y*.32+m.x*.68);
	ALBEDO=mix(a*(1.-wet*.48),vec3(.71,.79,.87),snow);
	ROUGHNESS=mix(.95,.09,wet);SPECULAR=.15+.5*wet;
	EMISSION=a*vec3(1.,.62,.32)*.09*c*lamp_night;
	NORMAL=bump(normalize(NORMAL),VERTEX,h.x*(1.-c)*(1.-COLOR.g),h.y*(1.-c)*(1.-COLOR.g));}
