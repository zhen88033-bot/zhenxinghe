shader_type spatial;
global uniform vec4 climate;
// 市区的楼：一个方块画出一栋楼，窗格、楼层都是算出来的。由 工具/市区.gd 批量摆放
// 实例颜色 = 墙色；实例数据 = (种类, 层高, 随机数, 晚上亮灯的比例)
// 种类：0 住宅 1 玻璃幕墙 2 临街商铺 3 平房 4 厂房 5 水泥（桥墩） 6 机关、学校、车站 7 大型商场
// 近处的片（见 脚本/市区近景.gd）换成 楼体.res：UV2.x 是部件编号，UV2.y 是第几个，位置、大小在 massing() 里按米算：
// 1 女儿墙 2 封阳台 3 屋顶机房、楼梯间 4 水箱 5 门头招牌 6 机关楼的中段 7 天线 8 高层屋顶的构架、写字楼屋顶的百叶围屏。开间、层数的算法与 脚本/市区近景.gd 同步（楼宽正好是整开间时，两边都加千分之一再取整，免得一边多一边少）
// 商场外墙的分格（中庭、广告、格栅）、写字楼的竖梃也与 脚本/市区近景.gd 同步，近处的立体零件正好扣在上面
// 玻璃后面有假的屋子：按视线往里推一个方盒子（room），店里看得见货架，办公室看得见灯盘，不真的摆东西
// 近处画外墙砖、窗框、窗台、窗台下的水印、窗帘和勒脚；远了这些细节平均掉，只剩深浅
#include "res://着色器/昼夜.gdshaderinc"
#include "res://着色器/地面.gdshaderinc"  // 要里面的 gtile（砖缝倒角）和 gbump（坡度换法线）
global uniform vec4 weather_sky;
global uniform float lamp_night;
global uniform vec4 blackout;  // 停电的一圈：x、z（市区坐标）、半径、黑了几成，见 供电所.gd
global uniform float lamp_real;
global uniform float town_light;
global uniform float city_lights;  // 夜越深，亮着的窗越少
varying vec3 v_p;
varying flat vec3 v_s;
varying vec3 v_n;
varying vec3 v_w;
varying vec3 v_wn;
varying flat vec4 v_i;
varying flat vec3 v_c;
varying flat int v_part;
varying float v_u;
varying flat vec3 v_cam;  // 镜头在楼的坐标里（米）
const float BAY=1.1;
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
// q 是单位方块上的点，返回楼里的位置（米）；这栋楼没有这个部件就缩成一个点
vec3 massing(int part,int n,vec3 q,vec3 S,vec4 d){
	int k=int(d.x+.5);float fh=d.y,fl=floor(S.y/max(fh,.1)+.01),H=S.y;vec3 c=vec3(0.),e=vec3(0.);
	if(fh<1.||!(k==0||k==1||k==2||k==6||k==7))return c;
	float s=(n%2)==0?1.:-1.;
	if(part==1){
		float h=k==1?1.5:.8;if(k==7)h=1.8;bool z=n<2;
		// 比外墙缩进 2 厘米：底商上头接着盖的住宅，侧墙和底商一样宽，不缩就两层皮贴在一起闪
		e=z?vec3(S.x-.04,h,.2):vec3(.2,h,S.z-.44);c=z?vec3(0.,H+h*.5,s*(S.z*.5-.12)):vec3(s*(S.x*.5-.12),H+h*.5,0.);
	}else if(part==2){
		float cols=max(1.,floor(S.x/3.4+.001)),cw=S.x/cols,col=mod(3.-mod(floor(d.z*7.),3.),3.)+3.*float(n/2);
		if(k!=0||fl<3.||col>=cols)return c;
		e=vec3(cw,(fl-1.)*fh-.04,BAY);c=vec3((col+.5)*cw-S.x*.5,fh+e.y*.5,s*(S.z+BAY)*.5);
	}else if(part==3){
		if(k==0&&H<40.){if(S.x<20.&&n>0)return c;e=vec3(3.2,2.6,min(5.,S.z*.6));c=vec3((float(n)-1.)*S.x*.33,0.,-S.z*.12);if(S.x<20.)c.x=0.;}
		else if(k==0){e=n==0?vec3(S.x*.42,4.6,S.z*.62):n==1?vec3(S.x*.2,2.8,S.z*.4):vec3(3.,2.4,3.);c=vec3(n==2?S.x*.36:0.,n==1?4.6:0.,0.);}
		else if(k==1){e=n==0?vec3(S.x*.7,4.4,S.z*.7):n==1?vec3(S.x*.44,3.4,S.z*.44):vec3(S.x*.2,2.,S.z*.2);c=vec3(0.,n==0?0.:n==1?4.4:7.8,0.);}
		else{e=n==0?vec3(4.,2.8,min(5.,S.z*.5)):n==1?vec3(2.6,1.6,1.8):vec3(5.,.7,.9);c=vec3((n==0?-.3:n==1?.1:.32)*S.x,0.,(n==0?-.15:.12)*S.z);}
		c.y+=H+e.y*.5-.02;
	}else if(part==4){
		if(k==1||H>40.||h21(vec2(float(n)*7.+1.,d.z*91.))<.4)return c;
		e=vec3(1.5,1.7,1.5);c=vec3((float(n)-1.5)*S.x*.24+2.6,H+.85,S.z*.2);
	}else if(part==5){
		if(k!=2)return c;bool z=n<2;
		e=z?vec3(S.x+.56,fh*.25,.28):vec3(.28,fh*.25,S.z);c=z?vec3(0.,fh*.825,s*(S.z*.5+.14)):vec3(s*(S.x*.5+.14),fh*.825,0.);
	}else if(part==6){
		if(k!=6||fl<3.)return c;
		float cols=max(1.,floor(S.x/3.9+.001)),cw=S.x/cols,a=floor((cols-3.)*.5);
		if(cols<8.)return c;
		e=vec3(cw*3.,H-fh+1.6,1.4);c=vec3((a+1.5)*cw-S.x*.5,fh+e.y*.5,s*(S.z+1.4)*.5);
	}else if(part==7){
		if(k>1||H<60.)return c;
		e=vec3(.24,9.,.24);c=vec3(0.,H+(k==1?9.8:7.4)+4.5,0.);
	}else if(part==8){
		if(k>1||H<40.||h21(vec2(d.z*57.,3.))<.3)return c;
		if(k==1){  // 四面百叶，把冷却塔、机房围在里头
			if(n>3)return c;bool z=n<2;
			e=z?vec3(S.x*.86,5.2,.2):vec3(.2,5.2,S.z*.86);c=z?vec3(0.,H+2.6,s*S.z*.43):vec3(s*S.x*.43,H+2.6,0.);
		}else if(n<4){bool z=n<2;  // 一圈横梁
			e=z?vec3(S.x,.55,.6):vec3(.6,.55,S.z-1.2);c=z?vec3(0.,H+3.9,s*(S.z*.5-.3)):vec3(s*(S.x*.5-.3),H+3.9,0.);
		}else{int j=(n-4)/2;  // 前后各四根柱子
			e=vec3(.45,3.7,.45);c=vec3((float(j)/3.-.5)*(S.x-.6),H+1.85,s*(S.z*.5-.3));}
	}
	return c+q*e;}
void vertex(){
	v_s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	v_cam=transpose(mat3(MODEL_MATRIX[0].xyz/v_s.x,MODEL_MATRIX[1].xyz/v_s.y,MODEL_MATRIX[2].xyz/v_s.z))*(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
	v_part=int(UV2.x+.5);v_u=UV.x;
	if(v_part>0)VERTEX=massing(v_part,int(UV2.y+.5),VERTEX,v_s,INSTANCE_CUSTOM)/v_s;
	v_p=VERTEX*v_s;v_n=NORMAL;v_i=INSTANCE_CUSTOM;v_c=pow(COLOR.rgb,vec3(2.2))*.66;
	v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;v_wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}
// 离一条线 d 米、线半宽 hw、一个像素 f 米：画得清就画，画不清按占多大比例变淡，period 是隔多远一条
float rib(float d,float hw,float period,float f){f=max(f,1e-4);return mix(clamp((hw-d)/f+.5,0.,1.)*min(1.,2.*hw/f),2.*hw/period,smoothstep(.25,.6,f/period));}
// 一条边画得清就画，画不清就取平均
float bar(float x,float a,float b,float f){f=max(f,1e-4);return clamp((x-a)/f+.5,0.,1.)*clamp((b-x)/f+.5,0.,1.);}
// 货架上一格一格的东西。c 是横着的位置，y 是离地多高，f 是这里一个像素多宽
vec3 goods(float c,float y,float h,float f){
	vec2 s=vec2(.17,.40),q=vec2(c,y)/s,id=floor(q);q-=id;float a=h21(id+h*91.),b=h21(id+h*37.+5.);
	vec3 t=a<.18?vec3(.55,.10,.06):a<.34?vec3(.62,.42,.08):a<.48?vec3(.10,.26,.44):a<.62?vec3(.14,.34,.16):a<.82?vec3(.60,.57,.50):vec3(.34,.16,.10);
	float box=step(.06,q.x)*step(q.x,.94)*step(.10,q.y)*step(q.y,.55+.33*b);
	vec3 r=mix(vec3(.10,.085,.07),t*(.75+.5*step(.3,q.y)*step(q.y,.42+.1*b)),box);
	r=mix(r,vec3(.55,.52,.46),step(q.y,.08));
	return mix(vec3(.26,.22,.17),r,clamp(1.5-f/.17*2.,0.,1.));}
// 玻璃后面的屋子。p 是玻璃上的点（离左墙、离地），r 是视线（横、竖、往里），S 是屋子宽、高、深，t0 0 住家 1 办公室、诊室 2 卖货的 3 吃饭的 4 服装、理发这类；w 是灯
vec4 room(vec2 p,vec3 r,vec3 S,int t0,float h,float f){
	r.x=abs(r.x)<1e-4?1e-4:r.x;r.y=abs(r.y)<1e-4?1e-4:r.y;
	float tx=(step(0.,r.x)*S.x-p.x)/r.x,ty=(step(0.,r.y)*S.y-p.y)/r.y,tz=S.z/r.z,t=min(tx,min(ty,tz));
	vec3 q=vec3(p,0.)+r*t,c;float lamp=0.;f*=1.+t*.6;
	vec3 wall=h<.35?vec3(.50,.45,.36):h<.6?vec3(.42,.46,.46):h<.8?vec3(.52,.50,.46):vec3(.40,.44,.36);
	if(t==ty){
		if(r.y>0.){c=vec3(.56);
			if(t0==0){lamp=smoothstep(.36,.30,length(q.xz-vec2(S.x*.5,S.z*.45)));}
			else{vec2 g=abs(fract(q.xz/vec2(2.4,1.8))-.5)*vec2(2.4,1.8);lamp=step(g.x,.62)*step(g.y,.17);}
			c+=lamp*.5;}
		else c=t0==0?vec3(.27,.17,.09)*(.85+.3*h21(vec2(floor(q.x/.13),h))):vec3(.38,.36,.33)*(.88+.12*step(.5,fract((floor(q.x/.6)+floor(q.z/.6))*.5)));
	}else{
		bool back=t==tz;float s=back?q.x:q.z,y=q.y;c=wall;
		if(t0==3){  // 半截木墙裙、一排菜单画、后厨的窗口
			vec2 g=abs(vec2(fract(s/1.15)-.5,y-1.75));c=mix(wall*1.05,vec3(.26,.15,.08)*(.85+.15*step(.08,fract(s/.4))),step(y,1.05));
			c=mix(c,h21(vec2(floor(s/1.15),h))<.5?vec3(.50,.14,.07):vec3(.52,.36,.12),step(max(g.x*1.15,g.y),.33));
			if(back){float w=step(abs(s-S.x*.5),.75)*step(abs(y-1.5),.45);c=mix(c,vec3(.55,.50,.42)*(1.-.5*step(y,1.3)),w);}
		}else if(t0==4){  // 挂衣服的横杆、镜子、一条灯槽
			float id=floor(s/.13),a=h21(vec2(id,h*17.));vec3 cloth=a<.25?vec3(.09,.10,.13):a<.45?vec3(.50,.46,.40):a<.6?vec3(.33,.10,.09):a<.8?vec3(.16,.22,.30):vec3(.36,.27,.18);
			c=wall*1.1;c=mix(c,mix(vec3(.24),cloth*(.7+.5*sin(fract(s/.13)*3.14)),clamp(1.5-f/.13*2.,0.,1.)),step(.62,y)*step(y,1.55+.12*a)*step(.2,fract(s/2.2)));
			c=mix(c,vec3(.55,.60,.62),step(abs(fract(s/2.2)-.1),.075)*step(.3,y)*step(y,2.));c+=vec3(.3,.26,.2)*step(abs(y-2.35),.05);
		}else if(t0==2){c=y<2.05?goods(s,y,h,f):wall*(1.05-.5*step(abs(y-2.3),.1));if(!back)c*=.85;}
		else if(t0==1){c=vec3(.50,.51,.50);c=mix(c,vec3(.24,.17,.11),back?step(abs(s-S.x*.7),.48)*step(y,2.1):0.);
			c=mix(c,vec3(.16,.24,.30),step(abs(s-S.x*.28),.7)*step(abs(y-1.6),.42)*step(.5,fract(h*7.)));}
		else{c=mix(c,vec3(.20,.12,.07),back?step(abs(s-S.x*(.25+.5*h)),.42)*step(y,2.05):0.);
			vec2 g=abs(vec2(s-S.x*(.78-.5*h),y-1.65));c=mix(c,mix(vec3(.16,.10,.06),vec3(.35,.42,.44)*(.6+h*.6),step(max(g.x*.8,g.y),.24)),step(max(g.x*.8,g.y),.30));
			c*=1.-.35*step(y,.1);}
	}
	// 屋子当中矮一截的东西：柜台、货堆、沙发、隔断
	float zm=t0==2?1.15:t0==1?2.2:t0==3?1.5:t0==4?1.8:2.6,hm=t0==2?.86:t0==1?1.15:t0==3?.76:t0==4?.95:.82;float tm=zm/r.z;
	if(tm<t){vec3 m=vec3(p,0.)+r*tm;float on=step(m.y,hm)*step(S.x*.14,m.x)*step(m.x,S.x*(t0==0?.72:.9));
		if(t0>=2)on*=step(.28,fract(m.x/1.9+h));
		if(t0==3)on*=max(step(hm-.05,m.y),step(abs(fract(m.x/1.9+h)-.64),.03));
		vec3 mc=t0==2?goods(m.x*1.2+7.,m.y,h+.3,f):t0==1?vec3(.22,.27,.30)*(1.+.7*step(hm-.06,m.y)):t0==3?vec3(.36,.22,.12):t0==4?vec3(.46,.42,.36)*(.8+.4*step(hm-.05,m.y)):wall.gbr*vec3(.62,.45,.42);
		c=mix(c,mc*1.1,on);lamp*=1.-on;q.z=mix(q.z,zm,on);}
	c*=mix(1.,.38,clamp(q.z/max(S.z,.1),0.,1.));
	return vec4(c,lamp);}
// 玻璃里映的天：天边到头顶的颜色、几团云，下半截是对面一溜高高低低的楼
vec3 mirror(vec3 d,float seed){
	float az=atan(d.x,d.z)*9.+seed*3.,hgt=.05+.17*h21(vec2(floor(az),3.))+.05*h21(vec2(floor(az*3.),5.));
	vec3 sky=mix(day_horizon,day_zenith,clamp(d.y*1.6,0.,1.));
	sky+=(day_horizon+day_sun*.03)*.45*smoothstep(.52,.72,dsm(d.xz/(abs(d.y)+.35)*.045+seed*.2).x)*smoothstep(.02,.3,d.y);
	vec3 town=day_horizon*(.24+.16*h21(vec2(floor(az),9.)));
	return mix(town,sky,smoothstep(hgt-.012,hgt+.012,d.y));}
void fragment(){
	float lamp=lamp_night*(1.-blackout.w*step(distance(v_w.xz,blackout.xy),blackout.z));
	int k=int(v_i.x+.5);float seed=v_i.z,H=v_s.y;vec3 a=v_c,em=vec3(0.);float gl=0.,dr=0.;
	float wrough=.92,wspec=.2;vec2 slope=vec2(0.);  // 墙面自己的光滑程度、反光和坡度：釉面砖亮一点，石材居中，涂料最哑
	bool side=abs(v_n.x)>abs(v_n.z);
	float W=side?v_s.z:v_s.x,u=(side?v_p.z:v_p.x)+W*.5,y=v_p.y;
	float face=side?(v_n.x>0.?1.:2.):(v_n.z>0.?3.:4.);
	bool ret=(v_part==2||v_part==6)&&side;  // 挑出来的部分的侧面
	if(ret){W=BAY;u=v_u*W;}
	float fh=v_i.y,bw=k==1?1.6:k==7?8.:k==2?4.2:k==4?9.:k==6?3.9:3.4;
	float nb=max(1.,floor(W/bw+.001)),cw=W/nb;vec2 g=vec2(u/W*nb,y/fh),fw=fwidth(g);vec2 id=floor(g),q=g-id;
	float far=clamp(max(fw.x,fw.y)*1.5-.55,0.,1.);
	float near=clamp(1.-max(fw.x*cw,fw.y*fh)*6.,0.,1.);  // 一个像素不到 17 厘米时才画小零件
	if(v_part==4){a=mix(vec3(.42,.44,.45),vec3(.10,.17,.30),step(.5,seed));a=dwear(a,v_w,v_wn,1.,dr);
	}else if(v_part==7){a=vec3(.30,.31,.32);em=vec3(1.,.04,.02)*6.*lamp*step(.5,fract(TIME*.55+seed))*step(H+13.,y);
	}else if(abs(v_n.y)>.4){  // 屋顶：防水卷材一幅一幅，有补丁和积水印
		if(k==3)a*=.78+.2*dstripe(v_p.x/.4,.5,fwidth(v_p.x)/.4);
		else{a=k==4?v_c:mix(vec3(.17,.165,.155),v_c,.25);
			vec2 t=dtiles(v_w.xz+seed*50.,vec2(1.,8.),.05,fwidth(v_w.x));a*=mix(.86,1.,t.x)*(.92+.16*t.y);}
		a=dwear(a,v_w,v_wn,1.,dr);
		a*=1.-.25*smoothstep(.6,.8,texture(detail_noise,v_w.xz*.05+seed).y);
		a=mix(a,vec3(.65,.72,.81),climate.w*.92);
	}else if(k==5||y>H*1.001){a*=v_part==1?1.:.9;  // 桥墩、楼顶的机房
		a=dwear(a,v_w,v_wn,1.,dr);
		if(k==1&&(v_part==3||v_part==8))a*=.62+.38*dstripe(y/.32,.35,fwidth(y)/.32);  // 设备层的百叶
		if(v_part==0&&y>H*1.02&&H>88.&&k<2)em=vec3(1.,.04,.02)*6.*lamp*step(.5,fract(TIME*.55+seed))*step(H*1.04,y);  // 高楼顶上的红灯
	}else{
		float top=floor(H/fh+.01);
		vec2 x0=vec2(.20,.28),x1=vec2(.80,.80);
		if(k==1){x0=vec2(.05,.10);x1=vec2(.95,.97);}
		if(k==2&&id.y<.5){x0=vec2(.04,.04);x1=vec2(.96,.66);}
		if(k==7){x0=vec2(.02,.03);x1=vec2(.98,id.y<.5?.80:.0);}  // 商场：一楼通长橱窗，楼上另画
		if(k==4){x0=vec2(.15,.70);x1=vec2(.85,.88);}
		bool balcony=k==0&&face>2.5&&mod(id.x+floor(seed*7.),3.)<.5||ret&&k==0;
		if(balcony){x0=vec2(.03,.34);x1=vec2(.97,.90);}  // 封起来的阳台
		if(k==0&&face<2.5&&!ret){x0.x=.34;x1.x=.62;}
		bool upper=id.y<top&&!(k==2&&id.y<.5);
		float n=bar(q.x,x0.x,x1.x,fw.x)*bar(q.y,x0.y,x1.y,fw.y);
		float win=mix(n,(x1.x-x0.x)*(x1.y-x0.y),far);
		if(id.y>=top||ret&&k==6)win=0.;
		// 墙面：住宅贴小块外墙砖，机关、车站挂石材板，厂房是压型钢板
		vec3 wall=a;
		if(k==0||k==2){vec2 t=drun(vec2(u,y),vec2(.24,.075),.008,fwidth(u));wall*=mix(.62,1.,t.x)*(.87+.24*t.y);}
		if(k==0&&H<=25.){  // 板楼：一层干挂石材，阳台上下连成一条刷深一号的涂料
			vec2 t=dtiles(vec2(u,y),vec2(1.1,.42),.018,fwidth(u));
			float band=face>2.5?step(mod(id.x+floor(seed*7.),3.),.5):0.;
			wall=mix(wall,wall*vec3(.74,.60,.50),band*step(fh,y));
			wall=mix(wall,v_c*vec3(.70,.66,.62)*mix(.62,1.,t.x)*(.86+.26*t.y),step(y,fh*.97));}
		if(k==0&&H>25.){  // 高层：底下三层干挂石材，往上刷涂料，隔几个开间一条深色竖带，顶上两层换浅色
			vec2 t=dtiles(vec2(u,y),vec2(.9,.6),.012,fwidth(u));
			vec3 stone=v_c*.62*mix(.72,1.,t.x)*(.90+.2*t.y);
			float band=face>2.5?step(mod(id.x+floor(seed*7.)+1.,3.),.5):0.;
			wall=mix(v_c*1.05,v_c*vec3(.60,.52,.47),band);
			wall=mix(wall,v_c*1.22,step(fh*(top-2.),y));
			wall*=1.-.22*bar(fract(y/(fh*3.)),0.,.03/fh,fwidth(y)/(fh*3.))*(1.-far);
			wall=mix(wall,stone,step(y,fh*3.));}
		else if(k==6){vec2 t=dtiles(vec2(u,y),vec2(1.2,.6),.012,fwidth(u));wall*=mix(.80,1.,t.x)*(.93+.12*t.y);}
		else if(k==4)wall*=.86+.14*dstripe(u/.9,.5,fwidth(u)/.9);
		wall*=1.-.10*(1.-far)*bar(q.y,-.02,.05,fw.y);  // 楼层线
		wall=dwear(wall,v_w,v_wn,k==1?.4:1.,dr);
		// 凹凸：砖缝、石板的倒角，每块贴得都有一点歪，涂料是细颗粒。远了 gtile 自己淡掉
		{float fu=max(fwidth(u),fwidth(y))+1e-4;vec2 p=vec2(u,y);vec4 s=texture(detail_noise,p*1.3+seed),s2=texture(detail_noise,p*.29+seed);
			bool stone=k==6||k==0&&y<(H>25.?fh*3.:fh*.97),small=k==2||k==0&&H<=25.&&!stone;
			if(small){vec4 t=gtile(p,vec2(.24,.075),.008,fu,true);float each=dfade(fu,.06);
				slope=t.zw*1.3+(vec2(t.y,fract(t.y*17.3))-.5)*.05*each+(s.xz-.5)*.06*dfade(fu,.03);wrough=.60+.16*(t.y-.5)*each+.25*(1.-t.x);wspec=.38;}
			else if(stone){vec4 t=gtile(p,k==6?vec2(1.2,.6):H>25.?vec2(.9,.6):vec2(1.1,.42),k==0&&H<=25.?.018:.012,fu,false);
				slope=t.zw*1.6+(vec2(t.y,fract(t.y*17.3))-.5)*.018+((s.xz-.5)*.20+(s2.xz-.5)*.06)*dfade(fu,.04);wrough=.72;wspec=.32;}
			else if(k==4){slope=vec2(sin(u/.9*6.2832)*.22*dfade(fu,.45),0.);wrough=.55;wspec=.45;}
			else if(k!=1&&k!=7)slope=((s.xz-.5)*.30+(s2.xz-.5)*.12)*dfade(fu,.05);
			wall*=1.+(s2.w-.5)*.16*dfade(fu,.12);}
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
		float ad=0.;vec3 adc=vec3(0.);
		vec3 rl=normalize(v_p-v_cam),view=vec3(side?rl.z:rl.x,rl.y,max(-dot(rl,vec3(side?sign(v_n.x):0.,0.,side?0.:sign(v_n.z))),.06));
		vec3 refl=reflect((INV_VIEW_MATRIX*vec4(-VIEW,0.)).xyz,normalize(v_wn));
		float fres=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		if(k==7&&id.y>.5&&id.y<top){  // 楼上是金属板，中庭一条玻璃幕墙，两边挂大幅广告
			vec2 t=dtiles(vec2(u,y),vec2(2.,1.3),.02,fwidth(u));wall=v_c*mix(.78,1.05,t.x)*(.94+.1*t.y);
			float mid=step(abs(u-W*.5),W*.13);
			float mull=(1.-dstripe(u/1.6+.04,.08,fwidth(u)/1.6)*dstripe(y/1.3+.04,.08,fwidth(y)/1.3))*(1.-clamp(fwidth(u)*2.-.4,0.,1.));
			// 中庭：玻璃后面是一层层的回廊
			vec3 at=vec3(.045,.065,.080);
			if(near>0.&&mid>.5){vec4 ro=room(vec2(u-W*.37,mod(y,fh)),view,vec3(W*.26,fh,11.),2,seed,fwidth(u));at=mix(at,ro.rgb*.42,near);em+=ro.rgb*near*(1.-mull)*(.10+.35*lamp)+vec3(1.,.9,.75)*ro.w*near*(1.-mull)*.5;}
			at=mix(at,mirror(refl,seed),.10+.75*fres);
			wall=mix(wall,mix(at,vec3(.30,.31,.32),mull),mid);gl=max(gl,mid*(1.-mull));
			// 中庭两边各分几格，一格广告、一格竖格栅轮着来
			float wing=W*.37,n0=max(1.,floor(wing/14.)),sw=wing/n0,uu=min(u,W-u),pid=floor(uu/sw),pq=uu-pid*sw;
			float hh=h21(vec2(pid+step(W*.5,u)*7.,face*7.+seed*91.));
			float in_y=step(fh*1.45,y)*step(y,H-fh*.75),in_x=(1.-mid)*step(1.8,pq)*step(pq,sw-1.8)*step(8.,sw);
			ad=in_x*in_y*step(mod(pid,2.),.5);
			vec3 c1=hh<.22?vec3(.42,.055,.05):hh<.42?vec3(.045,.13,.27):hh<.6?vec3(.50,.33,.08):hh<.8?vec3(.07,.22,.17):vec3(.30,.10,.20);
			vec2 ap=vec2((u<W*.5?pq:sw-pq)/sw,(y-fh*1.45)/(H-fh*2.2));  // 广告：渐变的底、两道大弧、一团光，字由近景挂上去
			adc=mix(c1*.55,c1*1.35,smoothstep(0.,1.,ap.y*.7+ap.x*.4));
			vec2 ac=vec2(ap.x*sw,ap.y*(H-fh*2.2));float ar=length(ac-vec2(sw*(.2+hh*.7),-sw*.25)),aw=fwidth(u)+.02;
			adc=mix(adc,c1.brg*.8+vec3(.18,.15,.10),smoothstep(aw,-aw,ar-sw*.62)*.75);
			adc=mix(adc,vec3(.66,.60,.48),smoothstep(aw,-aw,abs(ar-sw*.70)-.10));
			adc+=vec3(.30,.25,.16)*exp(-dot(ac-vec2(sw*.62,(H-fh*2.2)*.66),ac-vec2(sw*.62,(H-fh*2.2)*.66))/(sw*sw*.05));
			wall=mix(wall,adc,ad);
			float fin=in_x*in_y*step(.5,mod(pid,2.));
			wall=mix(wall,vec3(.30,.19,.11)*(.45+.75*dstripe(u/.6,.5,fwidth(u)/.6)),fin);
			em+=(adc*ad*1.4+vec3(1.,.8,.5)*mid*mix(.35,.05,near)+vec3(1.,.62,.30)*fin*.10*(1.-fract(y/fh)))*lamp*step(.25,city_lights);}
		if(k==7&&id.y<.5){float band=bar(q.y,.82,.97,fw.y);wall=mix(wall,vec3(.10,.10,.11),band);em+=vec3(1.,.72,.38)*bar(q.y,.80,.83,fw.y)*2.*lamp;}
		// 办公室三格共用同一间屋的开关和色温，百叶、玻璃倾角仍逐扇变化。
		vec2 unit_id=k==1?vec2(floor(id.x/3.),id.y):id;
		float unit_face=face;
		if(ret&&k==0){
			// 侧窗顶点在开间边界，取离这条边最近的阳台中心。
			float cols=max(1.,floor(v_s.x/3.4+.001));
			float first=mod(3.-mod(floor(seed*7.),3.),3.);
			unit_id.x=first+3.*round(((v_p.x/v_s.x+.5)*cols-.5-first)/3.);
			unit_face=v_p.z>0.?3.:4.;}
		float r=h21(unit_id+vec2(unit_face*37.+seed*911.,seed*531.));
		// 玻璃：屋里暗，挂窗帘的人家各有各的颜色，斜着看映出天色
		vec3 glass=(k==1?mix(vec3(.035,.060,.080),v_c*.35,.4):vec3(.030,.036,.042))*(.8+.4*mix(r,.5,far));
		vec3 inside=vec3(1.);  // 夜里开灯后屋里各处的明暗
		if(k==1){  // 写字楼：层间板后面不透，百叶拉下一截的、亮着灯盘的各有各的样子
			float spandrel=1.-bar(q.y,.24,.985,fw.y);
			if(near>0.){vec4 ro=room(vec2(mod(id.x,3.)*cw+q.x*cw,q.y*fh),view,vec3(cw*3.,fh,8.),1,h21(vec2(floor(id.x/3.),id.y)+seed*31.),fwidth(u));
				glass=mix(glass,ro.rgb*.20*(.7+v_c),near);inside=mix(vec3(.60),ro.rgb*1.12+ro.w*.85,near);}
			float bl=h21(id+vec2(seed*77.,face));
			float blind=step(.62,bl)*smoothstep(-fw.y,fw.y,q.y-1.+(bl-.62)*1.6)*(1.-far);
			float slat=.82+.18*dstripe(y/.05,.5,fwidth(y)/.05)*near;
			glass=mix(glass,vec3(.27,.27,.25)*slat,blind*.55);
			inside=mix(inside,vec3(.36)*slat,blind*.82);
			glass=mix(glass,v_c*.30,spandrel*.85);inside*=1.-spandrel*.8;}
		if(k!=1){float cur=fract(r*53.1),cl=fract(r*17.3);
			vec3 cc=cl<.3?vec3(.36,.30,.22):cl<.55?vec3(.30,.33,.36):cl<.75?vec3(.32,.20,.17):vec3(.26,.30,.24);
			float wq=(q.x-x0.x)/(x1.x-x0.x);float drape=cur<.55?step(wq,.18+.3*cur)+step(.82-.3*cur,wq):step(cur,.7);
			vec4 ro=vec4(0.);
			if(near>0.&&win>0.&&!ret){bool shop=(k==2||k==7)&&id.y<.5;
				ro=room(vec2(q.x*cw,q.y*fh),view,vec3(cw,shop?min(fh,3.4)+step(6.,cw)*1.2:fh,shop?6.:k==0?4.2:5.5),shop?2+int(mod(id.x+floor(seed*7.),3.)):(k==0?0:1),r,fwidth(u));
				glass=mix(glass,ro.rgb*(shop?.5:.26),near);
				if(shop){em+=(ro.rgb*.16+vec3(1.,.93,.82)*ro.w*.55)*near*n*(1.-lamp*.4);drape=0.;}
				inside=mix(vec3(.55),ro.rgb*(shop?1.15:1.9)+ro.w*.9,near);}
			else if((k==2||k==7)&&id.y<.5)drape=0.;
			if(k==0){
				// 窗帘挂在玻璃后，按米算褶距；斜看时由窗洞裁掉靠墙的部分。
				float span=(x1.x-x0.x)*cw,px=max(fw.x*cw,.001);
				float pos=wq*span+clamp(view.x/view.z,-2.,2.)*.16*near;
				float gap=cur<.55?.32-.30*cur:cur<.70?0.:.47;
				float edge=abs(pos-span*(.5+.12*(cl-.5)))-gap*span;
				float cloth=gap==0.?1.:smoothstep(-px,px,edge);
				float folds=.78+.22*sin(pos*34.+cl*12.)*(1.-smoothstep(.035,.10,px));
				float shade=.42+.58*smoothstep(0.,.34,(x1.y-q.y)*fh);
				shade*=.56+.44*smoothstep(0.,.22,min(wq,1.-wq)*span);
				glass=mix(glass,cc*folds,cloth*.88*(1.-far))*mix(1.,shade,near);
				inside=mix(inside,mix(vec3(.24),cc,.65)*folds,cloth);
				inside*=mix(1.,shade*(.68+.35*q.y),near);
			}else{
				glass=mix(glass,cc*(.8+.2*sin(wq*38.)*near),clamp(drape,0.,1.)*.86*(1.-far));
				inside=mix(inside,vec3(.75),clamp(drape,0.,1.));}}
		vec3 tilt=normalize(refl+(vec3(h21(id+seed),h21(id+seed+3.),h21(id+seed+9.))-.5)*.035*(1.-far));  // 每块玻璃装得都不那么平
		bool front=(k==2||k==7)&&id.y<.5;
		glass=mix(glass,mirror(tilt,seed)*(k==1?mix(vec3(1.),v_c*1.6,.45):vec3(1.)),k==1?.24+.66*fres:(front?.05:.10)+.62*fres);
		// 窗框：铝合金一圈，住宅中间再加一根中梃
		float fx=.055/cw,fy=.055/fh;
		float inner=bar(q.x,x0.x+fx,x1.x-fx,fw.x)*bar(q.y,x0.y+fy,x1.y-fy,fw.y);
		// 与市区近景的四分格深色阳台、三分格旧阳台和山墙单扇窗对应。
		bool modern=k==0&&H>25.&&int(floor(seed*65536.))%3!=0;
		if(k==0&&!balcony&&!side)inner*=1.-bar(q.x,.5-fx*.5,.5+fx*.5,fw.x);
		if(balcony&&!ret){
			float panes=modern?4.:3.;
			float dist=abs(fract(q.x*panes+.5)-.5)*cw/panes;
			inner*=1.-rib(dist,.026,cw/panes,fw.x*cw);}
		vec3 frame=k==1||modern&&!side?vec3(.08,.10,.12):vec3(.55,.56,.55);
		float fm=n*(1.-inner)*(1.-far)*near;
		glass*=1.-.5*(1.-far)*smoothstep(.30,.0,(x1.y-q.y)*fh)*float(k!=1);  // 玻璃缩在墙里，上沿有一条阴影
		slope*=1.-win;float ribs=0.;
		if(k==1&&v_part==0){  // 幕墙外面的竖梃、遮阳板、深框：近处立体零件正好盖在上面，远处靠这个不变成一片蓝
			int style=int(floor(seed*97.))%3;float du=abs(fract(g.x/3.+.5)-.5)*3.*cw,fu=fw.x*cw,fv=fw.y*fh;
			if(style==0)ribs=rib(du,.08,3.*cw,fu);
			else if(style==1)ribs=rib(abs(fract(g.y+.5)-.5)*fh,.16,fh,fv);
			else ribs=max(rib(du,.21,3.*cw,fu),rib(abs(fract((g.y-.05)/2.+.5)-.5)*2.*fh,.2,2.*fh,fv));
			ribs=max(ribs,rib(min(u,W-u),.35,W,fu));}
		a=mix(wall,glass,win);a=mix(a,frame,fm);gl=max(gl,win*(1.-fm*.6));
		a=mix(a,vec3(.56,.58,.58),ribs);gl*=1.-ribs;
		// 晚上：一户一户亮灯
		float part=((k==2||k==7)&&id.y<.5?.75:v_i.w)*city_lights;
		float r2=h21(floor(g/vec2(3.,4.))+vec2(face*13.+seed*331.,seed*717.));  // 远了看不清一扇扇窗，就一小片一小片地有明有暗
		float on=mix(step(r,part),part*(r2*r2*1.5+.10),far);
		float w=fract(r*37.7);vec3 tint=mix(w<.62?vec3(1.,.66,.34):vec3(.86,.90,1.),vec3(.95,.76,.60),far);
		if(k==1)tint=mix(tint,vec3(.90,.92,1.),.5);
		em+=tint*inside*on*win*(1.-fm)*(1.-ribs)*(.30+.55*mix(fract(r*91.3),.5,far))*lamp;
		if(k==2){  // 门头招牌
			float s=bar(q.y,.70,.95,fw.y)*step(y,fh),c=h21(vec2(floor(u/W*nb),seed*77.+face));
			vec3 sc=c<.2?vec3(.46,.045,.03):c<.34?vec3(.035,.10,.28):c<.48?vec3(.04,.19,.10):c<.6?vec3(.42,.20,.035):c<.72?vec3(.055,.05,.05):c<.86?vec3(.22,.115,.06):vec3(.05,.20,.24);
			sc*=.86+.14*dstripe(u/1.05,.03,fwidth(u)/1.05);  // 招牌是一块块铝塑板拼的
			float hour=weather_sky.w;
			// 沿街内景.business，背面 id.x 从铺面相反的一端数
			float shift=float((int(floor(seed*65536.))*73+int(id.x)*397)%1009)/1009.;
			float open=step(6.1+shift*3.,hour)*(1.-step(20.1+shift*3.6,hour));
			float shutter=win*step(y,fh)*(1.-open);
			a=mix(a,vec3(.13,.14,.16)*(.87+.13*cos(y*72.)*(1.-far)),shutter);
			em*=1.-shutter;
			a=mix(a,sc,s);slope*=1.-max(s,shutter);wrough=mix(wrough,.6,s);  // 招牌、卷帘门上没有砖缝
			float rim=bar(q.y,.72,.743,fw.y)+bar(q.y,.90,.925,fw.y);
			em+=(sc+.04)*s*(1.9+rim*4.)*lamp*open;}
		if(k==1&&seed>.45){  // 高楼顶上的灯带
			vec3 lc=seed<.65?vec3(1.,.62,.25):seed<.85?vec3(.35,.55,1.):vec3(1.,.25,.20);
			em+=lc*1.6*bar(y,H-1.6,H-.7,fwidth(y))*lamp*step(.3,city_lights);}
	}
	if(k!=3||v_i.w>.3)em+=a*vec3(1.,.66,.36)*mix(.30,mix(.07,.30,smoothstep(45.,80.,length(VERTEX))),lamp_real)*exp(-max(y,0.)/6.5)*lamp;  // 街灯映在墙脚
	// 天光遮蔽：街面窄，越靠近地面看见的天越少；挑出来的底面、女儿墙根、窗洞上沿更暗。只压天光，不压日光
	float ao=1.;
	if(k!=5){
		if(v_n.y<-.4)ao=.42;
		else if(v_n.y>.4){if(v_part==0&&k!=3&&k!=4)ao=mix(.55,1.,smoothstep(0.,1.6,min(v_s.x*.5-abs(v_p.x),v_s.z*.5-abs(v_p.z))-.2));}
		else{ao=mix(.62,1.,smoothstep(0.,clamp(H*.7,4.,16.),y));
			if(v_part==0&&k!=1&&k!=3&&k!=4)ao*=1.-.22*smoothstep(1.3,0.,H-y);}  // 檐口底下
	}
	AO=mix(1.,ao,town_light);
	// 下雨：墙面变深，玻璃更亮
	a=mix(a,a*.7,climate.y*.5*(1.-gl));
	vec2 sp=vec2((abs(v_n.x)>abs(v_n.z)?v_p.z:v_p.x),v_p.y),sx=dFdx(sp),sy=dFdy(sp);
	if(dot(slope,slope)>0.)NORMAL=gbump(normalize(NORMAL),VERTEX,slope,sx,sy);
	// 墙面的斑驳（dr）不能算到玻璃上，不然太阳的反光会碎成一片麻点
	ALBEDO=a;EMISSION=em;ROUGHNESS=clamp(mix(wrough+dr,.12,gl),.05,1.);SPECULAR=mix(wspec,.55,gl);}
