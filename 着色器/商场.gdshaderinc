// 商场的公共部分：大厅、中庭、扶梯、各层主力店。铺子里头仍用 沿街室内。
// 顶点色是 Shaper 存入的 sRGB，alpha 是材质编号。into 把世界坐标换成商场坐标（正门是原点，-Z 朝里），市区挪原点时由 商场内景.gd 重给。
// 屋里没有真的灯：顶灯、铺子透出来的光、中庭采光顶下来的天光都在这里现算，写进 IRRADIANCE。
uniform mat4 into=mat4(1.);
uniform vec4 wells[3];                 // 挑空：x0 z0 x1 z1。没有的给零
uniform vec2 rink=vec2(-28.2,-47.2);   // 主力店从哪儿到哪儿
global uniform vec3 day_horizon;
global uniform vec3 day_zenith;
global uniform vec4 weather_sky;
uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 pos;       // 商场坐标
varying vec3 own;       // 自己的坐标，木纹、布纹跟着东西走
varying vec3 normal;
varying vec3 eye;
varying flat float kind;
const float H=5.2;
const float FRONT=-8.25;
const float BACK=-28.;
#ifdef LIVE
void stir(vec4 how,inout vec3 p,inout vec3 n){
	int mode=int(floor(how.w/100.+.001));
	float k=how.w-float(mode)*100.;
	vec3 q=p-how.xyz;
	if(mode==10){          // 扶梯踏步：顺着坡一格一格往前挪，两头放平钻进梳齿板底下。k=1 往上，2 往下
		float go=fract(TIME*1.65)*(k<1.5?1.:-1.);
		float i=how.y/.1625+go;
		p=vec3(p.x,clamp(i*.1625,-.02,H)+q.y,-i*.325+q.z);
		p.z=clamp(p.z,-10.75,.35);
		return;
	}
	float a=0.;
	vec3 axis=vec3(0.,1.,0.);
	if(mode==1) a=mod(TIME*k*.01,6.2831853);
	else if(mode==2){ a=sin(TIME*.9+how.x*1.7+how.z)*k*.002; axis=vec3(0.,0.,1.); }
	else if(mode==8){      // 垂着的布
		float drop=max(-q.y,0.);
		p.x+=k*.001*drop*sin(TIME*.9+p.z*1.6+drop*.7);
		p.z+=k*.0014*drop*sin(TIME*.7+p.x*1.7+drop*.4);
		return;
	}
	float c=cos(a),s=sin(a);
	mat3 m=axis.y>.5?mat3(vec3(c,0.,-s),vec3(0.,1.,0.),vec3(s,0.,c)):mat3(vec3(c,s,0.),vec3(-s,c,0.),vec3(0.,0.,1.));
	p=how.xyz+m*q;
	n=m*n;
}
#endif
void vertex(){
#ifdef LIVE
	stir(CUSTOM0,VERTEX,NORMAL);
#endif
	mat4 m=into*MODEL_MATRIX;
	own=VERTEX;
	pos=(m*vec4(VERTEX,1.)).xyz;
	normal=mat3(m)*NORMAL;
	kind=floor(COLOR.a*255.+.5);
	eye=(into*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
float rnd(vec2 p){ return fract(sin(dot(mod(p,vec2(917.)),vec2(12.9898,78.233)))*43758.5453); }
float soft(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y);
}
float seam(vec2 uv,vec2 size,float w){
	vec2 d=(.5-abs(fract(uv/size)-.5))*size;
	vec2 px=max(fwidth(uv),vec2(.0004));
	vec2 s=smoothstep(vec2(w),vec2(w)+px,d);
	return mix(1.,min(s.x,s.y),clamp(1.5-max(px.x,px.y)/(w*6.),0.,1.));
}
float wood(vec2 q,float px){
	float bend=soft(q*vec2(9.,1.7))*2.6+soft(q*vec2(2.,.6))*5.;
	return 1.+(.075*sin(q.x*95.+bend*4.)+.10*(soft(q*vec2(26.,2.2))-.5))*clamp(1.4-px*45.,0.,1.);
}
vec3 outside(){
	vec3 sky=min(day_horizon*.6+day_zenith*.4,vec3(1.4));
	return mix(vec3(dot(sky,vec3(.3,.55,.15))),sky,.45);
}
// 离挑空多近：里头是 1，往外渐渐没有
float under_sky(vec2 q){
	float a=0.;
	for(int i=0;i<3;i++){
		if(wells[i].z<=wells[i].x) continue;
		vec2 c=(wells[i].xy+wells[i].zw)*.5,h=(wells[i].zw-wells[i].xy)*.5;
		a=max(a,exp(-length(max(abs(q-c)-h,0.))*.40));
	}
	return a;
}
// 顶上三米一盏筒灯，离灯心多远
vec2 lamps(vec2 q){ return vec2(mod(q.x,3.)-1.5,mod(q.y+1.6,3.)-1.5); }
// 主力店各有各的灯：0 冰场，1 电玩城，2 儿童乐园，3 影城
float venue(vec3 p){ return smoothstep(0.,.8,rink.x-p.z)*step(abs(p.x),18.3); }
vec3 mood(vec3 p,vec3 n,float storey){
	float up=n.y*.5+.5;
	if(storey<.5) return mix(vec3(.36,.43,.51),vec3(.54,.62,.69),up)+vec3(.10,.16,.24)*sin(p.x*.35+TIME*.3)*.35;
	if(storey<1.5){
		float a=.5+.5*sin(p.x*.42+TIME*.55),b=.5+.5*sin(p.z*.5-TIME*.42+2.);
		return mix(vec3(.24,.20,.34),vec3(.34,.29,.44),up)+vec3(.46,.08,.34)*a*a*.55+vec3(.05,.26,.52)*b*b*.60;
	}
	if(storey<2.5) return mix(vec3(.46,.42,.36),vec3(.74,.70,.62),up);
	float hall=smoothstep(4.2,5.2,rink.x-p.z);        // 前头是大厅，后头是放映厅，银幕在 +X 那头
	vec3 foyer=mix(vec3(.66,.52,.40),vec3(.95,.76,.58),up);
	vec3 beam=mix(vec3(.30,.36,.46),vec3(.50,.40,.30),.5+.5*sin(TIME*.31))*(.8+.2*sin(TIME*1.7));
	vec3 dark=mix(vec3(.13,.125,.145),vec3(.19,.17,.17),up)+beam*max(n.x,0.)*.80*exp(-(17.-p.x)*.04)+beam*.34*exp(-(17.-p.x)*.07);
	return mix(foyer,dark,hall);
}
// 从 p 往 d 看过去映出来的颜色：顶上的筒灯、灯带、采光顶，两边亮着的铺面
vec3 look(vec3 p,vec3 d,float blur){
	float storey=clamp(floor(p.y/H),0.,3.);
	float up=(storey+1.)*H-.26-p.y;
	d+=vec3(1e-5);
	float t=d.y>0.?up/d.y:1e4;
	float wall=((d.z>0.?FRONT:BACK)-p.z)/d.z;
	bool hall=p.z<FRONT+.1&&p.z>BACK-.1;
	if(hall&&wall>0.&&wall<t){
		vec3 q=p+d*wall;
		float y=q.y-storey*H;
		float bay=floor(q.x/4.98);
		vec3 shop=mix(vec3(.80,.62,.42),vec3(.62,.66,.68),rnd(vec2(bay,storey)));
		float open=smoothstep(2.5+blur,2.2-blur,y)*(1.-.45*smoothstep(.40,.50,abs(fract(q.x/4.98)-.5)));
		float sign=smoothstep(.55,.30,abs(y-3.5));
		return mix(vec3(.24,.22,.21),shop,open*.85)+vec3(.65,.56,.42)*sign*.45*step(.0,y);
	}
	vec3 q=p+d*min(t,60.);
	float open=0.;
	if(d.y>0.){
		for(int i=0;i<3;i++) if(wells[i].z>wells[i].x){ vec2 e=min(q.xz-wells[i].xy,wells[i].zw-q.xz); open=max(open,smoothstep(-.8,1.6,min(e.x,e.y))); }
	}
	vec2 g=lamps(q.xz);
	float on=smoothstep(.20+blur*1.6,.13-blur*.1,length(g))/(1.+blur*7.);
	float strip=smoothstep(.12+blur*1.2,.02,min(abs(q.z-FRONT+.95),abs(q.z-BACK-.95)));
	return mix(vec3(.50,.48,.45),outside()*.62+vec3(.16),open*.8)+(1.-open)*(vec3(1.8,1.6,1.25)*on+vec3(1.2,1.02,.75)*strip*.6/(1.+blur*3.));
}
void fragment(){
	vec3 c=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 n=normalize(normal);
	vec3 v=normalize(eye-pos);
	bool print=kind==60.||kind==61.;
	float glow=1.-step(.5,abs(kind-11.));
	if(print) c*=texture(sheet,UV).rgb;
	if(kind==61.) glow=.45;
	float shade=1.;
	if(UV2.x>0.&&!print){      // 方块的棱画成倒过角的，见 沿街室内.gdshaderinc
		vec2 edge=UV2-abs(UV);
		float r=min(.012,min(UV2.x,UV2.y)*.34);
		float px=max(fwidth(UV.x),fwidth(UV.y));
		float seen=clamp(1.6-px/(r*1.6),0.,1.);
		vec3 dx=dFdx(pos),dy=dFdy(pos);
		vec2 ux=dFdx(UV),uy=dFdy(UV);
		float det=ux.x*uy.y-ux.y*uy.x;
		if(seen>0.&&abs(det)>1e-14){
			vec3 a=normalize((dx*uy.y-dy*ux.y)/det),b=normalize((dy*ux.x-dx*uy.x)/det);
			vec2 k=smoothstep(vec2(r),vec2(0.),edge)*sign(UV)*seen;
			n=normalize(n+(a*k.x+b*k.y)*.95);
			shade*=1.+.12*max(abs(k.x),abs(k.y));
		}
	}
	vec2 wall=abs(n.x)>abs(n.z)?pos.zy:pos.xy;
	float storey=clamp(floor((pos.y+.02)/H),0.,3.);
	float h=pos.y-storey*H;
	float gloss=.03,blur=.5;
	float px=length(fwidth(pos.xz));
	float hub=venue(pos);
	if(kind==66.){             // 大理石地面：一米二见方，斜着走的纹，一块一个深浅
		vec2 i=floor(pos.xz/1.2);
		vec2 q=pos.xz+vec2(rnd(i),rnd(i+7.))*9.;
		float w=soft(q*1.3)*1.7+soft(q*4.)*.5+soft(q*13.)*.16;
		float vein=pow(1.-abs(sin((q.x+q.y*.55)*1.5+w*3.)),9.)*clamp(1.5-px*9.,0.,1.);
		c=mix(c,c*vec3(.60,.55,.49),vein*.55);
		shade*=.94+.07*rnd(i+3.)+.05*(w-1.);
		shade*=.80+.20*seam(pos.xz,vec2(1.2),.0018);
		gloss=.30; blur=.05;
	} else if(kind==42.){      // 水磨石
		vec2 q=pos.xz*30.;
		vec2 i=floor(q);
		float a=rnd(i),s=smoothstep(.34,.24,length(fract(q)-.5+vec2(rnd(i+3.)-.5,rnd(i+8.)-.5)*.4));
		c=mix(c,mix(vec3(.75,.70,.60),vec3(.24,.27,.27),step(.5,a)),s*step(.35,a)*.6*clamp(1.5-px*50.,0.,1.));
		shade*=.95+.08*soft(pos.xz*2.);
		gloss=.24; blur=.08;
	} else if(kind==28.){      // 石材墙面、柱子
		float w=soft(wall*2.)+soft(wall*7.)*.4;
		shade*=.93+.08*w;
		if(abs(n.y)<.5) shade*=.86+.14*seam(wall,vec2(1.2,.8),.003);
		gloss=.10; blur=.25;
	} else if(kind==5.){       // 木头，纹路顺着长边
		vec2 q=UV2.x>0.?(UV2.x>UV2.y?UV.yx:UV):(abs(n.y)>.5?own.xz:(abs(n.x)>abs(n.z)?own.zy:own.xy).yx);
		q+=floor(own.zx*.7)*.37;
		shade*=wood(q,length(fwidth(q)));
		gloss=.07; blur=.35;
	} else if(kind==44.){      // 竖木格栅
		float x=abs(fract(wall.x/.16)-.5)*2.;
		shade*=mix(.72,1.06-.75*smoothstep(.62,.74,x),clamp(1.5-fwidth(wall.x)*9.,0.,1.));
		shade*=wood(vec2(wall.x+floor(wall.x/.16)*3.7,wall.y),fwidth(wall.x));
	} else if(kind==7.){ gloss=.40; blur=.30; shade*=.88; }
	else if(kind==29.){ gloss=.72; blur=.06; shade*=.6; }
	else if(kind==21.){ gloss=.10; blur=.10; }
	else if(kind==14.||kind==46.){
		vec2 q=n.y>.5?pos.xz:wall;
		shade*=.90+.16*soft(q*60.)*clamp(1.4-length(fwidth(q))*40.,0.,1.);
		gloss=0.;
	} else if(kind==70.){      // 冰面：冰刀划出来的白道，底下发蓝
		float scratch=0.;
		for(int i=0;i<4;i++){
			float a=float(i)*.8+.35;
			vec2 q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*pos.xz+soft(pos.xz*.35+float(i)*9.)*1.6;
			scratch+=smoothstep(.985,1.,sin(q.x*9.+soft(q*.7)*7.))*step(.45,soft(q*vec2(.6,1.4)+3.));
		}
		c=mix(c,vec3(.93,.97,1.),min(scratch,1.)*.55*clamp(1.5-px*18.,0.,1.));
		shade*=.94+.10*soft(pos.xz*.8);
		gloss=.36; blur=.10;
	} else if(kind==71.){      // 电玩城的地毯：深底上发亮的圈和折线
		vec2 g=pos.xz/1.6;
		vec2 i=floor(g),f=fract(g)-.5;
		float a=rnd(i);
		float ring=smoothstep(.035,.0,abs(length(f+vec2(a-.5,rnd(i+5.)-.5)*.3)-.22));
		vec3 ink=a<.33?vec3(.95,.20,.55):(a<.66?vec3(.15,.65,.95):vec3(.95,.75,.20));
		c=mix(c,ink,ring*.8);
		glow=max(glow,ring*.10);
		gloss=0.;
	} else if(kind==72.){      // 采光顶的玻璃：白天是天，夜里是暗的
		c=outside()*1.15+vec3(.05,.055,.07);
		glow=.50;
	} else if(kind==73.){      // 跑马灯
		float on=step(.5,fract(dot(own,vec3(1.,1.,1.))*1.6-TIME*1.3));
		glow=mix(.12,1.,on);
	} else if(print) gloss=.03;
	if(n.y<-.9&&kind==0.&&h>4.&&hub<.5){     // 天花：一盏盏筒灯，四周一圈亮环，隔几米一道凹缝
		float r=length(lamps(pos.xz));
		float e=fwidth(pos.x)+fwidth(pos.z);
		glow=max(glow,smoothstep(.13+e,.11,r));
		c=mix(c,vec3(1.,.93,.80),smoothstep(.13+e,.11,r));
		shade*=1.-.35*smoothstep(.03+e,.0,abs(r-.165));
		shade*=.82+.18*seam(pos.xz+.1,vec2(6.),.02);
	}
	// 灯光
	float sky=under_sky(pos.xz)*mix(.55,1.,storey/3.);
	vec3 day=outside();
	vec3 warm=vec3(1.20,1.02,.78);
	vec2 g=lamps(pos.xz);
	float pool=exp(-dot(g,g)*.95);
	vec3 light=mix(vec3(.31,.29,.27),vec3(.45,.43,.40),n.y*.5+.5);
	light+=vec3(.05*n.x+.04*n.z)+vec3(.17,.16,.14)*max(-n.y,0.);
	light+=warm*pool*(max(n.y,0.)*.34+.10*(1.-abs(n.y))*smoothstep(.2,4.,h))*(1.-sky*.6);
	light+=day*sky*(.12+.34*max(n.y,0.)+.10*(1.-abs(n.y)));
	if(pos.z<FRONT+.4&&pos.z>BACK-.4){       // 铺子里的光洒到过道上
		float d=min(FRONT-pos.z,pos.z-BACK);
		light+=warm*.34*exp(-max(d,0.)*.65)*(max(n.y,0.)+.30*(1.-abs(n.y))*smoothstep(3.,.3,h));
	}
	if(n.y>.9&&storey<.5&&sky>.75){          // 日头从采光顶照下来，窗格的影子落在一楼，随时辰慢慢挪
		float hour=weather_sky.w;
		float high=smoothstep(7.5,10.,hour)*smoothstep(18.,15.,hour);
		vec2 q=pos.xz+vec2((hour-12.5)*1.4,2.);
		vec2 bar=abs(fract(q/2.)-.5);
		float lit=smoothstep(.47,.42,max(bar.x,bar.y));
		light+=vec3(1.,.90,.70)*lit*high*.55*smoothstep(.93,1.,under_sky(pos.xz))*dot(day,vec3(.33));
	}
	light=mix(light,mood(pos,n,storey),hub);
	if(hub<.5) light*=.80+.20*smoothstep(0.,.45,h+max(n.y,0.)*2.);
	light/=1.+max(light-.80,vec3(0.))*.55;
	float rim=pow(1.-clamp(dot(n,v),0.,1.),5.);
	vec3 r=reflect(-v,n);
	vec3 seen=look(pos+n*.02,r,blur);
	if(hub>.5) seen=mood(pos,r,storey)*(storey<.5?1.5:1.1)+(storey<.5?vec3(.35)*smoothstep(.8,1.,sin(r.x*9.+pos.x)):vec3(0.));
	float amount=clamp(gloss*(.50+3.0*rim),0.,.80);
	if(kind==7.||kind==29.) seen*=mix(vec3(1.),c*1.4,.6);
	ALBEDO=c*.28*(1.-amount);
	IRRADIANCE=vec4(light*shade/.28*(1.-glow),1.);
	EMISSION=seen*amount*.75+c*glow*2.;
	SPECULAR=.1;
	ROUGHNESS=.6;
}
