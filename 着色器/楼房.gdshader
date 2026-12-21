shader_type spatial;
global uniform vec4 climate;
// 市区的楼：一个方块画出一栋楼，窗格、楼层都是算出来的。由 工具/市区.gd 批量摆放
// 实例颜色 = 墙色；实例数据 = (种类, 层高, 随机数, 晚上亮灯的比例)
// 种类：0 住宅 1 玻璃幕墙 2 临街商铺 3 平房 4 厂房 5 水泥（桥墩） 6 机关、学校、车站
#include "res://着色器/昼夜.gdshaderinc"
global uniform vec4 weather_sky;
global uniform float lamp_night;
global uniform float city_lights;  // 夜越深，亮着的窗越少
varying vec3 v_p;
varying flat vec3 v_s;
varying vec3 v_n;
varying flat vec4 v_i;
varying flat vec3 v_c;
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){
	v_s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	v_p=VERTEX*v_s;v_n=NORMAL;v_i=INSTANCE_CUSTOM;v_c=pow(COLOR.rgb,vec3(2.2))*.66;}
// 一条边画得清就画，画不清就取平均
float bar(float x,float a,float b,float f){f=max(f,1e-4);return clamp((x-a)/f+.5,0.,1.)*clamp((b-x)/f+.5,0.,1.);}
void fragment(){
	int k=int(v_i.x+.5);float seed=v_i.z,H=v_s.y;vec3 a=v_c,em=vec3(0.);float gl=0.;
	bool side=abs(v_n.x)>abs(v_n.z);
	float W=side?v_s.z:v_s.x,u=(side?v_p.z:v_p.x)+W*.5,y=v_p.y;
	float face=side?(v_n.x>0.?1.:2.):(v_n.z>0.?3.:4.);
	float fh=v_i.y,bw=k==1?1.6:k==2?4.2:k==4?9.:k==6?3.9:3.4;
	float nb=max(1.,floor(W/bw));vec2 g=vec2(u/W*nb,y/fh),fw=fwidth(g);vec2 id=floor(g),q=g-id;
	float far=clamp(max(fw.x,fw.y)*1.5-.55,0.,1.);
	if(abs(v_n.y)>.4){  // 屋顶
		if(k==3)a*=.78+.2*step(.5,fract(v_p.x/.4))*clamp(1.-fwidth(v_p.x)*3.,0.,1.);
		else a=k==4?v_c:mix(vec3(.17,.165,.155),v_c,.25);
		a=mix(a,vec3(.65,.72,.81),climate.w*.92);
	}else if(k==5||y>H*1.001){a*=.9;  // 桥墩、楼顶的机房
		if(y>H*1.02&&H>88.&&k<2)em=vec3(1.,.04,.02)*6.*lamp_night*step(.5,fract(TIME*.55+seed))*step(H*1.04,y);  // 高楼顶上的红灯
	}else{
		float top=floor(H/fh+.01),shop=k==2?1.:0.;
		vec2 x0=vec2(.20,.28),x1=vec2(.80,.80);
		if(k==1){x0=vec2(.05,.10);x1=vec2(.95,.97);}
		if(k==2&&id.y<.5){x0=vec2(.04,.04);x1=vec2(.96,.66);}
		if(k==4){x0=vec2(.15,.70);x1=vec2(.85,.88);}
		if(k==0&&face>2.5&&mod(id.x+floor(seed*7.),3.)<.5){x0=vec2(.03,.34);x1=vec2(.97,.90);}  // 封起来的阳台
		if(k==0&&face<2.5){x0.x=.34;x1.x=.62;}
		float n=bar(q.x,x0.x,x1.x,fw.x)*bar(q.y,x0.y,x1.y,fw.y);
		float win=mix(n,(x1.x-x0.x)*(x1.y-x0.y),far);
		if(id.y>=top)win=0.;
		vec3 wall=a*(1.-.10*(1.-far)*bar(q.y,-.02,.05,fw.y));
		if(k==4)wall*=.86+.14*mix(step(.5,fract(u/.9)),.5,clamp(fwidth(u)*2.-.2,0.,1.));
		if(k!=1)wall*=mix(.80,1.,smoothstep(0.,2.5,y));
		float r=h21(id+vec2(face*37.+seed*911.,seed*531.));
		vec3 glass=(k==1?mix(vec3(.035,.060,.080),v_c*.35,.4):vec3(.030,.036,.042))*(.8+.4*mix(r,.5,far));
		a=mix(wall,glass,win);gl=win;
		// 晚上：一户一户亮灯
		float part=(k==2&&id.y<.5?.75:v_i.w)*city_lights;
		float r2=h21(floor(g/vec2(3.,4.))+vec2(face*13.+seed*331.,seed*717.));  // 远了看不清一扇扇窗，就一小片一小片地有明有暗
		float on=mix(step(r,part),part*(r2*r2*1.5+.10),far);
		float w=fract(r*37.7);vec3 tint=mix(w<.62?vec3(1.,.66,.34):vec3(.86,.90,1.),vec3(.95,.76,.60),far);
		if(k==1)tint=mix(tint,vec3(.90,.92,1.),.5);
		em=tint*on*win*(.30+.55*mix(fract(r*91.3),.5,far))*lamp_night;
		if(k==2){  // 门头招牌
			float s=bar(q.y,.70,.95,fw.y)*step(y,fh),c=h21(vec2(floor(u/W*nb),seed*77.+face));
			vec3 sc=c<.4?vec3(.62,.05,.03):c<.6?vec3(.04,.12,.42):c<.8?vec3(.05,.28,.12):vec3(.55,.36,.06);
			float hour=weather_sky.w;
			float open=smoothstep(6.+c*3.,6.2+c*3.,hour)*(1.-smoothstep(20.+c*3.6,20.2+c*3.6,hour));
			float shutter=win*step(y,fh)*(1.-open);
			a=mix(a,vec3(.13,.14,.16)*(.87+.13*cos(y*72.)*(1.-far)),shutter);
			em*=1.-shutter;
			a=mix(a,sc,s);
			float rim=bar(q.y,.72,.743,fw.y)+bar(q.y,.90,.925,fw.y);
			em+=(sc+.04)*s*(1.9+rim*4.)*lamp_night*open;}
		if(k==1&&seed>.45){  // 高楼顶上的灯带
			vec3 lc=seed<.65?vec3(1.,.62,.25):seed<.85?vec3(.35,.55,1.):vec3(1.,.25,.20);
			em+=lc*1.6*bar(y,H-1.6,H-.7,fwidth(y))*lamp_night*step(.3,city_lights);}
	}
	if(k!=3||v_i.w>.3)em+=a*vec3(1.,.60,.28)*.30*exp(-max(y,0.)/6.5)*lamp_night;  // 街灯映在墙脚
	ALBEDO=a;EMISSION=em;ROUGHNESS=mix(.92,.12,gl);SPECULAR=mix(.2,.55,gl);}
