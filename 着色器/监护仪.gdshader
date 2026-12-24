shader_type spatial;
render_mode unshaded, shadows_disabled;
// 监护仪的屏：心电、血氧、呼吸三道波形从左往右扫，右边是心率和血氧
instance uniform float beat = 1.2;   // 一秒跳几下
instance uniform float shift = 0.;
float seg(vec2 p,int n){   // 七段数字，p 在 0..1
	int m[10]={63,6,91,79,102,109,125,7,127,111};
	int b=m[n];float r=0.,w=.13;
	if((b&1)!=0)r=max(r,step(abs(p.y-.93),w*.5)*step(.1,p.x)*step(p.x,.9));
	if((b&64)!=0)r=max(r,step(abs(p.y-.5),w*.5)*step(.1,p.x)*step(p.x,.9));
	if((b&8)!=0)r=max(r,step(abs(p.y-.07),w*.5)*step(.1,p.x)*step(p.x,.9));
	if((b&2)!=0)r=max(r,step(abs(p.x-.88),w*.7)*step(.5,p.y)*step(p.y,.97));
	if((b&4)!=0)r=max(r,step(abs(p.x-.88),w*.7)*step(.03,p.y)*step(p.y,.5));
	if((b&32)!=0)r=max(r,step(abs(p.x-.12),w*.7)*step(.5,p.y)*step(p.y,.97));
	if((b&16)!=0)r=max(r,step(abs(p.x-.12),w*.7)*step(.03,p.y)*step(p.y,.5));
	return r*step(0.,p.x)*step(p.x,1.)*step(0.,p.y)*step(p.y,1.);
}
float two(vec2 p,int n){return max(seg(p*vec2(2.3,1.),(n/10)%10),seg(p*vec2(2.3,1.)-vec2(1.25,0.),n%10));}
float ecg(float t){float k=fract(t);
	return .10*exp(-pow((k-.22)/.035,2.))-.14*exp(-pow((k-.355)/.012,2.))+exp(-pow((k-.38)/.014,2.))-.26*exp(-pow((k-.41)/.014,2.))+.22*exp(-pow((k-.62)/.05,2.));}
float spo(float t){float k=fract(t);return exp(-pow((k-.3)/.13,2.))+.42*exp(-pow((k-.58)/.12,2.));}
void fragment(){
	vec2 p=vec2(UV.x,1.-UV.y);
	vec3 c=vec3(.004,.014,.018);
	float t=TIME+shift,wide=.70;
	c+=vec3(.0,.02,.024)*step(.94,max(fract(p.x*14.),fract(p.y*10.)));
	if(p.x<wide){
		float x=p.x/wide,sweep=fract(t*.28),age=fract(sweep-x);           // 刚扫过的最亮，前头留一段空
		float when=t-age/.28,on=smoothstep(.97,.93,age);
		float y[3]={.68+.24*ecg(when*beat),.40+.15*spo(when*beat+.2),.13+.06*sin(when*1.7)};
		vec3 tone[3]={vec3(.18,1.,.36),vec3(.16,.75,1.),vec3(1.,.78,.18)};
		for(int i=0;i<3;i++){float d=abs(p.y-y[i])/max(1.,abs(dFdx(y[i]))/max(abs(dFdx(p.x)),1e-5)*.35);
			c+=tone[i]*on*(smoothstep(.016,.004,d)*1.5+.25*exp(-d*55.))*(1.-.55*age);}
	}else{
		vec2 q=p-vec2(.74,0.);int rate=int(beat*60.+sin(t*.31)*2.);
		c+=vec3(.18,1.,.36)*two((q-vec2(0.,.62))/vec2(.20,.26),rate)*1.3;
		c+=vec3(.16,.75,1.)*two((q-vec2(0.,.33))/vec2(.17,.2),97+int(step(.4,sin(t*.17))))*1.2;
		c+=vec3(1.,.78,.18)*two((q-vec2(0.,.08))/vec2(.13,.15),16)*1.1;
		c+=vec3(.9,.1,.1)*step(length((p-vec2(.955,.92))*vec2(1.45,1.)),.028)*step(.6,ecg(t*beat+.02));
	}
	ALBEDO=c;
}
