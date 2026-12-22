shader_type spatial;
global uniform vec4 climate;
global uniform float lamp_night;
// 小区、学校、商场的地面，步道底色和小街。UV=地块里的米，UV2.x=种类，与 工具/城区规划.gd 的 enum 一致：
// 0 草坪 1 人行道砖 2 沥青 3 塑胶跑道 4 停车位 5 广场石板 6 足球草坪 7 土地
#include "res://着色器/细节.gdshaderinc"
varying vec3 v_w;
varying flat int kind;
void vertex(){kind=int(UV2.x+.5);v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){
	vec3 a=COLOR.rgb*.62;vec2 p=v_w.xz;float f=max(fwidth(p.x),fwidth(p.y))+1e-4;
	vec4 n=texture(detail_noise,p*.021),m=texture(detail_noise,p*.17),t=texture(detail_noise,p*1.3);
	float hard=1.;
	if(kind==0||kind==6||kind==7){
		hard=0.;
		vec3 dry=vec3(.17,.135,.06);
		if(kind==6)a*=.86+.22*step(.5,fract(UV.x/10.));
		else a=mix(a,dry,smoothstep(.52,.75,n.x*.6+m.y*.4)*(kind==7?.25:.45)+climate.z*.4);
		a*=.62+.45*m.x+.4*(t.x-.3)*dfade(f,.3);
	}else if(kind==1){
		vec2 k=drun(UV,vec2(.4,.2),.012,f);a*=mix(.72,1.,k.x)*(.84+.28*k.y)*(.82+.3*n.x);
	}else if(kind==5){
		vec2 k=drun(UV,vec2(.9,.6),.012,f);a*=mix(.7,1.,k.x)*(.88+.2*k.y)*(.84+.28*n.x);
	}else if(kind==3){a*=.85+.25*t.x*dfade(f,.2)+.1*n.x;
	}else{
		a*=.72+.4*n.x+.25*m.y;
		if(kind==4){  // 2.7 米一个车位，画白线
			float fx=fwidth(UV.x)+1e-4,x=abs(fract(UV.x/2.7+.5)-.5)*2.7;
			float line=smoothstep(.06+fx,.05,x)*(1.-clamp(fx*2.-.3,0.,1.));
			a=mix(a,vec3(.52),max(line,smoothstep(.10+fx,.08,abs(UV.y+2.5))*(1.-clamp(fx*2.-.3,0.,1.)))*.85);}
	}
	float wet=climate.y*mix(.3,smoothstep(.45,.62,m.x*.6+n.y*.4),hard);
	a*=1.-.45*wet;
	a=mix(a,vec3(.70,.77,.85),climate.w*smoothstep(.28,.62,n.y*.5+m.x*.5));
	ALBEDO=a;ROUGHNESS=mix(.93,.12,wet*hard);SPECULAR=.15+.4*wet*hard;
	EMISSION=a*vec3(1.,.62,.32)*.13*lamp_night;
}
