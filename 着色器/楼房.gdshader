shader_type spatial;
global uniform vec4 climate;
// 市区的楼：一个方块画出一栋楼，窗格、楼层都是算出来的。由 工具/市区.gd 批量摆放
// 实例颜色 = 墙色；实例数据 = (种类, 层高, 随机数, 晚上亮灯的比例)
// 种类：0 住宅 1 玻璃幕墙 2 临街商铺 3 平房 4 厂房 5 水泥（桥墩） 6 机关、学校、车站
// 近处画外墙砖、窗框、窗台、窗台下的水印、空调外机、窗帘和勒脚；远了这些细节平均掉，只剩深浅
#include "res://着色器/昼夜.gdshaderinc"
#include "res://着色器/细节.gdshaderinc"
global uniform vec4 weather_sky;
global uniform float lamp_night;
global uniform float city_lights;  // 夜越深，亮着的窗越少
varying vec3 v_p;
varying flat vec3 v_s;
varying vec3 v_n;
varying vec3 v_w;
varying vec3 v_wn;
varying flat vec4 v_i;
varying flat vec3 v_c;
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){
	v_s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	v_p=VERTEX*v_s;v_n=NORMAL;v_i=INSTANCE_CUSTOM;v_c=pow(COLOR.rgb,vec3(2.2))*.66;
	v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;v_wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}
// 一条边画得清就画，画不清就取平均
float bar(float x,float a,float b,float f){f=max(f,1e-4);return clamp((x-a)/f+.5,0.,1.)*clamp((b-x)/f+.5,0.,1.);}
void fragment(){
	int k=int(v_i.x+.5);float seed=v_i.z,H=v_s.y;vec3 a=v_c,em=vec3(0.);float gl=0.,dr=0.;
	bool side=abs(v_n.x)>abs(v_n.z);
	float W=side?v_s.z:v_s.x,u=(side?v_p.z:v_p.x)+W*.5,y=v_p.y;
	float face=side?(v_n.x>0.?1.:2.):(v_n.z>0.?3.:4.);
	float fh=v_i.y,bw=k==1?1.6:k==2?4.2:k==4?9.:k==6?3.9:3.4;
	float nb=max(1.,floor(W/bw)),cw=W/nb;vec2 g=vec2(u/W*nb,y/fh),fw=fwidth(g);vec2 id=floor(g),q=g-id;
	float far=clamp(max(fw.x,fw.y)*1.5-.55,0.,1.);
	float near=clamp(1.-max(fw.x*cw,fw.y*fh)*6.,0.,1.);  // 一个像素不到 17 厘米时才画小零件
	if(abs(v_n.y)>.4){  // 屋顶：防水卷材一幅一幅，有补丁和积水印
		if(k==3)a*=.78+.2*step(.5,fract(v_p.x/.4))*clamp(1.-fwidth(v_p.x)*3.,0.,1.);
		else{a=k==4?v_c:mix(vec3(.17,.165,.155),v_c,.25);
			vec2 t=dtiles(v_w.xz+seed*50.,vec2(1.,8.),.05,fwidth(v_w.x));a*=mix(.86,1.,t.x)*(.92+.16*t.y);}
		a=dwear(a,v_w,v_wn,1.,dr);
		a*=1.-.25*smoothstep(.6,.8,texture(detail_noise,v_w.xz*.05+seed).y);
		a=mix(a,vec3(.65,.72,.81),climate.w*.92);
	}else if(k==5||y>H*1.001){a*=.9;  // 桥墩、楼顶的机房
		a=dwear(a,v_w,v_wn,1.,dr);
		if(y>H*1.02&&H>88.&&k<2)em=vec3(1.,.04,.02)*6.*lamp_night*step(.5,fract(TIME*.55+seed))*step(H*1.04,y);  // 高楼顶上的红灯
	}else{
		float top=floor(H/fh+.01);
		vec2 x0=vec2(.20,.28),x1=vec2(.80,.80);
		if(k==1){x0=vec2(.05,.10);x1=vec2(.95,.97);}
		if(k==2&&id.y<.5){x0=vec2(.04,.04);x1=vec2(.96,.66);}
		if(k==4){x0=vec2(.15,.70);x1=vec2(.85,.88);}
		bool balcony=k==0&&face>2.5&&mod(id.x+floor(seed*7.),3.)<.5;
		if(balcony){x0=vec2(.03,.34);x1=vec2(.97,.90);}  // 封起来的阳台
		if(k==0&&face<2.5){x0.x=.34;x1.x=.62;}
		bool upper=id.y<top&&!(k==2&&id.y<.5);
		float n=bar(q.x,x0.x,x1.x,fw.x)*bar(q.y,x0.y,x1.y,fw.y);
		float win=mix(n,(x1.x-x0.x)*(x1.y-x0.y),far);
		if(id.y>=top)win=0.;
		// 墙面：住宅贴小块外墙砖，机关、车站挂石材板，厂房是压型钢板
		vec3 wall=a;
		if(k==0||k==2){vec2 t=drun(vec2(u,y),vec2(.24,.075),.008,fwidth(u));wall*=mix(.82,1.,t.x)*(.94+.1*t.y);}
		else if(k==6){vec2 t=dtiles(vec2(u,y),vec2(1.2,.6),.012,fwidth(u));wall*=mix(.80,1.,t.x)*(.93+.12*t.y);}
		else if(k==4)wall*=.86+.14*mix(step(.5,fract(u/.9)),.5,clamp(fwidth(u)*2.-.2,0.,1.));
		wall*=1.-.10*(1.-far)*bar(q.y,-.02,.05,fw.y);  // 楼层线
		wall=dwear(wall,v_w,v_wn,k==1?.4:1.,dr);
		// 窗台下面淌下来的灰印子
		if(k!=1&&upper){float below=(x0.y-q.y)*fh;
			float col=bar(q.x,x0.x+.03,x1.x-.03,fw.x),st=texture(detail_noise,vec2(u*1.7,y*.05)+seed).x;
			wall*=1.-.30*col*step(0.,below)*exp(-below/1.1)*smoothstep(.35,.75,st)*(1.-far);
			// 窗台：比窗宽一点的一条浅色水泥
			float sill=bar(q.x,x0.x-.025,x1.x+.025,fw.x)*bar(q.y,x0.y-.06/fh,x0.y,fw.y);
			wall=mix(wall,vec3(.42,.41,.38)*(.9+.2*st),sill*(1.-far)*.9);}
		// 勒脚：一层底下一圈深色石头
		if(k!=1&&k!=4)wall=mix(wall,v_c*.55*(.9+.15*texture(detail_noise,vec2(u,y)*.6).y),bar(y,-1.,.85,fwidth(y))*(1.-far));
		if(k!=1)wall*=mix(.80,1.,smoothstep(0.,2.5,y));
		float r=h21(id+vec2(face*37.+seed*911.,seed*531.));
		// 玻璃：屋里暗，挂窗帘的人家各有各的颜色，斜着看映出天色
		vec3 glass=(k==1?mix(vec3(.035,.060,.080),v_c*.35,.4):vec3(.030,.036,.042))*(.8+.4*mix(r,.5,far));
		if(k!=1){float cur=fract(r*53.1),cl=fract(r*17.3);
			vec3 cc=cl<.3?vec3(.36,.30,.22):cl<.55?vec3(.30,.33,.36):cl<.75?vec3(.32,.20,.17):vec3(.26,.30,.24);
			float wq=(q.x-x0.x)/(x1.x-x0.x);float drape=cur<.55?step(wq,.18+.3*cur)+step(.82-.3*cur,wq):step(cur,.7);
			glass=mix(glass,cc*(.8+.2*sin(wq*38.)*near),clamp(drape,0.,1.)*.7*(1.-far));}  // 褶子只在近处画，远了会闪
		float fres=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		glass+=(day_horizon*.35+day_zenith*.15)*(.2+.8*fres)*(k==1?1.:.45);
		// 窗框：铝合金一圈，住宅中间再加一根中梃
		float fx=.055/cw,fy=.055/fh;
		float inner=bar(q.x,x0.x+fx,x1.x-fx,fw.x)*bar(q.y,x0.y+fy,x1.y-fy,fw.y);
		if(k==0&&!balcony)inner*=1.-bar(q.x,(x0.x+x1.x)*.5-fx*.5,(x0.x+x1.x)*.5+fx*.5,fw.x);
		if(balcony)inner*=1.-bar(fract((q.x-x0.x)/(x1.x-x0.x)*3.),0.,.04,fw.x*3.);
		vec3 frame=k==1?vec3(.10,.11,.12):vec3(.55,.56,.55);
		float fm=n*(1.-inner)*(1.-far)*near;
		a=mix(wall,glass,win);a=mix(a,frame,fm);gl=win*(1.-fm*.6);
		// 空调外机：住宅朝南北的墙上，挂在窗边
		if(k==0&&face>2.5&&upper&&!balcony&&r>.45){
			float ac=bar(q.x,x1.x+.03,x1.x+.03+.85/cw,fw.x)*bar(q.y,x0.y-.02,x0.y+.55/fh,fw.y)*near;
			float grille=.8+.2*step(.5,fract(q.y*fh/.04));
			a=mix(a,vec3(.62,.62,.6)*grille,ac);gl*=1.-ac;}
		// 晚上：一户一户亮灯
		float part=(k==2&&id.y<.5?.75:v_i.w)*city_lights;
		float r2=h21(floor(g/vec2(3.,4.))+vec2(face*13.+seed*331.,seed*717.));  // 远了看不清一扇扇窗，就一小片一小片地有明有暗
		float on=mix(step(r,part),part*(r2*r2*1.5+.10),far);
		float w=fract(r*37.7);vec3 tint=mix(w<.62?vec3(1.,.66,.34):vec3(.86,.90,1.),vec3(.95,.76,.60),far);
		if(k==1)tint=mix(tint,vec3(.90,.92,1.),.5);
		em=tint*on*win*(1.-fm)*(.30+.55*mix(fract(r*91.3),.5,far))*lamp_night;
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
	// 下雨：墙面变深，玻璃更亮
	a=mix(a,a*.7,climate.y*.5*(1.-gl));
	ALBEDO=a;EMISSION=em;ROUGHNESS=clamp(mix(.92,.12,gl)+dr,.05,1.);SPECULAR=mix(.2,.55,gl);}
