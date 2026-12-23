shader_type spatial;
render_mode cull_disabled;  // 衣襟、领子这类薄片要看得见里面
// 二次元人物。顶点色 RGB 是底色，A 是材质编号：沿用 材质.gdshaderinc 的编号，另加
// 40 皮肤 41 头发 42 眼睛 43 细线（眉毛、嘴、缝线，不描边）。描边在 描边.gdshader，挂在材质的 next_pass 上。
// 眼睛整只画在一小片贴脸的面上：UV 从 -1 到 1，x 正向朝外眼角；UV2.x 整数部分是眼型（0 圆眼 1 细眼 2 老人），小数部分是眨眼的错拍；
// UV2.y 的正负是左右眼，绝对值 2 的眨眼由节点的 scale.y 管（.031 睁开，.004 闭上），1 的自己按时间眨。
global uniform float lamp_night;
global uniform vec4 climate;
global uniform vec3 day_sun;  // 日光颜色，太阳落山后是 0
varying flat int v_mat;
varying vec3 v_local;
varying vec3 v_ln;
varying float v_open;
varying vec3 v_tint;   // 背光一侧偏什么颜色
varying float v_spec;  // 高光多强
varying float v_size;  // 高光多大
varying vec3 v_turn;   // 算明暗用的法线。皮肤交给环境光的 NORMAL 另外拉平了
varying float v_soft;  // 明暗交界有多软
varying flat int v_part;  // 衣服是身上哪一块，见 人物造型.gd 的 wear

float tri(float x){return abs(fract(x)-.5)*2.;}

void vertex(){
	v_mat=int(COLOR.a*255.+.5);v_local=VERTEX;v_ln=NORMAL;v_open=1.;v_part=int(UV2.x+.5);
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
	if(v_mat==42){
		if(abs(UV2.y)>1.5){
			float k=max(length(MODEL_MATRIX[1].xyz)/length(MODEL_MATRIX[0].xyz)/.031,.02);
			VERTEX.y/=k;v_open=smoothstep(.16,.95,k);
		}else v_open=smoothstep(0.,.07,abs(fract(TIME*.23+fract(UV2.x)*7.)-.5));
	}
}

// 一道衣褶：从 a 到 b 越来越细，中间弯出去 bend。返回 0 到 1
float crease(vec2 p,vec2 a,vec2 b,float bend,float w,float f){
	vec2 d=b-a;float l=length(d),t=clamp(dot(p-a,d)/(l*l),0.,1.);
	vec2 q=a+d*t+vec2(-d.y,d.x)/l*bend*4.*t*(1.-t);
	float k=w*(1.-t)*smoothstep(-.02,.14,t);
	return smoothstep(f,-f,length(p-q)-k)*step(.0004,k);
}
// 布料上的褶子，按身上的部位画：胳肢窝和腰上的拉扯、胳膊肘和膝盖的横褶、裤裆、堆在脚面上的裤脚。
// 都用米做单位，x 是绕着身体的弧长，y 是高度；左右和前后各错开一点，免得像印上去的
float folds(int part,vec3 p){
	float turn=atan(p.x,-p.z),r=.17;vec2 q;
	if(part==1)q=vec2(turn,p.y);
	else if(part==2){r=.060;q=vec2(turn,-p.y*.38);}
	else if(part==3){r=.052;q=vec2(turn,-p.y*.38);}
	else if(part==4){r=.060;q=vec2(turn,p.y+.145);}
	else if(part==5){r=.052;q=vec2(turn,p.y+.10);}
	else if(part==6){r=.075;q=vec2(turn,p.y);}
	else{r=.062;q=vec2(turn,p.y);}
	float lean=sign(q.x),a=abs(q.x),back=step(1.571,a);
	a=back>.5?3.1416-a:a;
	vec2 c=vec2(a*r,q.y+.010*lean-.014*back);
	float f=length(fwidth(c))*.6+1e-5;
	if(f>.012)return 0.;  // 离远了看不清，省掉
	float s=0.;
	if(part==1){
		s=max(s,crease(c,vec2(.262,1.225),vec2(.150,1.165),-.010,.0085,f));
		s=max(s,crease(c,vec2(.262,1.180),vec2(.175,1.060),.012,.0090,f));
		s=max(s,crease(c,vec2(.262,1.105),vec2(.205,.985),.008,.0060,f));
		s=max(s,crease(c,vec2(.262,.930),vec2(.130,.985),-.010,.0075,f));
		s=max(s,crease(c,vec2(.250,.845),vec2(.165,.925),-.008,.0070,f));
		s=max(s,crease(c,vec2(.095+.02*back,.822),vec2(.120,.905),.006,.0060,f));
		s=max(s,crease(c,vec2(.045,.822),vec2(.055,.872),-.004,.0045,f));
	}else if(part==2||part==4){
		s=max(s,crease(c,vec2(.0,-.112),vec2(.075,-.085),-.008,.0075,f));
		s=max(s,crease(c,vec2(.094,-.132),vec2(.020,-.140),.007,.0065,f));
		s=max(s,crease(c,vec2(.094,-.040),vec2(.040,-.075),.005,.0055,f));
		s=max(s,crease(c,vec2(.0,.095),vec2(.060,.060),-.008,.0065,f));
	}else if(part==3||part==5){
		s=max(s,crease(c,vec2(.0,.118),vec2(.066,.092),-.007,.0070,f));
		s=max(s,crease(c,vec2(.082,.082),vec2(.020,.058),.006,.0060,f));
		s=max(s,crease(c,vec2(.0,-.070),vec2(.050,-.050),.005,.0055,f));
		s=max(s,crease(c,vec2(.082,-.090),vec2(.025,-.080),-.005,.0060,f));
	}else if(part==6){
		s=max(s,crease(c,vec2(.118,-.035),vec2(.020,-.085),-.010,.0080,f));
		s=max(s,crease(c,vec2(.118,-.085),vec2(.055,-.165),-.008,.0070,f));
		s=max(s,crease(c,vec2(.0,-.395),vec2(.080,-.370),-.007,.0065,f));
		s=max(s,crease(c,vec2(.105,-.345),vec2(.050,-.300),.006,.0060,f));
	}else{
		s=max(s,crease(c,vec2(.0,-.030),vec2(.070,-.055),.007,.0065,f));
		s=max(s,crease(c,vec2(.097,-.080),vec2(.035,-.110),-.006,.0060,f));
		s=max(s,crease(c,vec2(.0,-.292),vec2(.078,-.276),-.005,.0062,f));
		s=max(s,crease(c,vec2(.097,-.262),vec2(.022,-.250),.005,.0058,f));
		s=max(s,crease(c,vec2(.0,-.232),vec2(.055,-.205),-.005,.0050,f));
	}
	return s*smoothstep(.012,.007,f);
}

// 整只眼睛。返回颜色，a 是 0 的地方露出底下的脸
vec4 eye(vec2 p,vec3 tint,float kind,float side,float open){
	float u=p.x/.8,au=min(abs(u),1.),slim=kind>.5?1.:0.;
	float arch=sqrt(max(0.,1.-pow(au,2.6)));
	float base=mix(-.14,.06,clamp(u*.5+.5,0.,1.));
	float shut=base-.26-.20*(1.-au*au);
	float top=mix(shut,base+(.72-base)*arch,open),low=mix(shut-.02,base-(.70+base)*pow(arch,1.25),open);
	float f=fwidth(p.y)+1e-4,fx=fwidth(p.x)+1e-4;
	float bold=mix(.135+.080*u,.092+.03*u,slim);
	vec3 lash=mix(vec3(.018,.010,.016),tint*.06,.4);
	// 上睫毛，外眼角往上挑
	if(au<1.&&p.y>top-.035&&p.y<top+bold)return vec4(lash,1.);
	float w=(u-.86)/.36;
	if(w>0.&&w<1.&&slim<.5&&abs(p.y-(mix(shut+.1,base+.13,open)+.20*w))<.12*(1.-w))return vec4(lash,1.);
	if(au<1.&&p.y<top&&p.y>low){
		vec3 c=vec3(.90,.89,.93)*mix(.60,1.,smoothstep(top-.05,top-.30,p.y));
		vec2 q=(p-vec2(-.03,.06))/mix(vec2(.56,.79),vec2(.47,.72),slim);float r=length(q),e=fwidth(r)+1e-4;
		vec3 iris=tint*mix(1.25,.26,smoothstep(-.75,.55,q.y));
		iris+=tint*.9*smoothstep(.30,.0,length((q-vec2(0.,-.52))/vec2(1.5,.8)));   // 下半圈透亮
		iris*=.88+.24*smoothstep(.2,.8,tri(atan(q.x,q.y)*3.8))*smoothstep(.35,.7,r);  // 虹膜的放射纹
		iris=mix(iris,tint*.10,smoothstep(.80-e,.90+e,r));
		iris=mix(iris,tint*.05,smoothstep(.40+e,.36-e,length(q-vec2(0.,.05))));
		c=mix(c,iris,smoothstep(1.+e,1.-e,r));
		c*=mix(.55,1.,smoothstep(top-.06,top-.24,p.y));  // 眼皮落下的影子
		vec2 h=(p-vec2(.17*side,.30))/vec2(.155,.185);
		c=mix(c,vec3(1.),smoothstep(1.1,.9,length(h))*open);
		c=mix(c,vec3(1.),smoothstep(1.2,.8,length((p-vec2(-.20*side,-.27))/vec2(.075,.085)))*.9*open);
		return vec4(c,1.);
	}
	// 下眼线只画外侧，双眼皮一道浅褶
	if(au<.96&&u>mix(.05,-.5,slim)&&p.y<=low&&p.y>low-mix(.045,.03,slim))return vec4(mix(lash,vec3(.30,.10,.08),.45),1.);
	if(au<.80&&abs(p.y-(top+bold+.055+.03*u))<.016+f*.5&&open>.6&&kind<1.5)return vec4(.42,.17,.12,1.);
	return vec4(0.);
}

void fragment(){
	vec3 a=COLOR.rgb,em=vec3(0.);vec3 n=normalize(NORMAL);
	float face=clamp(dot(n,VIEW),0.,1.),rough=.85,spec=.12,metal=0.;
	v_turn=n;v_tint=vec3(.62,.66,.92);v_spec=0.;v_size=.5;v_soft=.035;
	if(v_mat==42){
		float kind=floor(UV2.x);vec4 e=eye(UV,a,kind,sign(UV2.y),v_open);
		if(e.a<.5)discard;
		a=e.rgb;v_soft=.4;v_tint=vec3(1.);
	}else if(v_mat==40){
		a=mix(a,vec3(1.,.70,.60),.34)*vec3(1.03,.945,.93);v_tint=vec3(1.,.50,.42);v_soft=.05;
		NORMAL=normalize(mix(n,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*.55+VIEW*.45,.65));  // 天光不在脸上分上下，免得像塑料
	}else if(v_mat==41){
		// 头顶一圈亮光，边缘带锯齿；发丝有细细的深浅
		vec3 l=normalize(v_ln);float turn=atan(v_local.x,v_local.z);
		float jag=.055*tri(turn*7.)+.035*tri(turn*17.+.3),sway=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).z*.22;
		float y=l.y+sway+jag,band=smoothstep(.40,.44,y)*smoothstep(.66,.60,y);
		float thread=tri(turn*46.+v_local.y*6.),near=clamp(1.-fwidth(turn)*60.,0.,1.);
		if(UV.x>.01){  // 一束头发：根部深、发梢亮，发丝顺着发束走
			a*=mix(.80,1.16,smoothstep(.05,.95,UV.x));
			float s=fract(UV.y)*8.,w=clamp(1.-fwidth(UV.y)*14.,0.,1.);
			a*=1.-.13*w*smoothstep(.80,.97,tri(s*.5+.12*sin(UV.x*5.)))*smoothstep(.02,.25,UV.x);
		}
		a=a*1.18+.006;
		a*=mix(1.,.88+.20*thread,near);
		a*=mix(.80,1.06,smoothstep(-.5,.7,l.y));
		a=mix(a,a*2.1+vec3(.055,.050,.062),band*.75);
		v_tint=vec3(.70,.58,.78);rough=.6;v_spec=.10;v_size=.62;
	}else if(v_mat==18){
		// 布：近看有斜纹，上亮下暗一点点
		vec2 q=abs(normalize(v_ln).x)>.7?v_local.zy:v_local.xy;
		float s=(q.x+q.y)*260.,k=clamp(1.-fwidth(s)*1.4,0.,1.);
		a*=1.+.10*(tri(s)-.5)*k;
		a*=mix(.90,1.04,smoothstep(-.6,.5,(INV_VIEW_MATRIX*vec4(n,0.)).y));  // 朝下的面沉一点
	}else if(v_mat==21){rough=.35;spec=.4;v_spec=.55;v_size=.80;}
	else if(v_mat==7||v_mat==29){
		float b=n.y*.5+.5;a*=mix(.55,1.45,smoothstep(.46,.50,b))*mix(1.,.72,smoothstep(.74,.78,b));
		rough=.4;spec=.5;v_spec=.8;v_size=.72;
	}else if(v_mat==11)em=a*mix(.5,1.6,lamp_night);
	if(v_part>0)a*=mix(vec3(1.),vec3(.62,.64,.76),folds(v_part,v_local));
	a*=1.-.10*climate.y*step(.5,abs(float(v_mat)-42.));
	if(v_mat!=40&&v_mat!=42)a*=mix(1.,.72,smoothstep(.40,.90,dot(a,vec3(.3,.55,.15))));  // 白衣服压一点，晒着太阳不泛光
	if(v_mat==40||v_mat==42)em+=a*day_sun*.16;  // 白天背着光时脸也透亮一点，不发灰
	ALBEDO=clamp(a,vec3(0.),vec3(1.));EMISSION=em;ROUGHNESS=rough;SPECULAR=spec;METALLIC=metal;
}

void light(){
	float nl=dot(v_turn,LIGHT);
	float lit=smoothstep(-v_soft,v_soft,nl-.10);
	float at=LIGHT_IS_DIRECTIONAL?smoothstep(.12,.70,ATTENUATION):ATTENUATION;
	vec3 edge=v_tint*smoothstep(-.55,.05,nl)*.42;
	vec3 power=LIGHT_COLOR*at/PI;
	DIFFUSE_LIGHT+=power*mix(edge,vec3(.86),lit);
	float rim=smoothstep(.62,.72,1.-clamp(dot(v_turn,VIEW),0.,1.))*smoothstep(.0,.35,nl);
	SPECULAR_LIGHT+=power*rim*.10;
	if(v_spec>0.){
		float h=clamp(dot(v_turn,normalize(LIGHT+VIEW)),0.,1.);
		SPECULAR_LIGHT+=power*v_spec*smoothstep(v_size+.155,v_size+.175,h)*lit*.5;
	}
}
