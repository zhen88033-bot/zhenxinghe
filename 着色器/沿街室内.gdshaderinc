// 顶点色是 Shaper 存入的 sRGB，alpha 是材质编号。只用局部坐标，换原点不跳纹。
// 屋里没有真的灯：room=1 时按四盏顶灯的位置现算明暗，写进 IRRADIANCE，画面的环境光遮蔽（墙角、桌底、货架深处的暗影）就能照常压上来。
// room=0 给拿在手里、会动的小东西用，它们的坐标不是店里的坐标。room=2 是商场，层高 5.2 米，灯按网格凑。
// 沿街店铺每种行当一份材质（见 店铺添置.gd 的 MOOD）：rig 是灯怎么装，别处照旧用默认值。
uniform float room=1.;
uniform int rig=0;                                // 0 顶上四盏平板灯，1 吊灯加两条灯带，2 轨道射灯打着两边墙
uniform vec3 lamp=vec3(1.27,1.24,1.17);           // 灯的颜色和亮度
uniform vec3 fill_low=vec3(.30,.275,.25);         // 底光，朝下的面和朝上的面
uniform vec3 fill_high=vec3(.36,.365,.37);
uniform vec3 roof=vec3(.52,.51,.48);              // 倒影里天花板的颜色
uniform float street=0.;                          // 1 是临街的店：门口透进天光和日头，夜里门外是黑的
uniform vec2 deep=vec2(0.);                       // 左右两侧家具多深，地上靠着它们的地方暗下去
uniform vec4 isle=vec4(0.);                       // 中岛：半宽、里头那端、外头那端、多高
uniform vec4 neon=vec4(0.);                       // 霓虹灯在哪儿，w 是多亮
uniform vec3 neon_tint : source_color=vec3(1.,.3,.4);
global uniform vec3 day_horizon;
global uniform vec3 day_zenith;
global uniform vec4 weather_sky;
uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 pos;
varying vec3 normal;
varying vec3 eye;
varying flat float kind;
varying float sunny;
#ifdef LIVE
// 会动的那几件：CUSTOM0 是转轴在哪儿（店里坐标），w=动法*100+参数。全在显卡里算，店里多一次绘制，不占 CPU
mat3 about(vec3 a,float t){
	float c=cos(t),s=sin(t);
	return mat3(vec3(c+a.x*a.x*(1.-c),a.y*a.x*(1.-c)+a.z*s,a.z*a.x*(1.-c)-a.y*s),
		vec3(a.x*a.y*(1.-c)-a.z*s,c+a.y*a.y*(1.-c),a.z*a.y*(1.-c)+a.x*s),
		vec3(a.x*a.z*(1.-c)+a.y*s,a.y*a.z*(1.-c)-a.x*s,c+a.z*a.z*(1.-c)));
}
void stir(vec4 how,inout vec3 p,inout vec3 n){
	int mode=int(floor(how.w/100.+.001));
	float k=how.w-float(mode)*100.;
	vec3 q=p-how.xyz;
	float t=TIME;
	mat3 m=mat3(1.);
	if(mode==1) m=about(vec3(0.,1.,0.),mod(t*k*.1,6.2831853));                 // 吊扇
	else if(mode==2) m=about(vec3(0.,0.,1.),sin(t*1.1+how.z*1.7)*k*.001)*about(vec3(1.,0.,0.),sin(t*.83+how.z)*k*.0008);   // 吊灯晃
	else if(mode==3) m=about(vec3(1.,0.,0.),mod(t*k*.1,6.2831853));            // 滚筒
	else if(mode==4) m=about(vec3(0.,0.,1.),-6.2831853*fract(weather_sky.w));  // 分针
	else if(mode==5) m=about(vec3(0.,0.,1.),-6.2831853*fract(weather_sky.w/12.));   // 时针
	else if(mode==6) m=about(vec3(1.,0.,0.),.42*sin(t*3.4)-.25);               // 招财猫的胳膊
	else if(mode==7){   // 鱼绕着缸游，头朝 -Z 搭的
		float a=t*(.32+.013*mod(k*7.,17.))+k*1.9;
		vec3 off=vec3(.15*sin(a),.018*sin(a*1.7+k),.31*cos(a));
		vec3 f=normalize(vec3(.15*cos(a),0.,-.31*sin(a)));
		m=mat3(vec3(-f.z,0.,f.x),vec3(0.,1.,0.),-f);
		q.x+=sin(t*8.+k+q.z*45.)*.009*smoothstep(-.01,.07,q.z);
		p=how.xyz+off+m*q;
		n=normalize(m*n);
		return;
	} else if(mode==8){   // 垂着的布：越往下摆得越开
		float drop=max(-q.y,0.);
		p.x+=k*.001*drop*sin(t*1.15+p.z*2.6+drop*.8);
		p.z+=k*.0005*drop*sin(t*.9+p.z*1.7);
		return;
	} else if(mode==9){   // 空调口上的布条，被风吹起来
		float l=length(q);
		p=how.xyz+vec3(q.x+l*.12*sin(t*11.+how.x*37.),q.y*.62+l*.10*sin(t*14.+l*30.+how.x*50.),q.z-q.y*.75);
		return;
	}
	p=how.xyz+m*q;
	n=normalize(m*n);
}
#endif
void vertex(){
	pos=VERTEX;
	normal=NORMAL;
	kind=floor(COLOR.a*255.+.5);
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
#ifdef LIVE
	stir(CUSTOM0,VERTEX,NORMAL);
	pos=VERTEX;
	normal=NORMAL;
#endif
}
float rnd(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
float soft(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y);
}
// 砖缝、板缝：走远了缝细过一个像素就淡掉，不闪
float seam(vec2 uv,vec2 size,float w){
	vec2 d=(.5-abs(fract(uv/size)-.5))*size;
	vec2 px=max(fwidth(uv),vec2(.0004));
	vec2 s=smoothstep(vec2(w),vec2(w)+px,d);
	return mix(1.,min(s.x,s.y),clamp(1.5-max(px.x,px.y)/(w*6.),0.,1.));
}
// 木纹：顺着 y 走的年轮线，隔一段弯一下。跟着像素大小淡出
float wood(vec2 q,float px){
	float bend=soft(q*vec2(9.,1.7))*2.6+soft(q*vec2(2.,.6))*5.;
	float line=sin(q.x*95.+bend*4.);
	float pore=soft(q*vec2(420.,14.));
	return 1.+(.075*line+.10*(soft(q*vec2(26.,2.2))-.5))*clamp(1.4-px*45.,0.,1.)+.10*(pore-.5)*clamp(1.2-px*260.,0.,1.);
}
// 人字拼：x 顺着木条，y 横着，zw 是哪一块
vec4 bone(vec2 p,float n){
	vec2 i=floor(p),f=fract(p);
	float k=mod(i.x-i.y,2.*n);
	if(k<n) return vec4(k+f.x,f.y,i.x-k,i.y);
	float j=mod(i.y-i.x-1.,2.*n);
	return vec4(j+f.y,f.x,i.x+.37,i.y-j);
}
// 水磨石：大小两层碎石子，露出来的那面各有各的颜色
vec3 chips(vec2 p,vec3 c,float px){
	float show=clamp(1.5-px*70.,0.,1.);
	for(int l=0;l<2;l++){
		vec2 q=p*(l==0?26.:58.);
		vec2 i=floor(q),f=fract(q);
		float a=rnd(i+3.),h=rnd(i+17.);
		vec2 o=vec2(.3+.4*rnd(i+5.),.3+.4*rnd(i+9.));
		vec2 d=(f-o)*mat2(vec2(cos(a*6.3),sin(a*6.3)),vec2(-sin(a*6.3),cos(a*6.3)));
		float s=smoothstep(.30,.22,abs(d.x)+abs(d.y)*(1.1+a)+.1*sin(d.x*20.));
		vec3 t=h<.35?vec3(.80,.76,.68):(h<.6?vec3(.36,.30,.27):(h<.8?vec3(.62,.40,.28):vec3(.46,.52,.50)));
		c=mix(c,t*mix(vec3(1.),c*1.4,.35),s*step(.38,a)*show*.72);
	}
	return c;
}
// 天光有多亮：门口往里透的、玻璃门外看见的都按它
vec3 outside(){
	vec3 sky=min(day_horizon*.65+day_zenith*.35,vec3(1.4));
	return mix(vec3(dot(sky,vec3(.3,.55,.15))),sky,.45);   // 街上的墙和地也弹光，没有天那么蓝
}
// 天花板上 q 这一点映出来的颜色
vec3 above(vec3 q,float blur){
	if(rig==1){   // 两条灯带、四盏吊灯的灯口
		float z1=mod(-q.z-1.+.95,1.9)-.95;
		float strip=smoothstep(.05+blur*.5,.0,abs(abs(q.x)-1.6)),bulb=smoothstep(.17+blur*.5,.0,length(vec2(q.x,z1)));
		return roof+lamp*(strip*.9+bulb*1.3)/(1.+blur*5.);
	}
	if(rig==2){   // 一颗颗射灯
		float z2=mod(-q.z-.9+.7,1.4)-.7;
		return roof+lamp*1.5*smoothstep(.10+blur*.5,.0,length(vec2(abs(q.x)-.62,z2)))/(1.+blur*5.);
	}
	float z=mod(-q.z-1.+.95,1.9)-.95;
	float on=smoothstep(.62+blur,.60-blur*.6,abs(q.x))*smoothstep(.20+blur,.18-blur*.6,abs(z));
	return roof+vec3(1.9,1.85,1.7)*on/(1.+blur*5.);
}
// 屋里往 d 看过去是什么颜色：地、墙、货、顶灯。镜子、亮地砖、不锈钢都照它，blur 越大越糊
vec3 look(vec3 p,vec3 d,float blur){
	d+=vec3(1e-5);
	vec3 far=(mix(vec3(-1.95,0.,-7.85),vec3(1.95,2.9,.1),step(0.,d))-p)/d;
	float t=max(min(far.x,far.z),0.);
	vec3 q=p+d*far.y;
	if(d.y<0.&&far.y<t) return vec3(.40,.37,.33);
	// 天花板和墙的交界按糊的程度化开，不然地上会映出一块硬边的方框
	float over=d.y>0.?smoothstep(1.+.04+blur*2.2,1.-.04-blur*1.4,far.y/max(t,.001)):0.;
	vec3 top=over>0.?above(q,blur):vec3(0.);
	if(over>=1.) return top;
	q=p+d*t;
	vec3 c;
	float up=smoothstep(0.,2.6,q.y);
	c=mix(vec3(.42,.38,.33),vec3(.72,.70,.65),up);
	float front=d.z>0.?smoothstep(1.+.03+blur*2.5,1.-.03-blur*1.5,far.z/max(far.x,.001)):0.;   // 门口和侧墙的交界也化开
	if(street<.5) front=step(far.z,far.x)*step(0.,d.z);
	if(far.x<=far.z||front>0.&&front<1.){   // 两边的货架：一格一格深浅不同
		vec2 g=vec2(q.z/.34,q.y/.34);
		float goods=smoothstep(2.15,2.05,q.y);
		vec3 tone=mix(vec3(.56,.40,.30),vec3(.40,.50,.52),rnd(floor(g)));
		c=mix(c,tone*(.62+.5*fract(g.y)),goods*.42*clamp(1.-blur*1.4,0.,1.));
	}
	if(front>0.){   // 门口：白天亮，夜里外头是黑的
		vec3 o=mix(vec3(.62,.68,.72),vec3(.80,.86,.90),up);
		if(street>.5) o=mix(vec3(.10,.10,.12),outside()*1.1,smoothstep(.45,.75,q.y)*.75+.25)*smoothstep(2.45,2.2,q.y)+vec3(.10)*smoothstep(2.2,2.45,q.y);
		c=mix(c,o,front);
	}
	return mix(c,top,over);
}
void fragment(){
	vec3 c=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 n=normalize(normal);
	vec3 v=normalize(eye-pos);
	bool print=kind==60.||kind==61.;
	float glow=1.-step(.5,abs(kind-11.));
	if(print) c*=texture(sheet,UV).rgb;
	if(kind==61.){   // 屏幕：一道光慢慢扫过去
		glow=.42;
		if(street>.5) c*=1.+.30*smoothstep(.35,0.,abs(mod(pos.x+pos.z+pos.y*.5-TIME*1.1,11.)-5.5));
	}
	float shade=1.;
	// 方块的面在 UV 里记着离面心多远（米），UV2 是半宽半高：离棱几毫米内把法线扳过去，看着就是倒过角的
	if(UV2.x>0.&&!print){
		vec2 edge=UV2-abs(UV);
		float r=min(.007,min(UV2.x,UV2.y)*.34);
		float px=max(fwidth(UV.x),fwidth(UV.y));
		float seen=clamp(1.6-px/(r*1.6),0.,1.);
		vec3 dx=dFdx(pos),dy=dFdy(pos);
		vec2 ux=dFdx(UV),uy=dFdy(UV);
		float det=ux.x*uy.y-ux.y*uy.x;
		if(seen>0.&&abs(det)>1e-14){
			vec3 a=normalize((dx*uy.y-dy*ux.y)/det),b=normalize((dy*ux.x-dx*uy.x)/det);
			vec2 k=smoothstep(vec2(r),vec2(0.),edge)*sign(UV)*seen;
			n=normalize(n+(a*k.x+b*k.y)*.95);
			shade*=1.+.10*max(abs(k.x),abs(k.y));
		}
	}
	vec2 wall=abs(n.x)>abs(n.z)?pos.zy:pos.xy;
	float gloss=.025,blur=.5;
	bool shop=room>.5&&room<1.5;
	bool ground=room>.5&&n.y>.99&&(abs(pos.y)<.001||room>1.5&&abs(mod(pos.y+.002,5.2)-.052)<.002);
	if(kind==6.){            // 木地板
		float row=floor(pos.x/.15);
		vec2 q=vec2(pos.x,pos.z+rnd(vec2(row,3.))*1.2);
		float tone=rnd(vec2(row,floor(q.y/1.2)));
		shade*=.84+.24*tone;
		shade*=.62+.38*seam(q,vec2(.15,1.2),.0022);
		shade*=wood(vec2(pos.x+tone*7.,pos.z+tone*3.),fwidth(pos.x)+fwidth(pos.z)*.2);
		gloss=.10; blur=.24;
	} else if(kind==42.){    // 水磨石，铜条分格
		c=chips(pos.xz,c,length(fwidth(pos.xz)));
		float line=seam(pos.xz+vec2(.6,0.),vec2(1.2),.004);
		c=mix(vec3(.42,.30,.13),c,line);
		shade*=.96+.08*soft(pos.xz*3.);
		gloss=.20; blur=.09;
	} else if(kind==63.){    // 人字拼木地板
		vec4 q=bone(pos.xz*mat2(vec2(.7071,.7071),vec2(-.7071,.7071))/.085,5.);
		float tone=rnd(q.zw);
		float px=length(fwidth(pos.xz));
		vec2 e=vec2(min(q.x,5.-q.x),min(q.y,1.-q.y))*.085;
		shade*=.80+.30*tone;
		shade*=1.-.42*(1.-smoothstep(.001,.001+max(px,.0008),min(e.x,e.y)))*clamp(1.5-px*110.,0.,1.);
		shade*=wood(vec2(q.y*.085+tone*7.,q.x*.085+tone*3.),px);
		gloss=.12; blur=.20;
	} else if(kind==64.){    // 黑白格地砖
		vec2 i=floor(pos.xz/.3+.5);
		float px=length(fwidth(pos.xz));
		c=mix(c,vec3(.055,.05,.05),mod(i.x+i.y,2.)*.92);
		shade*=.92+.12*rnd(i)+.05*(soft(pos.xz*31.)-.5);
		shade*=.72+.28*seam(pos.xz+.15,vec2(.3),.0018);
		gloss=.17; blur=.10;
	} else if(kind==15.){    // 自流平水泥：一片一片的云斑，细裂
		float a=soft(pos.xz*1.3+3.),b=soft(pos.xz*5.+a*2.),e=soft(pos.xz*70.);
		shade*=.80+.22*a+.13*b+.05*e;
		float crack=abs(soft(pos.xz*1.9+a)-.5);
		shade*=.86+.14*smoothstep(.0,.008,crack);
		gloss=.12; blur=.24;
	} else if(kind==66.){    // 大理石：斜着走的灰纹
		vec2 i=floor(pos.xz/.8);
		vec2 q=pos.xz+i*3.7;
		float w=soft(q*2.1)*1.6+soft(q*6.)*.5+soft(q*17.)*.18;
		float vein=pow(1.-abs(sin((q.x+q.y*.6)*2.6+w*3.2)),7.);
		c=mix(c,c*vec3(.50,.48,.46),vein*.75);
		shade*=.95+.07*w*.5;
		shade*=.80+.20*seam(pos.xz,vec2(.8),.0014);
		gloss=.24; blur=.045;
	} else if(kind==46.){    // 地毯：短绒，边上两道线
		vec2 e=UV2-abs(UV);
		float d=UV2.x>0.?min(e.x,e.y):1.;
		float px=length(fwidth(pos.xz));
		float edge=smoothstep(.045,.045+px,d)*(1.-smoothstep(.075,.075+px,d))+smoothstep(.10,.10+px,d)*(1.-smoothstep(.108,.108+px,d));
		vec2 g=abs(fract(pos.xz/.24)-.5);
		float motif=(1.-smoothstep(.13,.13+px*5.,g.x+g.y))*step(.13,d);
		c=mix(c,vec3(.74,.62,.42),edge*.75+motif*.30);
		shade*=.86+.20*soft(pos.xz*180.)*clamp(1.3-px*180.,0.,1.)+.08*soft(pos.xz*9.);
		gloss=0.;
	} else if(kind==44.){    // 墙裙：一条条竖板，中间鼓两边凹
		float x=abs(fract(wall.x/.11)-.5)*2.;
		float px=fwidth(wall.x)/.11;
		shade*=mix(.9,1.04-.40*smoothstep(.86,.98,x),clamp(1.4-px*3.,0.,1.));
		gloss=.07; blur=.3;
	} else if(ground){       // 地砖：六十见方，块块略有深浅
		shade*=.955+.075*rnd(floor(pos.xz/.6))+.05*(soft(pos.xz*5.)-.5)+.05*(soft(pos.xz*37.)-.5);
		shade*=.70+.30*seam(pos.xz,vec2(.6),.0022);
		gloss=street>.5?.18:.13; blur=.10;
	} else if(kind==5.){     // 木头家具，纹路顺着长边
		vec2 q=UV2.x>0.?(UV2.x>UV2.y?UV.yx:UV):(abs(n.y)>.5?pos.xz:wall.yx);
		q+=floor(pos.zx*.7)*.37;
		shade*=wood(q,length(fwidth(q)));
		gloss=.05; blur=.4;
	} else if(kind==22.){    // 墙砖
		shade*=.95+.06*rnd(floor(wall/vec2(.30,.15)));
		shade*=.76+.24*seam(wall,vec2(.30,.15),.0025);
		gloss=.16; blur=.16;
	} else if(kind==1.){     // 红砖
		vec2 q=wall; q.x+=.12*mod(floor(q.y/.08),2.);
		shade*=.80+.30*rnd(floor(q/vec2(.24,.08)))+.12*(soft(wall*60.)-.5);
		c=mix(vec3(.30,.25,.21),c,seam(q,vec2(.24,.08),.005));
		gloss=0.;
	} else if(kind==18.||kind==14.){    // 布、毛料
		vec2 q=vec2(pos.x+pos.z,pos.y);
		shade*=1.+.07*sin(q.y*900.)*sin(q.x*900.)*clamp(1.2-fwidth(q.y)*330.-fwidth(q.x)*330.,0.,1.)+.10*(soft(q*24.+pos.z*9.)-.5);
		gloss=0.;
	} else if(kind==7.){ gloss=.42; blur=.34; shade*=.86+.05*sin(wall.x*700.)*clamp(1.-fwidth(wall.x)*300.,0.,1.); }  // 拉丝不锈钢
	else if(kind==29.){ gloss=.97; blur=.02; }   // 镜子
	else if(kind==21.){ gloss=.085; blur=.10; }  // 瓷、玻璃瓶、漆面
	else if(print){ gloss=.035; blur=.3; }
	else if(room>.5&&abs(n.y)<.1) shade*=.985+.03*soft(wall*3.);   // 墙面刷得不那么匀
	if(shop&&rig!=2&&kind!=15.&&n.y<-.98&&pos.y>2.85) shade*=.72+.28*seam(pos.xz,vec2(.6),.004);
	if(shop&&n.y<-.98&&pos.y>2.85) gloss=0.;   // 天花板是哑光的
	// 顶灯：朝着灯、离得近的亮。底光上白下暖，是墙和地弹回来的
	vec3 light;
	if(shop){
		float sum=0.;
		if(rig==1){   // 吊灯罩子底下一圈亮，灯带把两面墙从上往下洗一遍
			for(int i=0;i<4;i++){
				vec3 l=vec3(0.,2.44,-1.-1.9*float(i))-pos;
				float d2=dot(l,l)+.22;
				l/=sqrt(d2);
				sum+=max(dot(n,l)*.78+.22,0.)*smoothstep(.10,.75,l.y)/d2*.85;
			}
			for(float k=-1.;k<2.;k+=2.){
				vec2 l=vec2(k*1.6,2.86)-pos.xy;
				float d2=dot(l,l)+.10;
				l/=sqrt(d2);
				sum+=max(dot(n.xy,l)*.8+.2,0.)*max(l.y,0.)/sqrt(d2)*.24;
			}
		} else if(rig==2){   // 射灯：墙上、货上一个个光斑，过道暗一些
			float cell=(-pos.z-.9)/1.4;
			for(float k=-1.;k<2.;k+=2.) for(float j=0.;j<2.;j++){
				vec3 at=vec3(k*.62,2.62,-.9-1.4*clamp(floor(cell)+j,0.,4.));
				vec3 aim=normalize(vec3(k*1.95,1.05,at.z)-at);
				vec3 l=at-pos;
				float d2=dot(l,l)+.25;
				l/=sqrt(d2);
				float cone=dot(-l,aim);
				sum+=max(dot(n,l)*.8+.2,0.)*(smoothstep(.76,.98,cone)*1.75+smoothstep(.1,.9,cone)*.42)/d2;
			}
		} else for(int i=0;i<4;i++){
			vec3 l=vec3(0.,2.95,-1.-1.9*float(i))-pos;
			float d2=dot(l,l)+.35;
			l/=sqrt(d2);
			sum+=max(dot(n,l)*.82+.18,0.)*max(l.y,0.)/d2;
		}
		light=mix(fill_low,fill_high,n.y*.5+.5)+lamp*sum*.92;
		light=mix(light,rig==0?vec3(.50,.49,.47):fill_low*1.25+lamp*.06,step(2.85,pos.y)*step(n.y,-.5));
		if(street>.5){
			// 门口的天光，越往里越弱；白天店里前亮后暖，天黑了只剩灯
			float far=max(-pos.z,0.);
			light+=outside()*max(n.z*.62+.38+.25*max(n.y,0.),0.)/(1.+far*far*.42)*.24;
			// 靠着家具、中岛的地面照不到灯，暗下去一圈；货架底下几层也比上头暗
			float side=min(pos.x+2.-deep.x,2.-deep.y-pos.x);
			float under=smoothstep(-.30,.42,side)*smoothstep(-6.95,-6.25,pos.z);
			float near_floor=1.-smoothstep(0.,.55,pos.y);
			if(isle.x>0.){
				vec2 q=max(vec2(abs(pos.x)-isle.x,abs(pos.z-(isle.y+isle.z)*.5)-(isle.z-isle.y)*.5),0.);
				if(ground||kind==46.) under*=.45+.55*smoothstep(0.,.42,length(q));
			}
			light*=1.-.46*(1.-under)*near_floor*(n.y>.5?1.:.55);
			if(neon.w>0.){
				vec3 l=neon.xyz-pos;
				float d2=dot(l,l)+.12;
				float hum=.93+.07*sin(TIME*31.)*step(.965,fract(TIME*.13));
				light+=neon_tint*neon.w*hum*(max(dot(n,l/sqrt(d2)),0.)*.8+.2)/d2;
			}
		}
		light+=vec3(.52,.50,.45)*max(n.z,0.)*smoothstep(-5.4,-7.0,pos.z);   // 柜台上方一排射灯打着背墙，价目牌才看得清
		light*=.84+.16*smoothstep(0.,.30,pos.y+max(n.y,0.));
		light/=1.+max(light-.75,0.)*.55;
	} else {
		light=vec3(.49+.20*n.y+.12*n.x+.08*n.z);
		if(ground) light*=.78+.22*pow(abs(cos(pos.x*1.1)*cos(pos.z*1.65)),3.);
		if(room>1.5&&abs(n.y)<.1) light*=.76+.24*smoothstep(0.,.42,mod(pos.y,5.2));
	}
	// 发亮的面映屋里
	float rim=pow(1.-clamp(dot(n,v),0.,1.),5.);
	vec3 r=reflect(-v,n);
	vec3 seen=shop?look(pos+n*.01,r,blur):mix(vec3(.38,.35,.32),vec3(.95),smoothstep(-.1,.9,r.y));
	float amount=kind==29.?gloss:clamp(gloss*(.55+3.2*rim),0.,.75);
	if(kind==7.) seen*=mix(vec3(1.),c*1.5,.6);
	if(kind==29.) seen*=vec3(.90,.95,.94);
	ALBEDO=c*.28*(1.-amount);
	IRRADIANCE=vec4(light*shade/.28*(1.-glow),1.);
	EMISSION=seen*amount*(kind==29.?.80:.72)+c*glow*2.;
	SPECULAR=.12;
	ROUGHNESS=.62;
	sunny=street>.5?3.:1.;
}
// 反照率压到了 .28，日头照进门要按原来的亮度算，地上才有那块光斑
void light(){
	float lit=max(dot(NORMAL,LIGHT),0.)*ATTENUATION/PI;
	DIFFUSE_LIGHT+=LIGHT_COLOR*lit*(LIGHT_IS_DIRECTIONAL?sunny:1.);
}
