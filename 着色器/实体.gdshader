shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;  // 碗、缸这类薄壁要看得见里面
#include "res://着色器/材质.gdshaderinc"
#include "res://着色器/地面.gdshaderinc"
// 31 城里的步道砖 32 路缘石 33 盲道 34 球场草皮 35 塑胶跑道，画法在 地面.gdshaderinc
void vertex(){v_local=VERTEX;v_lnormal=NORMAL;v_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;v_mat=int(COLOR.a*255.+.5);
	// 步道按路段长度拉伸，砖缝仍以米为单位。
	if(v_mat==9||(v_mat>=31&&v_mat<=33)) v_local.x*=length(MODEL_MATRIX[0].xyz);
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){vec3 a,em;float g;vec2 h;
	if(v_mat>=31&&v_mat<=35){
		a=COLOR.rgb;em=vec3(0.);g=0.;float rough=.92;
		vec3 an=abs(v_lnormal);bool up=v_lnormal.y>.6;vec2 p=up?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy),s=vec2(0.);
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
		ALBEDO=a;EMISSION=em;ROUGHNESS=mix(rough,.14,wet*(1.-snow));SPECULAR=.2+.35*wet;
		NORMAL=gbump(normalize(NORMAL),VERTEX,s,gx,gy);
	}else{
	surface(v_mat,COLOR.rgb,UV,length(VERTEX),a,h,g,em);
	if(v_mat==17 || v_mat==16 || v_mat==13 || v_mat==3){
		a=mix(a,vec3(.71,.79,.87),climate.w*.86*smoothstep(.2,.8,v_lnormal.y));
		a*=1.-climate.y*.24;
	}
	ALBEDO=a;EMISSION=em;ROUGHNESS=mix(.95,.28,g);SPECULAR=mix(.18,.5,g);METALLIC=v_mat==29?.45:0.;NORMAL=bump(normalize(NORMAL),VERTEX,h.x,h.y);}}
