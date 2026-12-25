shader_type spatial;
render_mode unshaded,cull_disabled;
// 商场里的大屏：show=0 轮着放的广告底图（字另有 Label3D 写），1 影城的片子，2 街机画面。全是现算的，不用视频
uniform int show=0;
uniform float seed=0.;
uniform float ratio=1.78;
uniform float power=1.;
float rnd(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
float soft(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y); }
float hill(float x,float k){ return .5*sin(x*1.7+k*4.)+.3*sin(x*3.9+k*7.)+.2*soft(vec2(x*5.,k)); }
vec3 advert(vec2 p,float t){
	float id=mod(floor(t/7.)+seed,4.),u=fract(t/7.);
	vec3 a=id<1.?vec3(.55,.10,.16):id<2.?vec3(.05,.24,.30):id<3.?vec3(.62,.38,.10):vec3(.20,.14,.36);
	vec3 b=id<1.?vec3(.95,.45,.30):id<2.?vec3(.25,.65,.55):id<3.?vec3(.98,.80,.40):vec3(.70,.42,.72);
	vec3 c=mix(a,b,smoothstep(0.,1.,p.y+.25*sin(p.x*2.+t*.5)));
	for(int i=0;i<5;i++){      // 飘着的圆和彩带
		float f=float(i);
		vec2 o=vec2(fract(f*.37+t*.03*(1.+f*.3))*(ratio+.6)-.3,.5+.35*sin(t*.4+f*2.1));
		float r=.09+.05*rnd(vec2(f,id));
		c=mix(c,mix(b,vec3(1.),.35),smoothstep(r,r-.01,length(p-o))*.35);
	}
	c+=.18*smoothstep(.02,.0,abs(p.y-.18-.06*sin(p.x*4.+t)))*vec3(1.,.9,.7);
	return c*smoothstep(0.,.06,u)*smoothstep(1.,.94,u);
}
vec3 film(vec2 p,float t){
	float shot=mod(floor(t/11.),4.),u=fract(t/11.);
	vec3 c;
	if(shot<1.){               // 草原日落，一匹马跑过去
		c=mix(vec3(.98,.55,.25),vec3(.22,.20,.42),smoothstep(.3,1.,p.y));
		vec2 sun=vec2(ratio*.62,.44-u*.06);
		c+=vec3(1.,.7,.35)*exp(-length(p-sun)*6.)+step(length(p-sun),.07)*vec3(.6,.4,.2);
		for(int i=0;i<3;i++){ float f=float(i); float y=.36-f*.10+.06*hill(p.x*(1.+f*.5)+t*.05*(f+1.),f); c=mix(c,vec3(.22,.14,.16)*(1.-f*.30),smoothstep(y+.004,y,p.y)); }
		vec2 q=(p-vec2(u*(ratio+.5)-.25,.20+.012*abs(sin(t*7.))))*vec2(1.,1.);
		float body=min(length(q*vec2(1.,2.1))-.055,length((q-vec2(.065,.04))*vec2(1.6,1.))-.032);
		body=min(body,length((q-vec2(.092,.062))*vec2(1.,1.9))-.024);
		for(int i=0;i<4;i++){ float x=-.035+float(i)*.024,s=sin(t*14.+float(i)*1.7)*.02; body=min(body,max(abs(q.x-x-s*(-q.y*14.))-.005,max(q.y,-.075-q.y))); }
		c=mix(c,vec3(.05,.03,.04),smoothstep(.004,.0,body));
	} else if(shot<2.){        // 夜里的星河，一颗流星
		c=mix(vec3(.02,.03,.09),vec3(.08,.05,.16),p.y);
		float band=exp(-pow((p.y-.55-.25*(p.x/ratio-.5))*5.,2.));
		c+=band*(.20+.35*soft(p*9.))*vec3(.55,.60,.95);
		vec2 g=p*46.; float s=rnd(floor(g)); c+=step(.965,s)*smoothstep(.45,.0,length(fract(g)-.5))*(.6+.4*sin(t*3.+s*90.));
		vec2 m=p-vec2(ratio*(1.1-u*1.6),1.05-u*.9); c+=vec3(1.)*exp(-abs(m.x*.55-m.y)*130.)*smoothstep(.0,.03,m.x)*smoothstep(.35,.0,m.x);
		c=mix(c,vec3(.01,.01,.02),smoothstep(.0,.004,.14+.05*hill(p.x*1.4,2.)-p.y));
	} else if(shot<3.){        // 城市夜行，街灯一盏盏往后退
		c=mix(vec3(.10,.08,.18),vec3(.03,.04,.10),p.y);
		vec2 q=p-vec2(ratio*.5,.46);
		for(int i=0;i<9;i++){ float z=fract(float(i)/9.+t*.12); vec2 o=vec2(.95,.42)*z*z*1.5; for(float k=-1.;k<2.;k+=2.) c+=vec3(1.,.72,.36)*.010*z/(length(q-vec2(o.x*k,o.y))+.012)*z; }
		float w=rnd(floor(vec2(p.x*22.,p.y*26.))); c+=step(.62,w)*step(.46+.25*rnd(vec2(floor(p.x*7.),3.)),1.-p.y+.30)*step(.46,p.y)*vec3(.40,.32,.18)*step(p.y,.52+.3*rnd(vec2(floor(p.x*7.),1.)));
		c=mix(c,vec3(.045,.045,.06),step(p.y,.46)*.7);
		c+=step(abs(q.x)*4.,-q.y*.25)*step(.5,fract(1./max(-q.y,.02)*.4+t*2.))*vec3(.6,.55,.4)*step(q.y,-.02);
	} else {                   // 落雪的山
		c=mix(vec3(.62,.72,.84),vec3(.30,.44,.66),p.y);
		for(int i=0;i<3;i++){ float f=float(i); float y=.68-f*.18+.13*hill(p.x*(.9+f*.3)+f+u*.25,f+3.); c=mix(c,mix(vec3(.86,.90,.96),vec3(.34,.42,.54),smoothstep(y-.02,y-.2,p.y))*(1.-f*.12),smoothstep(y+.004,y,p.y)); }
		for(int i=0;i<3;i++){ vec2 g=vec2(p.x+sin(t*.4+p.y*3.)*.05,p.y+t*(.05+.03*float(i)))*(12.+7.*float(i)); vec2 o=vec2(rnd(floor(g)),rnd(floor(g)+5.))*.6+.2; c+=smoothstep(.10,.02,length(fract(g)-o))*.55; }
	}
	float bar=step(.08,p.y)*step(p.y,.92);
	return c*bar*smoothstep(0.,.05,u)*smoothstep(1.,.95,u);
}
vec3 arcade(vec2 p,float t){
	t+=seed*13.;
	vec2 g=floor(p*vec2(26.,26.));
	vec3 c=vec3(.03,.03,.10);
	c+=step(.972,rnd(g+vec2(0.,floor(t*9.))))*.5;
	float x=floor((.5+.36*sin(t*1.3))*ratio*26.);
	c=mix(c,vec3(.2,.9,.8),step(abs(g.x-x),1.5)*step(abs(g.y-3.),.5+step(abs(g.x-x),.5)));
	for(int i=0;i<6;i++){ float f=float(i); vec2 o=vec2(mod(f*4.3+floor(t*2.)*.5,ratio*26.),21.-mod(f*2.+floor(t*1.5),17.)); c=mix(c,vec3(.98,.30+.1*f,.45),step(abs(g.x-o.x),1.)*step(abs(g.y-o.y),1.)); }
	c+=vec3(1.,.9,.3)*step(abs(g.x-x),.1)*step(fract((g.y-t*30.)/9.),.3)*step(4.,g.y);
	return c;
}
void fragment(){
	vec2 p=vec2(UV.x*ratio,1.-UV.y);
	vec3 c=show==1?film(p,TIME):(show==2?arcade(p,TIME):advert(p,TIME+seed*3.));
	c*=.96+.04*sin(UV.y*900.);
	ALBEDO=pow(max(c,vec3(0.)),vec3(1.5))*power*(show==1?1.7:1.);
}
