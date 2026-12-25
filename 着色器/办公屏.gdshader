shader_type spatial;
render_mode shadows_disabled;
// 写字楼里的屏：工位的显示器、会议室的电视、大堂的大屏。每块屏的 INSTANCE_CUSTOM：
// x 放的是什么：0 写代码 1 表格 2 看板 3 写文档 4 视频会议 5 收邮件 10 大堂的流彩 11 会议室的投影
// y 随机数，z 亮着几成（0 关了，.5 锁屏，1 有人在用），w 宽是高的几倍
global uniform float lamp_night;
varying flat vec4 q;
float rnd(vec2 p){vec3 k=fract(vec3(p.xyx)*.1031);k+=dot(k,k.yzx+33.33);return fract((k.x+k.y)*k.z);}
float box(vec2 p,vec2 a,vec2 b){vec2 e=fwidth(p)+1e-5,l=smoothstep(a-e,a+e,p),r=smoothstep(b+e,b-e,p);return l.x*l.y*r.x*r.y;}
// 一行一行的字，看着像字就行。w 是一行多高，len 是这行多长
float words(vec2 p,float w,float len,float s){
	float row=floor(p.y/w),y=fract(p.y/w),c=floor(p.x/(w*.55)),blur=clamp(fwidth(p.y)/w*1.6-.5,0.,1.);
	float ink=step(.22,rnd(vec2(c,row+s*91.)))*smoothstep(.12,.3,y)*smoothstep(.88,.7,y)*step(p.x,len)*step(0.,p.x);
	return mix(ink,.36*step(p.x,len)*step(0.,p.x),blur);}
vec3 code(vec2 p,float s,float t){
	vec3 c=vec3(.012,.015,.022);if(p.x<.16)return c*1.7+vec3(.10,.13,.17)*words(p*vec2(1.,1.)-vec2(.015,0.),.035,.05+.07*rnd(vec2(floor(p.y/.035),s)),s);
	float typed=floor(t*.35),w=.04,y=p.y+typed*w,row=floor(y/w),ind=floor(rnd(vec2(floor(row/3.),s))*4.)*.05;
	float last=floor((.86)/w)+typed;if(row>last)return c;
	float len=(.12+.55*rnd(vec2(row,s+4.)))*step(.16,rnd(vec2(row,s+8.)));if(row==last)len*=fract(t*.35);
	vec2 e=vec2(p.x-.2-ind,y);float k=rnd(vec2(floor(e.x/.09),row+s));
	vec3 ink=k<.3?vec3(.35,.62,1.):k<.55?vec3(.95,.62,.30):k<.75?vec3(.45,.85,.50):vec3(.72,.75,.80);
	c+=ink*words(e,w,len,s)*.75;
	if(row==last)c+=vec3(.8)*box(e,vec2(len,last*w),vec2(len+.006,last*w+w))*step(.5,fract(t*1.1));return c;}
vec3 sheet(vec2 p,float s,float t){
	vec3 c=vec3(.80,.82,.83);if(p.y<.1)return mix(vec3(.05,.30,.17),vec3(.7),words(p-vec2(.03,.03),.04,.3,s));
	vec2 g=vec2(.14,.05),id=floor(p/g),r=fract(p/g);float line=max(step(r.x,fwidth(p.x)/g.x*1.2),step(r.y,fwidth(p.y)/g.y*1.2));
	c=mix(c,vec3(.58),line*.6);if(id.y<3.||id.x<1.)c*=vec3(.86,.90,.88);
	c=mix(c,vec3(.10),words(vec2(r.x*g.x-.02,p.y),g.y,.04+.07*rnd(id+s),s+id.x)*step(.2,rnd(id+s*3.))*.8);
	vec2 at=vec2(1.+floor(rnd(vec2(floor(t*.4),s))*6.),4.+floor(rnd(vec2(floor(t*.4),s+2.))*13.));
	if(id==at){vec2 e=min(r,1.-r)*g;c=mix(c,vec3(.02,.35,.16),step(min(e.x,e.y),.005));}return c;}
vec3 board(vec2 p,float s,float t){
	vec3 c=vec3(.020,.030,.055);vec2 g=vec2(p.x*2.,p.y*2.);vec2 id=floor(g),r=fract(g);
	c+=vec3(.012,.020,.036)*box(r,vec2(.04,.05),vec2(.96,.95));float k=rnd(id+s);
	if(id.x+id.y*2.==0.||id.x+id.y*2.==3.){float n=floor(r.x*9.),v=.25+.5*rnd(vec2(n,s+id.y))+.08*sin(t*.7+n);
		c+=mix(vec3(.08,.45,.85),vec3(.05,.75,.62),k)*step(1.-v*.85,r.y+.08)*step(.2,fract(r.x*9.))*step(r.y,.9)*step(.06,r.x)*step(r.x,.94);}
	else if(id.x==1.){float y=.5+.18*sin(r.x*7.+t*.5+s*6.)+.08*sin(r.x*19.+t*.8);c+=vec3(1.,.62,.18)*(1.-smoothstep(.008,.03,abs(r.y-y)))+vec3(.35,.18,.04)*step(y,r.y)*step(r.y,.9)*step(.06,r.x)*step(r.x,.94);}
	else{vec2 e=(r-.5)*vec2(1.7,1.);float l=length(e),an=atan(e.y,e.x)/6.2832+.5;c+=(an<.35+.05*sin(t*.3)?vec3(.10,.55,.95):an<.7?vec3(.95,.55,.15):vec3(.15,.75,.5))*smoothstep(.36,.34,l)*smoothstep(.2,.22,l);}
	return c;}
vec3 paper(vec2 p,float s,float t){
	vec3 c=vec3(.33,.35,.38);if(p.y<.09)return vec3(.10,.24,.52)+.5*words(p-vec2(.03,.03),.035,.4,s);
	if(p.x>.2&&p.x<.8&&p.y>.13){c=vec3(.86);float up=floor(t*.12)*.045,y=p.y+up,row=floor(y/.045),lastrow=floor((.80+up)/.045);
		if(row<=lastrow)c=mix(c,vec3(.12),words(vec2(p.x-.26,y),.045,row==lastrow?.48*fract(t*.12):.3+.2*step(.25,rnd(vec2(row,s))),s)*.8);}
	return c;}
vec3 meet(vec2 p,float s,float t){
	vec3 c=vec3(.02);vec2 g=p*vec2(2.,2.),id=floor(g),r=fract(g)-.5;r.x*=1.6;float k=rnd(id+s);
	float talk=step(.5,rnd(vec2(floor(t*.25),s))*.0+float(floor(mod(t*.2+s*4.,4.))==id.x+id.y*2.));
	vec3 wall=mix(vec3(.20,.26,.32),vec3(.42,.34,.26),k)*(.8+.3*r.y);r+=.012*vec2(sin(t*1.3+k*9.),sin(t*2.1+k*5.)*(1.+talk));
	vec3 skin=vec3(.78,.55,.42),coat=mix(vec3(.10,.16,.30),vec3(.45,.14,.12),rnd(id+s+5.));
	wall=mix(wall,coat,smoothstep(.30,.28,length((r-vec2(0.,.52))*vec2(.9,1.))));wall=mix(wall,vec3(.03),smoothstep(.17,.16,length((r+vec2(0.,.06))*vec2(1.1,1.))));
	wall=mix(wall,skin,smoothstep(.13,.12,length((r-vec2(0.,.0))*vec2(1.15,.95))));
	vec2 e=.5-abs(fract(g)-.5);c=mix(c,wall,step(.02,min(e.x,e.y)));return mix(c,vec3(.15,.85,.40),talk*step(min(e.x,e.y),.035)*step(.015,min(e.x,e.y)));}
vec3 mail(vec2 p,float s,float t){
	vec3 c=vec3(.84,.85,.87);if(p.x<.1)return vec3(.06,.16,.36);if(p.x<.42){float row=floor(p.y/.11);float on=step(abs(row-floor(rnd(vec2(floor(t*.15),s))*7.)),.1);
		c=mix(c*.93,vec3(.55,.70,.92),on);return mix(c,vec3(.15),words(vec2(p.x-.13,p.y),.0367,.12+.13*rnd(vec2(floor(p.y/.0367),s)),s)*.75);}
	return mix(c,vec3(.16),words(p-vec2(.47,.1),.045,.2+.28*rnd(vec2(floor((p.y-.1)/.045),s+floor(t*.15))),s)*step(.1,p.y)*step(p.y,.8)*.75);}
vec3 lock(vec2 p,float s,float t){
	vec3 c=mix(vec3(.03,.07,.15),vec3(.16,.10,.20),p.y);float y=.62+.10*sin(p.x*5.+s*8.)+.05*sin(p.x*11.);c=mix(c,vec3(.02,.05,.08),smoothstep(y-.01,y+.01,p.y));
	return c+.5*box(p,vec2(.38,.30),vec2(.47,.40))+.5*box(p,vec2(.53,.30),vec2(.62,.40))+.5*step(length((p-vec2(.5,.35))*vec2(1.6,1.)),.012);}
vec3 flow(vec2 p,float s,float t){  // 大堂：深蓝底上慢慢流动的几层纱
	vec3 c=mix(vec3(.006,.016,.040),vec3(.02,.05,.09),p.y);float x=p.x*q.w;
	for(int i=0;i<6;i++){float n=float(i),y=.5+.20*sin(x*.8+t*.16+n*.55)+.12*sin(x*1.7-t*.11+n*.9+s*5.);float d=p.y-y,w=.02+.05*(.5+.5*sin(x*1.1+n+t*.2));
		vec3 tone=mix(vec3(.05,.45,.85),vec3(1.,.55,.20),clamp(.5+.5*sin(n*.9+x*.35+t*.07),0.,1.));c+=tone*(exp(-abs(d)/w)*.16+exp(-abs(d)*160.)*.55);}
	vec2 g=vec2(x,p.y)*9.,id=floor(g);float k=rnd(id);vec2 e=fract(g)-.2-.6*vec2(k,rnd(id+7.));c+=vec3(.7,.85,1.)*smoothstep(.05,.0,length(e))*step(.72,k)*(.5+.5*sin(t*(.5+k)+k*40.));return c;}
vec3 slide(vec2 p,float s,float t){
	float page=mod(floor(t/9.),3.),k=smoothstep(0.,.8,mod(t,9.));vec3 c=vec3(.80,.82,.84);
	c=mix(c,vec3(.05,.22,.45),step(p.y,.16));c+=.6*words(p-vec2(.05,.05),.07,.36,s+page);
	if(page==0.){float n=floor((p.x-.1)/.13),v=(.15+.09*n)*k;c=mix(c,mix(vec3(.10,.42,.75),vec3(.95,.50,.12),step(4.,n)),step(0.,n)*step(n,5.)*step(.25,fract((p.x-.1)/.13))*step(.88-v,p.y)*step(p.y,.88));}
	else if(page==1.){vec2 e=(p-vec2(.3,.56))*vec2(1.7,1.);float l=length(e),an=atan(e.x,e.y)/6.2832+.5;c=mix(c,an<.45*k?vec3(.10,.42,.75):an<.75*k?vec3(.95,.50,.12):vec3(.55),smoothstep(.27,.26,l)*smoothstep(.13,.14,l));
		c=mix(c,vec3(.2),words(p-vec2(.58,.3),.08,.3,s)*step(.3,p.y)*step(p.y,.8));}
	else c=mix(c,vec3(.2),words(p-vec2(.1,.26),.085,.4+.3*rnd(vec2(floor((p.y-.26)/.085),s)),s)*step(.26,p.y)*step(p.y,.26+.6*k));
	return c;}
void vertex(){q=INSTANCE_CUSTOM;}
void fragment(){
	vec2 p=UV;float t=mod(TIME,3600.)+q.y*200.;int k=int(q.x+.5);vec3 c;
	if(k==10)c=flow(p,q.y,t)*1.5;else if(k==11)c=slide(p,q.y,t);
	else c=k==0?code(p,q.y,t):k==1?sheet(p,q.y,t):k==2?board(p,q.y,t):k==3?paper(p,q.y,t):k==4?meet(p,q.y,t):mail(p,q.y,t);
	float on=q.z;if(k<10)c=mix(lock(p,q.y,t)*smoothstep(0.,.45,on),c,smoothstep(.55,.95,on));else c*=on;
	ALBEDO=vec3(.008);ROUGHNESS=.22;SPECULAR=.45;EMISSION=c*mix(.95,.62,lamp_night);
}
