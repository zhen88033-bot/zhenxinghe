shader_type spatial;
global uniform vec4 climate;
global uniform vec4 weather_sky;
global uniform float lamp_night;
// 小区、学校、商场的地面，步道底色和小街。UV=地块里的米，UV2.x=种类，与 工具/城区规划.gd 的 enum 一致：
// 0 草坪 1 人行道砖 2 沥青 3 塑胶跑道 4 停车位 5 广场石板 6 足球草坪 7 土地
#include "res://着色器/地面.gdshaderinc"
varying vec3 v_w;
varying flat int kind;
void vertex(){kind=int(UV2.x+.5);v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){
	if(dug(v_w.xz))discard;
	vec3 a=COLOR.rgb*.62;vec2 p=v_w.xz,gx=dFdx(UV),gy=dFdy(UV),g=vec2(0.);float f=max(length(gx),length(gy))+1e-4;
	vec4 n=texture(detail_noise,p*.021),m=texture(detail_noise,p*.17);
	float hard=1.,rough=.93;
	vec3 soil=vec3(.16,.125,.085);
	if(kind==0||kind==6||kind==7){
		hard=0.;
		vec3 dry=vec3(.17,.135,.06);
		if(kind==6){a*=.86+.22*dstripe(UV.x/10.,.5,f/10.);ggrass(UV,f,.0,vec3(.02),a,g);
		}else if(kind==0){
			// 踩秃的地方露土（草坪.gdshader 用同一个式子决定哪里不长草），周围的草发黄
			float thin=smoothstep(.50,.72,n.x*.6+m.y*.4),bare=smoothstep(.70,.86,dsm(p*.009+.3).x*.62+n.y*.38);
			a=mix(a,dry,thin*.45+climate.z*.4);
			vec3 ground=soil;vec2 gs=vec2(0.);
			if(bare>0.){gsoil(UV,f,ground,gs);}
			ggrass(UV,f,bare,soil,a,g);
			float open=smoothstep(.35,.9,bare+(m.z-.5)*.5*step(.01,bare));a=mix(a,ground,open*.85);g=mix(g,gs,open);
		}else{
			a=mix(a,dry,smoothstep(.52,.75,n.x*.6+m.y*.4)*.25+climate.z*.4);
			a*=.70+.40*m.x;gsoil(UV,f,a,g);
			// 墙根、没人走的地方钻出来的草
			float weed=smoothstep(.62,.72,dsm(p*.019+.7).x*.6+n.z*.4);
			if(weed>0.){vec3 green=vec3(.075,.105,.032);vec2 gg=vec2(0.);ggrass(UV,f,.4,soil,green,gg);a=mix(a,green,weed*.8);g=mix(g,gg,weed);}
		}
	}else if(kind==1){a*=.93;gpaver(UV,vec2(.4,.2),.008,f,true,a,g,rough);
	}else if(kind==5){a*=.92;ggranite(UV,vec2(.9,.6),f,a,g,rough);
	}else if(kind==3){grubber(UV,f,a,g);
	}else{
		a*=.80+.30*n.x+.16*m.y;
		gasphalt(UV,f,.75+.25*n.z,a,g,rough);
		if(kind==4){  // 2.7 米一个车位，画白线；车位当中有滴油
			float fx=fwidth(UV.x)+1e-4,x=abs(fract(UV.x/2.7+.5)-.5)*2.7;
			vec4 chip=texture(detail_noise,UV*.29),chip2=texture(detail_noise,UV*.047+.5);
			float oil=smoothstep(.55,.75,chip2.z*.6+m.z*.4)*smoothstep(.95,.3,length(vec2(1.35-x,(UV.y+.8)*.6)));
			a*=1.-.45*oil;rough-=.25*oil;
			float line=smoothstep(.06+fx,.05,x)*(1.-clamp(fx*2.-.3,0.,1.));
			line=max(line,smoothstep(.10+fx,.08,abs(UV.y+2.5))*(1.-clamp(fx*2.-.3,0.,1.)));
			line*=1.-.8*smoothstep(.58,.78,chip.x*.45+chip2.y*.55)*dfade(f,.2);
			a=mix(a,vec3(.52),line*.85);g*=1.-.55*line;}
	}
	float wet=climate.y*mix(.3,smoothstep(.45,.62,m.x*.6+n.y*.4),hard);
	a*=1.-.45*wet;
	float snow=climate.w*smoothstep(.28,.62,n.y*.5+m.x*.5);
	a=mix(a,vec3(.70,.77,.85),snow);
	ALBEDO=a;ROUGHNESS=mix(rough,.12,wet*hard);SPECULAR=.15+.4*wet*hard;
	g*=(1.-wet*hard*.8)*(1.-snow*.7);
	if(weather_sky.y>0. && hard*wet>.15 && f<.065){
		vec3 ripple=rain_ring(UV,f,wet,TIME);
		g+=ripple.xy;
		ALBEDO+=ripple.z*vec3(.73,.85,1.);
	}
	NORMAL=gbump(normalize(NORMAL),VERTEX,g,gx,gy);
	EMISSION=a*vec3(1.,.62,.32)*.13*lamp_night;
}
