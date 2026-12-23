shader_type spatial;
// 顶点色是 Shaper 存入的 sRGB，alpha 是材质编号。只用局部坐标，换原点不跳纹。
// 屋里没有真的灯：room=1 时按四盏顶灯的位置现算明暗，写进 IRRADIANCE，画面的环境光遮蔽（墙角、桌底、货架深处的暗影）就能照常压上来。
// room=0 给拿在手里、会动的小东西用，它们的坐标不是店里的坐标。room=2 是商场，层高 5.2 米，灯按网格凑。
uniform float room=1.;
uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 pos;
varying vec3 normal;
varying vec3 eye;
varying flat float kind;
global uniform float lamp_night;
void vertex(){
	pos=VERTEX;
	normal=NORMAL;
	kind=floor(COLOR.a*255.+.5);
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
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
// 屋里往 d 看过去是什么颜色：地、墙、货、顶灯。镜子、亮地砖、不锈钢都照它，blur 越大越糊
vec3 look(vec3 p,vec3 d,float blur){
	d+=vec3(1e-5);
	vec3 far=(mix(vec3(-1.95,0.,-7.85),vec3(1.95,2.9,.1),step(0.,d))-p)/d;
	float t=max(min(far.x,min(far.y,far.z)),0.);
	vec3 q=p+d*t;
	vec3 c;
	if(t==far.y){
		if(d.y<0.) return vec3(.40,.37,.33);
		float z=mod(-q.z-1.+.95,1.9)-.95;
		float on=smoothstep(.62+blur,.60-blur*.6,abs(q.x))*smoothstep(.20+blur,.18-blur*.6,abs(z));
		return vec3(.52,.51,.48)+vec3(1.9,1.85,1.7)*on/(1.+blur*5.);
	}
	float up=smoothstep(0.,2.6,q.y);
	c=mix(vec3(.42,.38,.33),vec3(.72,.70,.65),up);
	if(t==far.x){   // 两边的货架：一格一格深浅不同
		vec2 g=vec2(q.z/.34,q.y/.34);
		float goods=smoothstep(2.15,2.05,q.y);
		vec3 tone=mix(vec3(.56,.40,.30),vec3(.40,.50,.52),rnd(floor(g)));
		c=mix(c,tone*(.62+.5*fract(g.y)),goods*.42*clamp(1.-blur*1.4,0.,1.));
	} else if(d.z>0.) c=mix(vec3(.62,.68,.72),vec3(.80,.86,.90),up);   // 门口亮
	return c;
}
void fragment(){
	vec3 c=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 n=normalize(normal);
	vec3 v=normalize(eye-pos);
	bool print=kind==60.||kind==61.;
	float glow=1.-step(.5,abs(kind-11.));
	if(print) c*=texture(sheet,UV).rgb;
	if(kind==61.) glow=.42;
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
	} else if(ground){       // 地砖：六十见方，块块略有深浅
		shade*=.955+.075*rnd(floor(pos.xz/.6))+.05*(soft(pos.xz*5.)-.5)+.05*(soft(pos.xz*37.)-.5);
		shade*=.70+.30*seam(pos.xz,vec2(.6),.0022);
		gloss=.13; blur=.10;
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
	if(shop&&n.y<-.98&&pos.y>2.85) shade*=.72+.28*seam(pos.xz,vec2(.6),.004);
	// 顶灯：朝着灯、离得近的亮。底光上白下暖，是墙和地弹回来的
	vec3 light;
	if(shop){
		float sum=0.;
		for(int i=0;i<4;i++){
			vec3 l=vec3(0.,2.95,-1.-1.9*float(i))-pos;
			float d2=dot(l,l)+.35;
			l/=sqrt(d2);
			sum+=max(dot(n,l)*.82+.18,0.)*max(l.y,0.)/d2;
		}
		light=mix(vec3(.30,.275,.25),vec3(.36,.365,.37),n.y*.5+.5)+vec3(1.27,1.24,1.17)*sum*.92;
		light=mix(light,vec3(.50,.49,.47),step(2.85,pos.y)*step(n.y,-.5));
		light+=vec3(.52,.50,.45)*max(n.z,0.)*smoothstep(-5.4,-7.0,pos.z);   // 柜台上方一排射灯打着背墙，价目牌才看得清
		light*=.84+.16*smoothstep(0.,.30,pos.y+max(n.y,0.));
		light/=1.+max(light-.75,0.)*.55;
	} else {
		light=vec3(.49+.20*n.y+.12*n.x+.08*n.z);
		if(ground) light*=.78+.22*pow(abs(cos(pos.x*1.1)*cos(pos.z*1.65)),3.);
		if(room>1.5&&abs(n.y)<.1) light*=.76+.24*smoothstep(0.,.42,mod(pos.y,5.2));
	}
	light*=mix(.78,1.,lamp_night);  // 白天外头亮，屋里显得暗一些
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
}
