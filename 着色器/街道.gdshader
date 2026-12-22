shader_type spatial;
global uniform vec4 climate;
// UV2.x 小于 0 是路口的铺面：只有沥青，不画线。
// 市区和旷野里的路。UV=(离路中心多远, 沿路走了多远)，UV2=(半宽, 1 单行 0 双向)，顶点色 r=有没有路灯，g=1 是桥的侧面
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float lamp_night;
varying float ground;
void vertex(){ground=VERTEX.y;}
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
	a=mix(a,vec3(.096,.083,.069),closeup*(1.-smoothstep(.16,.83,verge))*(.3+.6*m.y));
	float dash=mix(step(fract(l/9.),.45),.45,clamp(fl*.3-.2,0.,1.));
	float edge=step(hw-.45,abs(x))*step(abs(x),hw-.28),inner=step(.5,q)*step(q,half_n-.5);
	edge=max(edge,cycle>0.?1.-smoothstep(.075,.075+f,abs(from-room)):0.);
	float mark=max(smoothstep(.09+f,.06,d)*dash*inner,edge)*(1.-far)*(hw>3.9&&!plate?1.:0.);
	a=mix(a,vec3(.50),mark*.8);
	if(UV2.y<.5&&hw>3.9&&!plate)a=mix(a,vec3(.50,.32,.05),smoothstep(.12+f,.10,abs(abs(x)-.16))*(1.-far)*.85);
	a=mix(a,vec3(.16,.155,.145),smoothstep(hw-.22,hw-.16,abs(x)));
	if(verge<.7 && hw>3.9 && COLOR.r>.5){
		vec2 grate=abs(vec2(verge-.43,mod(l+7.,26.)-13.));
		float frame=(1.-smoothstep(.205,.205+f,grate.x))*(1.-smoothstep(.39,.39+fl,grate.y));
		float slots=step(grate.x,.16)*step(grate.y,.34)*step(.48,fract(l*13.))*closeup;
		a=mix(a,mix(vec3(.092,.087,.079),vec3(.009),slots),frame*closeup);
	}
	if(COLOR.g>.5)a=vec3(.24,.235,.225)*(.7+.5*n.x);
	// 路灯照在地上一团一团的光
	float s=x>0.?0.:.5,z=(fract(l/40.+s)-.5)*40.;vec2 e=vec2((hw-1.5-abs(x))/7.5,z/14.);
	float pool=mix(exp(-dot(e,e)),.42,clamp(fl*.06-.15,0.,1.));
	if(plate)pool=.16;
	EMISSION=(a+.015)*vec3(1.,.60,.28)*(.12+1.25*pool)*COLOR.r*lamp_night;
	float basin=.84*n.x+.16*m.y+.065*smoothstep(.45,.9,(plate?.3:abs(x)/hw));
	float wet=climate.y*(.13+.87*smoothstep(.53,.61,basin));
	float ice=climate.w*smoothstep(.48,.62,m.x);
	float snow=climate.w*smoothstep(.35,.74,n.y*.45+.18*m.x+.38*(plate?.3:abs(x)/hw));
	a=mix(a,a*.52+vec3(.009,.014,.023),wet);
	a=mix(a,vec3(.24,.315,.38),ice*.65);
	snow*=1.-.64*(1.-smoothstep(.08,.34,track))*(1.-far)*COLOR.r;
	ALBEDO=mix(a,vec3(.67,.74,.81),snow);
	ROUGHNESS=mix(.88,.06,max(wet,ice)*(1.-snow));SPECULAR=.25+.45*max(wet,ice);}
