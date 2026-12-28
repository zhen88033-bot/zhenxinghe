shader_type spatial;
render_mode cull_disabled;
global uniform float lamp_real;
uniform sampler2D industrial_detail : repeat_enable, filter_linear_mipmap;
global uniform float town_light;
global uniform vec4 climate;  // 碗、缸这类薄壁要看得见里面
#include "res://着色器/材质.gdshaderinc"
#include "res://着色器/地面.gdshaderinc"
// 31 城里的步道砖 32 路缘石 33 盲道 34 球场草皮 35 塑胶跑道，画法在 地面.gdshaderinc
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;v_mat=int(COLOR.a*255.+.5);
	// 步道按路段长度拉伸，砖缝仍以米为单位。
	if(v_mat==9||(v_mat>=31&&v_mat<=33)) v_local.x*=length(MODEL_MATRIX[0].xyz);
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
// 老家静态网格使用院子局部坐标。只给固定建筑和柴垛做接触遮蔽。
float yard_contact(vec2 p, vec2 center, vec2 radius, float spread){
	float edge = length(max(abs(p-center)-radius,vec2(0.)));
	return 1.-smoothstep(0.,spread,edge);
}

void fragment(){vec3 a,em;float g;vec2 h;
	{float up=v_lnormal.y*(FRONT_FACING?1.:-1.),y=v_world.y-detail_origin.y;  // 城里的零件跟楼体一样压天光：棚子、窗台底下最暗，越靠近街面越暗
	AO=mix(1.,up<-.5?.45:up<.5?mix(.68,1.,smoothstep(0.,12.,y)):1.,town_light);}
	if(v_mat>=31&&v_mat<=35){
		a=COLOR.rgb;em=vec3(0.);g=0.;float rough=.92;
		vec3 an=abs(v_lnormal);bool up=v_lnormal.y>.6;vec2 p=up?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy),s=vec2(0.);
		bool trail=(v_mat==31||v_mat==35)&&UV.x>0.;if(trail||(v_mat==33&&UV.x>0.))p=UV;  // 公园步道：砖顺着路铺，UV.x 是走了多远，UV.y 是横着的位置；路口转角的砖和盲道也这么铺
		vec2 gx=dFdx(p),gy=dFdy(p);float f=max(length(gx),length(gy))+1e-4;
		if(v_mat==31){a*=.79;gpaver(p,vec2(.25,.125),.008,f,true,a,s,rough);}
		else if(v_mat==34)ggrass(p,f,0.,vec3(.02),a,s);
		else if(v_mat==35)grubber(p,f,a,s);
		else{
			vec4 fine=texture(detail_noise,p*.80),mid=texture(detail_noise,p*.19+.3),big=dsm(p*.021+.4);
			float k=dfade(f,.03);
			if(v_mat==32){  // 一米一块的花岗岩路缘石；转角上的沿 UV 量长度
				float at=UV.x>0.?UV.x:p.x,e=abs(fract(at)-.5);
				a*=mix(1.,.80+.38*fine.x,k)*(.70+.28*big.x+.14*mid.y)*(.93+.12*dh21(vec2(floor(at),3.)));
				a=mix(a,a*.42,smoothstep(.80,.96,fine.y)*k*.7);
				a=mix(a,vec3(.12,.105,.085),smoothstep(.52,.70,mid.x*.5+big.y*.5)*.40);  // 溅上的泥
				a=mix(a,a*.30,gline(.5-e,.006,fwidth(at)+1e-4));
				s+=(fine.xy-.5)*.14*k;rough=.82;
			}else{  // 盲道砖 30 厘米一块，漆磨旧了
				vec4 t=gtile(p-vec2(0.,.01),vec2(.3,10.),.005,f,false);
				a*=mix(1.,.86+.22*fine.x,k)*(.80+.24*big.x+.10*mid.y)*(1.+(t.y-.5)*.12);
				a=mix(a,vec3(.20,.18,.15),smoothstep(.56,.74,mid.x*.45+big.z*.4+fine.z*.15)*.55);
				a*=mix(.42,1.,t.x);s+=t.zw*.6+(fine.xy-.5)*.10*k;rough=.8;
			}
		}
		float wet=climate.y*smoothstep(.40,.62,dsm(p*.043+.2).x),snow=climate.w*.8*smoothstep(.36,.58,dsm(p*.017+.6).x*.7+texture(detail_noise,p*.1).y*.3)*step(.6,v_lnormal.y);
		a=mix(a*(1.-wet*.42),vec3(.71,.79,.87),snow);s*=(1.-wet*.7)*(1.-snow*.8);
		float pool=0.;  // 步道每 24 米一盏庭院灯，左右交替。近处是真的灯（园灯.gd），远了在这里画光斑
		if(trail&&lamp_night>0.){float k=floor(UV.x/24.+.5),e=UV.x-k*24.,w=UV.y-(mod(k,2.)<.5?3.:-3.);pool=1.35/(1.+.16*(e*e+w*w))*smoothstep(30.,60.,length(VERTEX))*step(.5,k);}
		ALBEDO=a;EMISSION=em+(trail?a*vec3(1.,.72,.42)*pool*lamp_night:v_mat<=33?a*vec3(1.,.66,.36)*.30*lamp_night*mix(1.,mix(.18,1.,smoothstep(45.,80.,length(VERTEX))),lamp_real):vec3(0.));ROUGHNESS=mix(rough,.14,wet*(1.-snow));SPECULAR=.2+.35*wet;
		NORMAL=gbump(normalize(NORMAL),VERTEX,s,gx,gy);
	}else{
	// 36–40 对应造型.gd 中的老家材质，复用基础材质的砖缝、釉面和凹凸。
	int base_mat = v_mat;
	if(v_mat==36) base_mat=9;
	if(v_mat==37) base_mat=22;
	if(v_mat>=38 && v_mat<=40) base_mat=0;
	if(v_mat>=49 && v_mat<=56) base_mat=0;
	surface(base_mat,COLOR.rgb,UV,length(VERTEX),a,h,g,em);
	if(v_mat==36){
		vec2 p=v_local.xz;
		vec4 mottling=tn(p*.005);
		vec4 grit=texture(noise_tex,p*.32);
		float wall=1.-smoothstep(.15,1.2,p.x);
		float step_edge=1.-smoothstep(-6.75,-6.35,p.y);
		float wood=max(yard_contact(p,vec2(2.71,-6.14),vec2(1.42,.46),.46),
			yard_contact(p,vec2(.69,-4.95),vec2(.45,.54),.38));
		float root=1.-smoothstep(.12,.64,length(p-vec2(.8,2.1)));
		root=max(root,1.-smoothstep(.09,.48,length(p-vec2(.7,-1.2))));
		float edge=max(max(wall,root),max(step_edge,wood));
		float patina=smoothstep(.37,.69,mottling.x*.8+grit.r*.2+.21*edge);
		a*=mix(vec3(1.14,1.12,1.08),vec3(.71,.67,.59),patina);
		a*=1.-.55*wood-.24*max(wall,step_edge)-.46*root;
		float wet=climate.y*smoothstep(.27,.65,mottling.z+.1*grit.g);
		a*=1.-wet*.36;
		g=.09+.14*(1.-patina)+wet*.67;
		float snow=climate.w*smoothstep(.28,.67,mottling.y+.14*grit.b)*step(.6,v_lnormal.y)*(1.-wood);
		a=mix(a,vec3(.71,.79,.87),snow);
		h*=1.-.83*snow;
		g*=1.-snow;
	}else if(v_mat==37){
		vec2 p=v_local.xy;
		vec4 dust=tn(p*vec2(.036,.004));
		float streak=smoothstep(.46,.7,dust.g)*smoothstep(1.52,2.98,p.y);
		float shade=smoothstep(2.25,3.,p.y);
		a*=1.-.39*shade-.20*streak-.18*(1.-smoothstep(.85,1.15,p.y));
		g=.57-.25*streak;
	}else if(v_mat==38){
		vec2 p=vec2(v_local.x+v_local.y,v_local.z);
		vec4 bark=texture(noise_tex,p*vec2(.36,.025));
		float rib=smoothstep(.21,.69,bark.r*.7+bark.g*.3);
		a*=.48+.91*rib;
		h=vec2(dFdx(rib),dFdy(rib))*.0026;
	}else if(v_mat==39){
		vec2 q=UV-vec2(.09,-.06);
		float r=length(q)+.045*sin(8.*q.x)*sin(6.*q.y);
		float rings=cos(r*68.)*(1.-smoothstep(.012,.06,fwidth(r)));
		a*=vec3(1.,.93,.81)*(1.+.18*rings)*(1.-.72*smoothstep(.84,.93,length(UV)));
	}else if(v_mat==40){
		vec4 steel=texture(noise_tex,v_local.xz*vec2(.06,1.4));
		g=.77+.14*steel.g;
		a*=.85+.26*steel.r;
	}
	if(v_mat==48){  // 车漆：太阳底下亮色会冲过辉光的门槛，整块漆面像灯一样糊开。越亮的颜色压得越多，天黑了少压；光泽靠清漆反光
		a/=1.+mix(1.5,.35,lamp_night)*max(a.r,max(a.g,a.b));
		g=1.1;
	}
	if(v_mat==17 || v_mat==16 || v_mat==13 || v_mat==3){
		a=mix(a,vec3(.71,.79,.87),climate.w*.86*smoothstep(.2,.8,v_lnormal.y));
		a*=1.-climate.y*.24;
	}
	// Industrial data texture: R albedo grain, G roughness variation, B directional brushing.
	// This branch is only selected on manufacturing surfaces; existing world material IDs are unchanged.
	if(v_mat>=49 && v_mat<=56){
		vec3 an=abs(v_lnormal);
		vec2 pp=an.y>.6?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy);
		float dd=max(length(dFdx(pp)),length(dFdy(pp)));
		float near_detail=1.-smoothstep(.002,.035,dd);
		vec3 fine=texture(industrial_detail,pp*1.65+.31).rgb;
		vec3 broad=texture(industrial_detail,pp*.085+.17).rgb;
		float brush=texture(industrial_detail,pp*vec2(.22,2.85)+.27).b;
		float rough=.48,metal=0.,spec=.36;
		a=COLOR.rgb;em=vec3(0.);h=vec2(0.);
		if(v_mat==49){ // baked enamel / powdercoat
			a=mix(a,vec3(dot(a,vec3(.22,.70,.08))),.09);
			a*=.97+.085*(broad.r-.5)+near_detail*(fine.r-.5)*.095;
			rough=.43+.14*(fine.g-.5);spec=.34;
		}else if(v_mat==50){ // moulded polymer
			a*=.98+.07*(broad.r-.5)+near_detail*(fine.r-.5)*.035;
			rough=.36+.12*(fine.g-.5);spec=.40;
		}else if(v_mat==51){ // brushed steel
			a*=.92+.13*(broad.r-.5)+near_detail*(brush-.5)*.21;
			rough=.36+.22*brush;metal=.80;spec=.42;
		}else if(v_mat==52 || v_mat==54){ // concrete and smooth, painted epoxy work lanes
			float wear=smoothstep(.36,.70,broad.r);
			float grit=texture(industrial_detail,pp*.45+.63).r;
			a*=.94+.13*grit-.085*wear;
			rough=(v_mat==52?.57:.43)+.13*wear;spec=v_mat==52?.25:.33;
			if(v_mat==52 && an.y>.6){
				// Small recessed expansion seams on the 4.8m concrete bays, filtered at distance.
				vec2 cell=fract((pp+vec2(.31,.19))/4.8);
				float seam=min(min(cell.x,1.-cell.x),min(cell.y,1.-cell.y))*4.8;
				float joint=1.-smoothstep(.007,.020+dd,seam);
				a*=1.-.18*joint;
			}
			h=(fine.rg-.5)*.008*near_detail;
		}else if(v_mat==56){ // rough asphalt on the yard's existing transport route
			a*=.91+.22*texture(industrial_detail,pp*.55).r-.08*smoothstep(.35,.7,broad.r);
			rough=.87;spec=.19;h=(fine.rg-.5)*.012*near_detail;
		}else if(v_mat==55){ // factory cladding, narrow realistic panel seams
			float seam=min(fract(pp.x/1.20),1.-fract(pp.x/1.20))*1.20;
			float line=1.-smoothstep(.003,.018+dd,seam);
			a*=.98+.09*(broad.r-.5)-.17*line;
			rough=.49+.08*fine.g;spec=.34;
		}else{ // cardboard, paper and organic surfaces
			a*=.98+.15*(broad.r-.5)+near_detail*(fine.r-.5)*.06;
			rough=.77+.12*(fine.g-.5);spec=.17;h=vec2(0.);
		}
		ALBEDO=a;EMISSION=em;ROUGHNESS=rough;METALLIC=metal;SPECULAR=spec;
		NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);
	}else{
		ALBEDO=a;EMISSION=em;ROUGHNESS=mix(.95,.28,g);SPECULAR=mix(.18,.5,g);METALLIC=v_mat==40?.68:(v_mat==29?.45:0.);NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);
	}}}
