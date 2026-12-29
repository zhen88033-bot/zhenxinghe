// 城市地面走近了才看得清的细节：沥青石子和裂缝、砖缝和倒角、石板麻点、一根根的草、碎石土。
// 街道、地块、旷野（城里那部分）和步道、学校操场（实体 31~35）共用。
// 约定：p 是贴着地面的坐标（米），f 是一个像素跨过多少米；a 底色，g 是坡度（高度沿 p 两个方向的变化率），r 粗糙度。
// 贵的逐粒计算只在脚边做，远了换成噪声图的 mipmap，再远就只剩底色，不闪。
#define DETAIL_FILTER filter_linear_mipmap_anisotropic
#include "res://着色器/细节.gdshaderinc"

// 手机上不做逐粒的石子和草叶
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
const float GRAIN = 1.;
#else
const float GRAIN = 0.;
#endif

// 坡度换成法线：gx、gy 是 p 在屏幕横竖方向上的变化
vec3 gbump(vec3 N,vec3 P,vec2 g,vec2 gx,vec2 gy){
	vec3 dx=dFdx(P),dy=dFdy(P),r1=cross(dy,N),r2=cross(N,dx);float det=dot(dx,r1);
	return normalize(abs(det)*N-sign(det)*(dot(g,gx)*r1+dot(g,gy)*r2));}

vec2 ghash(vec2 i){i=mod(i,1021.);return vec2(dh21(i),dh21(i+57.3));}

// 每个雨点先溅起亮边，再扩散为一圈波纹。只在近处的露天积水调用。
vec3 rain_ring(vec2 uv,float footprint,float wet,float seconds){
	vec2 cell=uv*2.6,h=ghash(floor(cell));
	float age=fract(seconds*1.56+13.*h.x);
	vec2 q=fract(cell)-.5-(h-.5)*.35;
	float r=length(q),width=.025+footprint*1.6;
	float wave=(r-.035-age*.275)/width;
	float ring=(1.-smoothstep(0.,1.,abs(wave)))*(1.-age)*wet*(1.-smoothstep(.014,.065,footprint));
	return vec3(q/max(.001,r)*wave*.58, .105)*ring;
}

// 一粒一粒的石子：xy 从这粒中心指过来，z 距离，w 这粒的随机数
vec4 gstone(vec2 p){vec2 i=floor(p),c=p-i,best=vec2(0.);float d=9.,id=0.;
	for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 o=vec2(float(x),float(y)),h=ghash(i+o);
		vec2 v=c-(o+.5+.8*(h-.5));float e=dot(v,v);if(e<d){d=e;best=v;id=fract(h.x*7.1+h.y*3.7);}}
	return vec4(best,sqrt(d),id);}

// 裂缝网：离最近一条缝多远，单位是格
float gcrack(vec2 p){vec2 i=floor(p),c=p-i;float a=9.,b=9.;
	for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 o=vec2(float(x),float(y));
		float d=length(c-(o+.5+.9*(ghash(i+o)-.5)));if(d<a){b=a;a=d;}else if(d<b)b=d;}
	return (b-a)*.5;}

// 细线：离线中心 d 米、线宽 w 米；比一个像素还细时变淡，不断成虚线
float gline(float d,float w,float f){float v=max(w,f);return smoothstep(v,v*.35,d)*clamp(w/f*1.4,0.,1.);}

// 旧沥青。age 0 新铺 1 很旧；far 之外裂缝也不画
void gasphalt(vec2 p,float f,float age,inout vec3 a,inout vec2 g,inout float r){
	vec4 s=texture(detail_noise,p*.31),s2=texture(detail_noise,p*.093+.37),big=dsm(p*.0043+.61);
	float mid=dfade(f,.16);
	a*=mix(1.,.70+.38*s.x+.22*s2.y,mid);
	a=mix(a,vec3(.155,.148,.138),smoothstep(.80,.97,s.z)*.42*mid*(.5+.5*age));
	// 走近了：石子一粒粒鼓出来，缝里是黑的沥青
	float k=smoothstep(.009,.0035,f)*GRAIN;  // 石子一厘米半，一粒不到两个像素就收掉，不然走动时满地闪
	if(k>0.){vec4 c=gstone(p*62.);float dome=smoothstep(.62,.12,c.z);
		vec3 col=a*mix(.55,1.10+.42*(c.w-.45),dome);
		col=mix(col,vec3(.21,.195,.175)*(.6+.7*c.w),step(.86,c.w)*dome*.5);
		a=mix(a,col,k);g-=c.xy*.62*k*smoothstep(.75,.4,c.z);r-=.12*dome*k*fract(c.w*13.);}
	// 裂缝：成片出现，有的灌了黑胶
	if(f<.09){vec2 w=p*.42+(dsm(p*.0023+.44).xy-.5)*.9+(dsm(p*.019).xy-.5)*.16+(s2.zw-.5)*.03;float e=gcrack(w)/.42;
		float where=smoothstep(.50,.60,big.y*.6+dsm(p*.0011+.2).x*.5)*age,fade=dfade(f,.12);
		float open=gline(e,.007,f)*where*fade,tar=smoothstep(.030+f,.024,e)*smoothstep(.55,.63,big.z*.6+big.x*.5)*age*fade;
		a=mix(a,a*.22,open);a=mix(a,vec3(.017,.017,.019),tar*.8);g*=1.-tar*.85;r=mix(r,.5,tar);}
}

// 铺地的砖：x 是砖面（缝里 0），y 这一块的随机数，zw 是倒角的坡度
vec4 gtile(vec2 uv,vec2 s,float m,float f,bool run){
	vec2 q=uv/s;if(run)q.x+=.5*mod(floor(q.y),2.);
	vec2 id=floor(q),c=(q-id-.5)*s,e=.5*s-abs(c),dir=e.x<e.y?vec2(sign(c.x),0.):vec2(0.,sign(c.y));
	float d=min(e.x,e.y),v=max(f,.0006),face=mix(clamp((d-m*.5)/v+.5,0.,1.),1.-m/min(s.x,s.y)*.8,clamp(f/m*.22-.35,0.,1.));
	float bevel=smoothstep(m*.5+.009,m*.5,d)*dfade(f,.022);
	return vec4(face,dh21(mod(id,1021.)+.5),-dir*bevel*.55);}

// 步道砖：每块深浅、歪斜都有一点不同，缝里填沙、长青苔，砖面有麻点、口香糖印和潮印
void gpaver(vec2 p,vec2 size,float m,float f,bool run,inout vec3 a,inout vec2 g,inout float r){
	vec4 t=gtile(p,size,m,f,run),s=texture(detail_noise,p*.83),s2=texture(detail_noise,p*.21+.3),big=dsm(p*.0061+.17),mid=dsm(p*.037+.52);
	float each=1.-clamp(f/size.y*1.6-.3,0.,1.),fine=dfade(f,.03),h=fract(t.y*17.3);
	vec3 brick=a*(1.+(t.y-.5)*.34*each)*mix(vec3(1.),vec3(1.05,.99,.92),(h-.5)*each);
	brick=mix(brick,brick*vec3(1.12,.90,.80),step(.94,h)*each*.8);  // 后来补的，颜色对不上
	brick*=mix(1.,.80+.24*s.x+.18*s2.y,fine);
	brick=mix(brick,brick*.45,smoothstep(.86,.99,s.w)*fine*.8);
	brick*=.86+.26*big.x;
	brick*=1.-.24*smoothstep(.55,.72,mid.y*.7+s2.z*.3);  // 潮印、踩脏的
	vec3 sand=mix(vec3(.115,.095,.070),vec3(.045,.062,.022),smoothstep(.50,.62,mid.z*.6+big.w*.5))*(.65+.6*s.y);
	a=mix(sand,brick,t.x);
	// 缺角、裂成两半的砖
	if(f<.02){float cut=abs(dot(p-floor(p/size)*size-size*.5,normalize(vec2(1.,h*3.-1.5)))+(s2.x-.5)*.02);
		float broken=step(.955,t.y)*gline(cut,.003,f)*t.x;a=mix(a,a*.3,broken);
		vec2 q=p*1.9,i=floor(q);vec2 o=ghash(i);float gum=smoothstep(.055,.045,length(q-i-.2-.6*o+(s2.xy-.5)*.03))*step(.80,fract(o.x*31.7));
		a=mix(a,vec3(.075,.070,.064),gum*.6*smoothstep(.02,.008,f));}
	g+=t.zw+(vec2(t.y,h)-.5)*.035*each+(s.xz-.5)*.10*fine*t.x;
	r+=(s2.x-.5)*.10-.06*t.x;
}

// 火烧面花岗岩大板：黑白两种麻点，隔几行一道深色收边
void ggranite(vec2 p,vec2 size,float f,inout vec3 a,inout vec2 g,inout float r){
	vec4 t=gtile(p,size,.008,f,true),s=texture(detail_noise,p*.74),s2=texture(detail_noise,p*.27+.6),big=dsm(p*.0053+.31),mid=dsm(p*.031+.12);
	float each=1.-clamp(f/size.y*1.4-.3,0.,1.),fine=dfade(f,.035),band=step(mod(floor(p.y/size.y),9.),.5);
	vec3 slab=mix(a,vec3(.115,.112,.112),band*.78)*(1.+(t.y-.5)*.22*each)*mix(vec3(1.),vec3(1.04,.99,.93),(fract(t.y*17.3)-.5)*each);
	slab*=mix(1.,.82+.36*s2.x,dfade(f,.09));
	slab=mix(slab,slab*.30,smoothstep(.74,.90,s.x*.75+s2.y*.25)*fine);
	slab=mix(slab,vec3(.60,.58,.54),smoothstep(.78,.94,s.y*.8+s2.z*.2)*fine*.45);
	slab*=(.86+.26*big.x)*(1.-.20*smoothstep(.56,.74,mid.x*.7+s2.w*.3));
	a=mix(vec3(.060,.054,.045)*(.7+.5*s.z),slab,t.x);
	g+=t.zw*.7+(vec2(t.y,fract(t.y*31.7))-.5)*.022*each+(s.xy-.5)*.16*fine*t.x;
	r-=.10+.14*s2.x*t.x+.06*band;
}

// 一层草叶：x 离根多高（没有叶子是 0），y 这一根的随机数，zw 叶面朝哪边歪
vec4 gblade(vec2 p,float size,float f){vec2 q=p/size,i=floor(q),c=q-i;vec4 best=vec4(0.);float top=0.,soft=f/size;
	for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 o=vec2(float(x),float(y)),h=ghash(i+o);
		float id=fract(h.x*5.3+h.y*9.1),an=id*6.2832;vec2 d=vec2(cos(an),sin(an)),v=c-o-h;
		float t=dot(v,d)/(.62+.36*h.y),side=dot(v,vec2(-d.y,d.x))+t*t*(h.x-.5)*.35;
		if(t>0.&&t<1.){float cov=smoothstep(.10*(1.-t*.85)+soft*.5,.10*(1.-t*.85)-soft*.5,abs(side)),z=cov*(t*.7+.3*h.x);
			if(z>top){top=z;best=vec4(t*cov,h.x,vec2(-d.y,d.x)*side*6.);}}}
	return best;}

// 草皮：脚边一根根的叶子，远一点是顺着长的细纹，再远是一丛一丛的深浅。soil 是草根底下露的土
void ggrass(vec2 p,float f,float bare,vec3 soil,inout vec3 a,inout vec2 g){
	vec4 s=texture(detail_noise,p*.52),s2=texture(detail_noise,p*.12+.4),m=dsm(p*.05+.2);
	float mid=dfade(f,.11);vec3 base=a;
	a*=mix(1.,(.55+.52*s.x+.38*s2.y),mid)*(.82+.36*m.x);
	a=mix(a,a*vec3(1.35,1.12,.7),smoothstep(.55,.85,s.z*.5+m.y*.5)*mid*.6);
	float k=smoothstep(.014,.0045,f)*GRAIN;
	if(k>0.){vec4 b=gblade(p,.062,f),c=gblade(p*mat2(vec2(.8,.6),vec2(-.6,.8))+3.7,.041,f);
		vec3 col=mix(base*.58,soil*.7,bare)*(.6+.7*s.y);
		col=mix(col,base*(.72+.70*c.x)*mix(vec3(.8,1.,.8),vec3(1.15,1.02,.8),c.y),step(.02,c.x)*(1.-bare*.7));
		float on=step(.02,b.x)*step(bare*.8,b.y+.12);
		col=mix(col,base*(.88+.85*b.x)*mix(vec3(.85,1.,.75),vec3(1.35,1.12,.72),b.y*b.y),on);
		a=mix(a,col*(.82+.36*m.x),k);g+=(b.zw*on+c.zw*.4*(1.-on))*k*.8;}
	g+=(s.xy-.5)*.35*mid*(1.-k);
}

// 踩实的土：大小石子、干裂纹
void gsoil(vec2 p,float f,inout vec3 a,inout vec2 g){
	vec4 s=texture(detail_noise,p*.47),s2=texture(detail_noise,p*.11+.2),m=dsm(p*.027+.4);
	float mid=dfade(f,.12);
	a*=mix(1.,.68+.36*s.x+.28*s2.y,mid)*(.80+.40*m.x);
	if(f<.03){float e=gcrack(p*3.1+(s2.xy-.5)*.35)/3.1;a*=1.-.55*gline(e,.004,f)*smoothstep(.54,.66,m.z)*dfade(f,.04);}
	float k=smoothstep(.020,.006,f)*GRAIN;
	if(k>0.){vec4 c=gstone(p*24.);float size=.16+.30*fract(c.w*37.),on=step(.86,c.w)*smoothstep(size+.05,size-.03,c.z)*k;
		a=mix(a,mix(a*1.25,vec3(.20,.180,.150),.6)*(.55+.75*fract(c.w*91.)),on*.85);a*=1.-.45*step(.86,c.w)*k*smoothstep(size+.16,size,c.z)*(1.-on);
		g-=c.xy*2.2*on;}
	g+=(s.xz-.5)*.32*mid;
}

// 塑胶跑道：密密的橡胶颗粒，间杂几粒浅的黑的
void grubber(vec2 p,float f,inout vec3 a,inout vec2 g){
	vec4 s=texture(detail_noise,p*.61),m=dsm(p*.02+.3);float mid=dfade(f,.05);
	a*=mix(1.,.74+.50*s.x,mid)*(.86+.28*m.x);a=mix(a,a*.35,smoothstep(.84,.98,s.y)*mid*.7);
	float k=smoothstep(.009,.0035,f)*GRAIN;
	if(k>0.){vec4 c=gstone(p*105.);a*=mix(1.,mix(.55,1.18,smoothstep(.65,.15,c.z))*(.85+.3*c.w),k);g-=c.xy*.9*k;}
	g+=(s.zw-.5)*.22*mid*(1.-k);
}

// 新华广场挖开的洞口：下沉广场、采光带、疏散楼梯、车库坡道。p 是市区坐标；尺寸和 脚本/新华广场.gd 的 COURTS/SKY/WELLS/RAMPS 一致
bool dug(vec2 p){
	p-=vec2(-71.,170.);
	if(dot(p,p)>32400.)return false;
	vec2 q=vec2(p.x*.935897-p.y*.352274,p.x*.352274+p.y*.935897);
	vec4 r[12]={vec4(-76.,102.,56.,23.),vec4(12.,102.,54.,23.),vec4(-8.,40.,8.,24.),vec4(-8.,68.,8.,21.),vec4(-11.,106.,14.,10.),vec4(-46.,-26.,8.,10.),vec4(30.,-24.,8.,10.),vec4(-42.,60.,8.,10.),vec4(27.,53.,8.,10.),vec4(-84.,-82.,8.,10.),vec4(-88.,-42.,6.,36.),vec4(-80.,43.,6.,24.)};
	for(int i=0;i<12;i++)if(all(greaterThan(q,r[i].xy))&&all(lessThan(q,r[i].xy+r[i].zw)))return true;
	return false;}
