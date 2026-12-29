shader_type spatial;
global uniform vec4 climate;
global uniform vec4 weather_sky;
// UV2.x 小于 0 是路口的铺面：只有沥青，不画线。
// 市区和旷野里的路。UV=(离路中心多远, 沿路走了多远)，UV2=(半宽, 1 单行 0 双向)，顶点色 r=有没有路灯，g=1 是桥的侧面
#include "res://着色器/地面.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float lamp_night;
global uniform vec4 blackout;  // 停电的一圈：x、z（市区坐标）、半径、黑了几成，见 供电所.gd
global uniform float town_light;
global uniform float lamp_real;  // 1 近处有真的路灯（脚本/街灯.gd），这里只画远处的
varying float ground;
varying vec2 town;
void vertex(){ground=VERTEX.y;town=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-detail_origin.xz;}
void fragment(){
	bool plate=UV2.x<0.;
	float x=UV.x,l=UV.y,hw=plate?1e3:UV2.x,f=fwidth(x)+1e-4,fl=fwidth(l)+1e-4;
	vec4 n=texture(noise_tex,vec2(x,l)*.019),m=texture(noise_tex,vec2(x,l)*.13);
	vec3 a=vec3(.052,.052,.055)*(.75+.35*n.x+.25*m.y);
	float far=clamp(f*3.-.4,0.,1.);
	// 车道线、边线；双向的路中间画黄线。平地上够宽的路，最右边留一条自行车道，算法和 脚本/路口.gd 的 lanes 一样
	float whole=UV2.y>.5?hw*2.:hw,cycle=ground<.6&&whole>=(UV2.y>.5?8.5:5.6)&&!plate?2.4:0.,room=whole-cycle;
	float from=UV2.y>.5?x+hw:abs(x),half_n=max(1.,floor(room/3.1)),w=room/half_n;
	bool riding=from>room;
	float q=riding?half_n:from/w,d=riding?w*.5:abs(q-floor(q+.5))*w;
	// 每条车道两条磨亮的轮迹，路缘积灰和分段排水篦子。
	float track=abs(d-w*.5+.82);
	float closeup=1.-smoothstep(.045,.32,max(f,fl));
	if(!plate)a*=1.-.22*(1.-smoothstep(.07,.29,track))*closeup*(.5+m.x);
	float verge=hw-abs(x);
	// 近处的石子、裂缝，挖开重补过的方块
	vec2 p=vec2(x,l),gx=dFdx(p),gy=dFdy(p),g=vec2(0.);float px=max(length(gx),length(gy))+1e-4,rough=.88;
	bool side=COLOR.g>.5;
	if(!side){
		float age=.55+.45*smoothstep(.35,.6,n.z);
		if(!plate){vec2 q=vec2(x/3.4+.5,l/17.),i=floor(q),h=ghash(i),c=(q-i-.5)*vec2(3.4,17.),half_s=vec2(.45+.9*h.y,.6+3.8*fract(h.x*9.7));
			c.y-=(fract(h.y*7.3)-.5)*7.;vec2 b=half_s-abs(c);float inside=min(b.x,b.y),on=step(.80,h.x)*step(abs(x)+.3,hw);
			float in_patch=on*smoothstep(-px,px,inside);a=mix(a,a*(.62+.5*h.y),in_patch*(1.-far*.6));age*=1.-in_patch*.9;
			float seam=on*smoothstep(.035+px,.02,abs(inside))*dfade(px,.12);
			gasphalt(p,px,age,a,g,rough);a=mix(a,vec3(.018,.018,.020),seam*.75);rough=mix(rough,.55,seam);
			// 车道当中滴的机油
			float oil=smoothstep(.62,.78,m.z*.6+n.w*.4+.25*texture(detail_noise,p*.05).x-.1)*smoothstep(.55,.1,abs(d-w*.5));
			a*=1.-.38*oil*closeup;rough-=.18*oil+.10*(1.-smoothstep(.07,.29,track));}
		else gasphalt(p,px,age,a,g,rough);
	}
	a=mix(a,vec3(.096,.083,.069),closeup*(1.-smoothstep(.16,.83,verge))*(.3+.6*m.y));
	float dash=mix(step(fract(l/9.),.45),.45,clamp(fl*.3-.2,0.,1.));
	float edge=step(hw-.45,abs(x))*step(abs(x),hw-.28),inner=step(.5,q)*step(q,half_n-.5);
	edge=max(edge,cycle>0.?1.-smoothstep(.075,.075+f,abs(from-room)):0.);
	float mark=max(smoothstep(.09+f,.06,d)*dash*inner,edge)*(1.-far)*(hw>3.9&&!plate?1.:0.);
	// 标线被车轮磨花，露出底下的石子
	vec4 chip=texture(detail_noise,p*.29+.11),chip2=texture(detail_noise,p*.047+.5);
	float worn=mix(.90,1.,chip2.x)*(1.-.85*smoothstep(.60,.80,chip.x*.42+chip2.y*.40+m.x*.22)*dfade(px,.2));
	mark*=worn;
	a=mix(a,vec3(.50),mark*.8);g*=1.-.55*mark;rough=mix(rough,.68,mark);
	if(UV2.y<.5&&hw>3.9&&!plate)a=mix(a,vec3(.50,.32,.05),smoothstep(.12+f,.10,abs(abs(x)-.16))*(1.-far)*.85*worn);
	// 路边一条水泥平石，两米一块，挨着它积沙土和碎叶
	float gutter=plate?0.:smoothstep(hw-.22,hw-.16,abs(x));
	vec3 stone=vec3(.16,.155,.145)*(.74+.3*m.x+.24*chip.y)*(1.-.6*gline(abs(fract(l*.5)-.5)*2.,.008,fl));
	a=mix(a,stone,gutter);g=mix(g,(chip.zw-.5)*.12,gutter);
	float litter=smoothstep(.50,.0,verge-.16)*closeup*(plate?0.:1.);
	a=mix(a,mix(vec3(.155,.125,.088),vec3(.20,.105,.030),climate.z)*(.55+.7*chip.w),litter*smoothstep(.40,.72,chip.z*.45+chip2.w*.55)*.75);
	if(verge<.7 && hw>3.9 && COLOR.r>.5){
		vec2 grate=abs(vec2(verge-.43,mod(l+7.,26.)-13.));
		float frame=(1.-smoothstep(.205,.205+f,grate.x))*(1.-smoothstep(.39,.39+fl,grate.y));
		float slots=step(grate.x,.16)*step(grate.y,.34)*dstripe(l*13.,.48,fl*13.)*closeup;
		a=mix(a,mix(vec3(.092,.087,.079),vec3(.009),slots),frame*closeup);
	}
	if(COLOR.g>.5)a=vec3(.24,.235,.225)*(.7+.5*n.x);
	// 路灯照在地上一团一团的光
	float s=x>0.?0.:.5,z=(fract(l/40.+s)-.5)*40.;vec2 e=vec2((hw-1.5-abs(x))/7.5,z/14.);
	float pool=mix(exp(-dot(e,e)),.42,clamp(fl*.06-.15,0.,1.));
	if(plate)pool=.45;  // 路口铺面上没有灯杆，靠四周的灯一起照
	EMISSION=(a+.012)*vec3(1.,.66,.36)*(.10+1.15*pool*(plate?1.:mix(1.,mix(.32,1.,smoothstep(45.,80.,length(VERTEX))),lamp_real)))*COLOR.r*lamp_night*(1.-blackout.w*step(distance(town,blackout.xy),blackout.z));
	AO=mix(1.,plate?.88:mix(.62,.88,smoothstep(0.,.55,verge)),town_light);  // 路牙根下照不到多少天光
	float drift=texture(noise_tex,p*.0047).z;
	float basin=.65*drift+.28*n.x+.07*m.y+.065*smoothstep(.45,.9,(plate?.3:abs(x)/hw));
	float wet=climate.y*(.13+.87*smoothstep(.53,.61,basin));
	float ice=climate.w*smoothstep(.48,.62,m.x);
	float snow=climate.w*smoothstep(.29,.67,drift*.39+n.y*.20+.08*m.x+.33*(plate?.42:abs(x)/hw));
	a=mix(a,a*.52+vec3(.009,.014,.023),wet);
	a=mix(a,vec3(.24,.315,.38),ice*.65);
	snow*=1.-.64*(1.-smoothstep(.08,.34,track))*(1.-far)*COLOR.r;
	ALBEDO=mix(a,vec3(.67,.74,.81),snow);
	ROUGHNESS=mix(rough,.06,max(wet,ice)*(1.-snow));SPECULAR=.25+.45*max(wet,ice);
	g*=(1.-max(wet,ice)*.85)*(1.-snow*.7);
	if(weather_sky.y>0. && wet>.15 && px<.065 && COLOR.g<.5){
		vec3 ripple=rain_ring(p,px,wet, TIME);
		g+=ripple.xy;
		ALBEDO+=ripple.z*vec3(.73,.85,1.);
	}
	NORMAL=gbump(normalize(NORMAL),VERTEX,g,gx,gy);}
