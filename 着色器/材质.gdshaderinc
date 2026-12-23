// 农家院的程序化材质。顶点色 RGB 是底色，A 是材质编号：
// 0 普通 1 红砖 2 抹灰 3 瓦 4 土 5 木 6 木板 7 金属 8 叶 9 铺地砖 10 瓷砖 11 发光（UV.x 多亮，UV.y 是 1 就只在天黑后亮） 13 草 14 毛 15 水泥 16 菜地 17 大地 18 布 19 卷帘 20 远处房子的平面瓦（瓦垄用凹凸画）
// 楼房里的：21 烤漆、塑料、瓷 22 墙砖 60×30 23 地砖 80×80 24 灰木纹板 25 墙漆 26 屏幕（自己发光，不管白天黑夜）27 绗缝的被面 28 石英石台面 29 不锈钢、镜子
// 居民楼里的：41 拼装木地板 42 水磨石 43 楼道旧墙皮 44 墙裙漆（UV.y 是离地几成高）45 木皮 46 短绒地毯 47 透天光的毛玻璃（36–40 是老家的，画在 实体.gdshader）
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D village_mask : filter_linear_mipmap, repeat_disable, hint_default_black;  // 村庄图：到边界的距离，R 土巷 G 水泥路 B 踩实的土 A 村里
uniform vec4 village_rect = vec4(-600.0, -620.0, 1400.0, 1400.0);
uniform vec4 home_at = vec4(0.0, 0.0, 1.0, 0.0);  // 自家院子：共墙正中的位置，转角的余弦和正弦
uniform vec4 yard_rect = vec4(-20.0, -14.0, 18.0, 14.0);
// 实例变量全场只有一万六千多个名额，一个物件占一个。草木、布和大地不发光，引用前先 #define NO_GLOW，别占着
#ifdef NO_GLOW
const float glow = 1.0;
#else
instance uniform float glow = 1.0;
#endif
global uniform vec3 day_horizon;
global uniform float lamp_night;  // 1 点灯的时候，0 白天（灭了灯的窗是灰玻璃）
varying vec3 v_local;
varying vec3 v_lnormal;
varying vec3 v_world;
varying flat int v_mat;

float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
vec4 tn1(vec2 u,vec2 gx,vec2 gy){vec2 p=u*256.-.5,i=floor(p),f=p-i;f=f*f*(3.-2.*f);return textureGrad(noise_tex,(i+f+.5)/256.,gx,gy);}
vec4 tn(vec2 u){vec2 gx=dFdx(u),gy=dFdy(u);mat2 r=mat2(vec2(.8,.6),vec2(-.6,.8));
	return tn1(u,gx,gy)*.56+tn1(r*u*2.13+.37,gx*2.13,gy*2.13)*.29+tn1(u.yx*4.31+.71,gx.yx*4.3,gy.yx*4.3)*.15;}
// 凹凸：hx、hy 是高度在屏幕横竖方向上的变化
vec3 bump(vec3 N,vec3 P,float hx,float hy){vec3 dx=dFdx(P),dy=dFdy(P);vec3 r1=cross(dy,N),r2=cross(N,dx);float det=dot(dx,r1);
	vec3 g=sign(det)*(hx*r1+hy*r2);return normalize(abs(det)*N-g);}
// 平滑取一次噪声（gx、gy 是 uv 的屏幕变化）
vec4 sm(vec2 u,float k,vec2 gx,vec2 gy){return tn1(u*k+.7,gx*k,gy*k);}
// 圆疙瘩：羊毛卷、小石子。x 是到最近中心的距离，y 是这一粒的随机数
vec2 cell(vec2 p){vec2 i=floor(p),f=p-i;float d=9.,id=0.;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 g=vec2(float(x),float(y));
	float a=h21(i+g),b=h21(i+g+57.3);vec2 q=g+.5+.7*(vec2(a,b)-.5)-f;float e=dot(q,q);if(e<d){d=e;id=fract(a*7.1+b*3.7);}}return vec2(sqrt(d),id);}
vec2 bond(vec2 uv,vec2 s,float m,float f){vec2 q=uv/s;q.x+=.5*mod(floor(q.y),2.);vec2 id=floor(q),r=fract(q);
	vec2 mm=vec2(m)/s,fw=vec2(f)/s;vec2 e=smoothstep(mm*.3,mm+fw,r)*smoothstep(mm*.3,mm+fw,1.-r);
	float k=e.x*e.y,fd=clamp(max(fw.x,fw.y)*1.3-.15,0.,1.);return vec2(mix(k,.82,fd),mix(h21(id),.5,fd));}

// 对缝铺的砖：x 砖面 1 缝 0，y 这一块的随机数
vec2 tile(vec2 uv,vec2 s,float m,float f){vec2 q=uv/s,id=floor(q),r=(.5-abs(q-id-.5))*s;float d=min(r.x,r.y);
	float w=max(f,.0006);return vec2(mix(1.,clamp((d-m*.5)/w+.5,0.,1.),clamp(m/w,0.,1.)),h21(id+.5));}

// 拼装地板：12 厘米宽、1.2 米长，一行一行错开。x 板面 1 缝 0，y 这一块的随机数
vec2 board(vec2 uv,float f){float r=floor(uv.x/.12);return tile(vec2(uv.x,uv.y+h21(vec2(r,5.))*1.2),vec2(.12,1.2),.0016,f);}
// 水磨石：两层石子嵌在水泥浆里，远处化成一片匀色
vec3 chips(vec3 a,vec2 uv,float f){float k=clamp(1.5-f*230.,0.,1.);if(k<=0.)return a*.97;
	vec2 c=cell(uv*92.),d=cell(uv*187.+3.7);vec3 r=a;
	r=mix(r,a*mix(.42,1.32,fract(d.y*7.)),smoothstep(.36,.27,d.x)*.5);
	r=mix(r,c.y<.35?a*.40:(c.y<.72?a*1.30:a*vec3(.86,.62,.52)),smoothstep(.40,.31,c.x)*.55);return mix(a*.97,r,k);}

// 每种材质的高低起伏，单位米。q 是贴着表面的坐标（瓦用沿坡坐标）
float height(int m,vec2 q,vec2 gx,vec2 gy,float f){
	if(m==1)return bond(q,vec2(.25,.07),.011,f).x*.006+sm(q,.23,gx,gy).x*.0022+sm(q,.9,gx,gy).y*.0008;
	if(m==2)return sm(q,.05,gx,gy).x*.0035+sm(q,.31,gx,gy).y*.0008;
	if(m==3)return (1.-fract(q.y/.30))*.016+sm(q,.23,gx,gy).x*.0015;
	if(m==20)return (1.-fract(q.y/.30))*.014+cos(q.x/.2*6.2832)*.022;
	if(m==4)return sm(q,.04,gx,gy).x*.018+sm(q,.23,gx,gy).x*.006;
	if(m==5||m==6){float s=tn1(q*vec2(.5,.02),gx*vec2(.5,.02),gy*vec2(.5,.02)).x*.0016;
		if(m==6){float fr=fract(q.x/.13);s+=smoothstep(0.,.07+f/.13,fr)*smoothstep(0.,.07+f/.13,1.-fr)*.005;}return s;}
	if(m==7)return sm(q,.012,gx,gy).x*.002;
	if(m==9)return bond(q,vec2(.25,.125),.010,f).x*.005+sm(q,.23,gx,gy).x*.002+sm(q,.03,gx,gy).y*.004;
	if(m==10)return bond(q,vec2(.20,.10),.0035,f).x*.0015;
	if(m==13)return tn1(q*vec2(.5,.05)+q.yx*vec2(0.,.21),gx*vec2(.5,.05)+gx.yx*vec2(0.,.21),gy*vec2(.5,.05)+gy.yx*vec2(0.,.21)).x*.012+tn1(q*vec2(.02,.4),gx*vec2(.02,.4),gy*vec2(.02,.4)).y*.005;
	if(m==14){float a=cell(q*27.+sm(q,.06,gx,gy).xy*1.5).x;return (1.-a*a)*.011+sm(q,.03,gx,gy).x*.012;}
	if(m==15)return sm(q,.23,gx,gy).x*.0015+sm(q,.04,gx,gy).y*.003;
	if(m==16)return sm(q,.05,gx,gy).x*.030+sm(q,.17,gx,gy).x*.014;
	if(m==17)return sm(q,.035,gx,gy).x*.020+sm(q,.23,gx,gy).x*.005+sm(q,.011,gx,gy).y*.02;
	if(m==18)return sm(q,.05,gx,gy).x*.004+sin(q.x*900.)*sin(q.y*900.)*.0003*clamp(1.-f*700.,0.,1.);
	if(m==19)return sin(q.y/.085*6.283)*.006;
	if(m==22)return tile(q,vec2(.6,.3),.0035,f).x*.0016;
	if(m==25)return sm(q,.9,gx,gy).x*.0005;
	if(m==41)return board(q,f).x*.0009;
	if(m==43)return sm(q,.31,gx,gy).y*.0009+sm(q,.05,gx,gy).x*.0012;
	if(m==44)return sm(q,.31,gx,gy).y*.0006;
	if(m==46)return sm(q,1.3,gx,gy).x*.004+sm(q,.31,gx,gy).y*.002;
	if(m==27){vec2 c=q/.11;float s=mod(floor(c.x),2.)*2.-1.;return abs(sin((c.y*2.+s*fract(c.x)*1.6+sin(c.x*2.)*.3)*3.1416))*.0045;}
	return 0.;
}
void surface(int m,vec3 base,vec2 tuv,float dist,out vec3 a,out vec2 hd,out float gl,out vec3 em){
	a=base;hd=vec2(0.);gl=0.;em=vec3(0.);
	if(m==0||m==8)return; // 素色和叶片不使用下面的表面噪声
	vec3 an=abs(v_lnormal);vec2 uv=an.y>.6?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy);
	if(m==17)uv=v_world.xz;
	vec2 fwv=fwidth(uv);float f=max(fwv.x,fwv.y);
	vec4 nB=tn(uv*.0031),nM=tn(uv*.021+.3),nF=texture(noise_tex,uv*.23+.7);
	vec4 nS=texture(noise_tex,vec2(uv.x*.35,uv.y*.013)),nS2=texture(noise_tex,vec2(uv.x*.013,uv.y*.35));
	vec4 sk=texture(noise_tex,uv*vec2(.5,.05)+uv.yx*vec2(0.,.21));
	vec4 gM=tn(v_world.xz*.0019+.2);
	float flat_k=1.;
	float row=tuv.y/.30,frow=fwidth(row),fwx=fwidth(v_world.x);
	if(m==1){vec2 b=bond(uv,vec2(.25,.07),.011,f);vec3 br=a*(.62+.62*b.y)*(.8+.4*nM.x);br=mix(br,br*vec3(.72,.66,.70),step(.86,b.y)*.7);
		a=mix(vec3(.215,.195,.17)*(.7+.5*nF.y),br,b.x);a*=.78+.42*nB.x;}
	else if(m==2){a*=.80+.22*nB.x+.16*nM.y;float low=smoothstep(.75,.0,v_local.y+nM.x*.4);a=mix(a,a*vec3(.62,.54,.46),low*.7);}
	else if(m==3||m==20){float fr=fract(row),cl=floor(tuv.x/.2);float fd=clamp(frow*1.5-.2,0.,1.);
		float hh=h21(vec2(cl,floor(row)));a*=mix(.62+.6*hh,.92,fd)*(.75+.5*nB.y);a*=mix(mix(.32,1.,smoothstep(0.,.16,fr)),.88,fd);
		a=mix(a,vec3(.07,.08,.05),smoothstep(.60,.85,nM.z*.6+nB.z*.5)*.5);if(m==20)a*=mix(.62+.55*smoothstep(-1.,.4,cos(tuv.x/.2*6.2832)),.94,clamp(fwidth(tuv.x)*9.-.3,0.,1.));gl=.15;}
	else if(m==4){a*=.62+.5*nM.x+.28*nF.y;}
	else if(m==5){float fb=texture(noise_tex,uv*vec2(1.7,.06)).y;a=mix(vec3(dot(a,vec3(.3,.55,.15))),a,.84);a*=.66+.36*nS.x+.14*fb+.16*nM.y;a*=1.-.14*smoothstep(.66,.84,nS.z);gl=.15;}
	else if(m==6){float q=uv.x/.13,fr=fract(q),e=smoothstep(0.,.07+f/.13,fr)*smoothstep(0.,.07+f/.13,1.-fr);a*=(.6+.45*nS.x+.3*h21(vec2(floor(q),3.)))*mix(.25,1.,e);}
	else if(m==7){a*=.82+.3*nB.x;a=mix(a,vec3(.16,.07,.03),smoothstep(.66,.82,nM.x*.5+nB.y*.55)*.55);gl=.6;}
	else if(m==9){vec2 b=bond(uv,vec2(.25,.125),.010,f);a=mix(vec3(.10,.085,.07),a*(.6+.6*b.y)*(.75+.5*nM.x),b.x);a=mix(a,vec3(.16,.125,.09),smoothstep(.5,.75,nB.x*.6+nM.y*.4)*.6);gl=.1;}
	else if(m==10){vec2 b=bond(uv,vec2(.20,.10),.0035,f);a=mix(vec3(.50,.475,.43),a*(.92+.12*b.y),b.x);a*=.86+.2*nB.x;a=mix(a,a*vec3(.66,.57,.47),smoothstep(.95,.1,v_local.y+nM.x*.3)*.55);gl=.75*b.x;}
	else if(m==11){em=a*tuv.x*glow*(tuv.y>.5?lamp_night:1.);a=mix(vec3(.13,.135,.14),a*.3,lamp_night);gl=.9*(1.-lamp_night);}
	else if(m==13){float s=max(nS.x,nS2.y);a*=.45+.75*sk.x*sk.x+.45*s*s;
		a=mix(a,vec3(.31,.185,.045)*(.4+2.*a.g),climate.z*.76);}
	else if(m==14){vec2 ce=cell(uv*27.+tn1(uv*.06+.7,fwv.x*vec2(.06,0.),fwv.y*vec2(0.,.06)).xy*1.5);a*=mix(1.08-.50*ce.x*ce.x,.9,clamp(f*60.,0.,1.))*(.82+.3*nM.x);}
	else if(m==15){a*=.80+.20*nM.x+.2*nB.y;a*=1.-.10*smoothstep(.55,.75,nF.y);gl=.1;}
	else if(m==16){a*=.55+.6*nM.x+.35*nF.x;}
	else if(m==17){vec3 wg=v_world;vec2 w=wg.xz;
		// 院子：踩实的土，墙根潮，散着小石子
		vec3 dirt=vec3(.215,.160,.108)*(.66+.34*nB.x+.24*nM.x+.14*nF.x);
		dirt=mix(dirt,vec3(.255,.205,.150)*(.82+.25*nF.y),smoothstep(.40,.72,nM.z)*.28);
		vec2 hw=w-home_at.xy;hw=vec2(dot(hw,home_at.zw),dot(hw,vec2(-home_at.w,home_at.z)));
		vec2 ed=min(hw-yard_rect.xy,yard_rect.zw-hw);float rim=min(min(ed.x,ed.y),abs(hw.x));
		vec2 pb=vec2(0.);
		if(f*70.<1.3&&nM.w>.42)pb=cell(w*19.+nF.xy*.5);float peb=step(.86,pb.y)*smoothstep(.30,.20,pb.x/(.2+fract(pb.y*37.)))*smoothstep(.42,.62,nM.w)*clamp(1.3-f*70.,0.,1.);
		bool yard=ed.x>0.&&ed.y>0.;
		vec3 yd=dirt*mix(.66,1.,smoothstep(.1,1.5,rim+(nM.x-.5)*1.4));
		yd=mix(yd,vec3(.060,.072,.030)*(.6+.8*nF.x),smoothstep(.75,.15,rim+(nM.y-.45)*1.6)*.55);
		// 草地
		float bl=.5+.5*sk.x;vec3 grass=mix(vec3(.046,.070,.024),vec3(.120,.112,.046),smoothstep(.3,.7,gM.y))*(.50+.45*nM.x+.40*nF.y*bl);
		grass=mix(grass,dirt*.62,smoothstep(.56,.74,gM.x*.55+nM.z*.5)*.55);
		float straw=smoothstep(.39,.65,nB.z*.62+nM.w*.38);
		grass=mix(grass,vec3(.19,.124,.038)*(.64+.62*nF.y),climate.z*(.48+.45*straw));
		grass*=1.+(max(sk.y,nS2.z)-.62)*.5*clamp(1.-f*9.,0.,1.);
		// 田：东西向的长条田，各有各的庄稼，田埂长草
		vec2 fw=w+(gM.zw-.5)*9.;vec2 cs=vec2(190.,27.);fw.x+=h21(vec2(floor(fw.y/cs.y+.5),7.))*190.;vec2 fi=floor(fw/cs+.5),fp=(fract(fw/cs+.5)-.5)*cs;float fh=h21(fi+3.);
		vec3 fl=fh<.30?vec3(.048,.078,.026):fh<.55?vec3(.128,.108,.050):fh<.78?vec3(.098,.070,.044):vec3(.066,.084,.038);
		float rx=h21(fi+11.)<.12?w.x:w.y,rf=fwidth(rx);float rows=sin(rx*7.5+nM.x*1.2)*clamp(1.-rf*2.2,0.,1.);
		fl*=.74+.30*rows+.22*(nM.x-.5)+.34*gM.x;
		fl=mix(fl,fl*vec3(1.8,1.12,.72),climate.z*(.42+.58*straw));
		vec2 be=cs*.5-abs(fp);fl=mix(fl,vec3(.030,.044,.018)*(.6+.8*nM.y),smoothstep(1.9,.7,min(be.x,be.y)+(nM.y-.5)*1.1)*.8);
		fl=mix(fl,grass*.8,1.-smoothstep(.25,.95,min(be.x,be.y)+(nF.z-.5)*.28));
		vec4 mk=(texture(village_mask,(w-village_rect.xy)/village_rect.zw)-.5)*16.;
		vec2 mo=abs((w-village_rect.xy)/village_rect.zw-.5);if(max(mo.x,mo.y)>.499)mk=vec4(-8.);  // 村庄图以外没有村路，不然边上的路会一直拖出去
		float field=1.-smoothstep(-3.,1.5,mk.a+(nM.x-.5)*5.);
		// 土巷：两道车辙，中间一溜草
		float road=smoothstep(-.7,.6,mk.r+(nM.x-.5)*1.3+(nF.x-.5)*.5);
		float rut=smoothstep(.42,.05,abs(mk.r-.85+(nM.y-.5)*.18));float mid=smoothstep(1.2,1.65,mk.r+(nF.y-.5)*.5)*smoothstep(.36,.62,nM.z);
		vec3 rc3=mix(dirt*(1.02-.20*rut),grass*1.1,mid*.8);
		float soil=smoothstep(-.9,.8,mk.b+(nM.x-.5)*2.4)*mix(.30,1.,smoothstep(.36,.54,nB.y*.45+nM.z*.35+gM.x*.2));  // 院里空地也会长草
		vec3 wild=mix(mix(grass,fl,clamp(field,0.,1.)),dirt*.92,soil*.92);
		// 水泥路：浅灰，有裂缝和潮印，边上盖着土
		float pave=smoothstep(-.10,.14,mk.g+(nF.x-.5)*.16+(nM.y-.5)*.5);
		vec3 cem=vec3(.150,.146,.137)*(.74+.26*nB.x+.16*nM.x+.12*nF.y);
		cem*=1.-.45*smoothstep(.030,.004,abs(nM.z-.5))*smoothstep(.45,.62,nB.y)*clamp(1.4-f*40.,0.,1.);
		cem=mix(cem,dirt*.85,smoothstep(1.1,.0,mk.g+(nM.w-.5)*1.2)*.6);
		a=yard?yd:mix(mix(wild,rc3,road),cem,pave);flat_k=yard?1.:1.-.85*pave;
		float pk=yard?1.:max(road,soil)*.9*(1.-pave);a=mix(a,vec3(.25,.22,.185)*(.5+.8*fract(pb.y*91.)),peb*pk*.7);}
	else if(m==18){a*=.84+.10*nF.x+.2*nM.x;}
	else if(m==19){float q=uv.y/.085,fd=clamp(f/.085*1.4-.2,0.,1.);a*=mix(.72+.32*sin(q*6.283),.8,fd)*(.8+.3*nB.x);gl=.5;}
	else if(m==21){a*=.97+.05*nM.x;gl=.85;}
	else if(m==22){vec2 b=tile(uv,vec2(.6,.3),.0035,f);float vein=smoothstep(.10,.0,abs(nM.x-.5+(nF.y-.5)*.25));a*=.90+.10*nM.y+.05*b.y+.06*nF.x;a=mix(a,a*vec3(.90,.87,.83),vein*.5);a=mix(a*vec3(.60,.56,.50),a,b.x);gl=.88*b.x;}
	else if(m==23){vec2 b=tile(uv,vec2(.8),.003,f);a*=.93+.08*nM.x+.04*b.y+.03*nF.x;a=mix(a*vec3(.34,.30,.26),a,b.x);gl=.92*b.x;}
	else if(m==24){float g1=texture(noise_tex,vec2(uv.x*1.6,uv.y*.05)).x,g2=texture(noise_tex,vec2(uv.x*.5,uv.y*.02)+.4).y;a*=.72+.34*g1+.24*g2;gl=.35;}
	else if(m==25){a*=.965+.05*nM.x;gl=.08;}
	else if(m==26){em=a*tuv.x;a*=.1;gl=.8;}
	else if(m==27){a*=.90+.16*nM.x;}
	else if(m==28){a*=.93+.12*nF.x;a=mix(a,a*.72,smoothstep(.66,.74,texture(noise_tex,uv*1.7).y)*clamp(1.-f*220.,0.,1.));gl=.7;}
	else if(m==29){gl=1.05;}
	else if(m==41){vec2 b=board(uv,f);float g1=texture(noise_tex,vec2(uv.x*.9,uv.y*.035)+b.y*3.7).x,g2=texture(noise_tex,vec2(uv.x*3.1,uv.y*.09)+b.y*5.1).y;
		a*=(.80+.20*b.y)*(.78+.26*g1+.16*g2);a=mix(a*.38,a,b.x);gl=(.52+.10*nM.y)*b.x;}
	else if(m==42){a=chips(a,uv,f)*(.84+.16*nB.x+.10*nM.x);a=mix(a,a*vec3(.72,.68,.62),smoothstep(.52,.76,nB.y*.6+nM.z*.4)*.5);
		vec2 j=tile(uv,vec2(1.),.004,f);a=mix(a*.45,a,j.x);gl=.55*(.7+.4*nM.y)*j.x;}
	else if(m==43){  // 旧墙皮：滚筒刷的白灰，蹭脏的一带、细裂纹
		a*=.93+.05*nB.x+.04*nM.y;float rub=smoothstep(.9,1.3,v_local.y)*smoothstep(1.9,1.35,v_local.y);
		a=mix(a,a*vec3(.80,.77,.72),smoothstep(.50,.72,nM.x*.6+sk.x*.4)*(.18+.45*rub)*step(an.y,.6));
		a*=1.-.35*smoothstep(.010,.002,abs(nM.z-.5))*smoothstep(.60,.72,nB.z);gl=.05;}
	else if(m==44){  // 墙裙漆：半亮，靠地磕掉几块露出灰底，上沿一道深线
		a*=.92+.08*nM.x+.05*nF.y;float hh=tuv.y;float chip=smoothstep(.70,.73,nM.y*.62+nF.x*.38+.13*smoothstep(.45,.0,hh));
		a=mix(a,vec3(.50,.49,.45)*(.8+.3*nF.z),chip);a=mix(a,a*vec3(.62,.58,.52),smoothstep(.28,.0,hh+nM.w*.12)*.6);
		a*=1.-.45*smoothstep(.972,.980,hh);gl=.55*(1.-chip);}
	else if(m==45){float g1=texture(noise_tex,vec2(uv.x*1.1,uv.y*.045)).x,g2=texture(noise_tex,vec2(uv.x*4.3,uv.y*.11)+.4).y;a*=.80+.20*g1+.13*g2+.05*nM.x;gl=.42;}
	else if(m==46){float p=clamp(1.4-f*110.,0.,1.);a*=.88+.12*nM.x+.10*nB.y;a*=mix(1.,.66+.62*texture(noise_tex,uv*1.9).x,p);}
	else if(m==47){vec3 sky=day_horizon*.62+vec3(.004,.006,.010);em=sky*a*(.80+.20*nM.x)*(.86+.24*texture(noise_tex,uv*1.3).x);a*=.25;gl=.5;}
	float k=clamp(1.6-f*(m==20||m==3?14.:55.),0.,1.);
	if(k>0.&&m!=0&&m!=8&&m!=11){
		vec2 q=m==3||m==20?tuv:uv,gx=dFdx(q),gy=dFdy(q);float e=max(.0012,.6*max(length(gx),length(gy)));
		float h0=height(m,q,gx,gy,f);vec2 g=clamp(vec2(height(m,q+vec2(e,0.),gx,gy,f)-h0,height(m,q+vec2(0.,e),gx,gy,f)-h0)/e,-1.4,1.4)*k;
		hd=vec2(dot(g,gx),dot(g,gy))*flat_k;}
}
