// 农家院的程序化材质。顶点色 RGB 是底色，A 是材质编号：
// 0 普通 1 红砖 2 抹灰 3 瓦 4 土 5 木 6 木板 7 金属 8 叶 9 铺地砖 10 瓷砖 11 发光 13 草 14 毛 15 水泥 16 菜地 17 大地 18 布 19 卷帘
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 yard_rect = vec4(-20.0, -14.0, 18.0, 14.0);
instance uniform float glow = 1.0;
varying vec3 v_local;
varying vec3 v_lnormal;
varying vec3 v_world;
varying flat int v_mat;

float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
vec4 tn1(vec2 u,vec2 gx,vec2 gy){vec2 p=u*256.-.5,i=floor(p),f=p-i;f=f*f*(3.-2.*f);return textureGrad(noise_tex,(i+f+.5)/256.,gx,gy);}
vec4 tn(vec2 u){vec2 gx=dFdx(u),gy=dFdy(u);mat2 r=mat2(vec2(.8,.6),vec2(-.6,.8));
	return tn1(u,gx,gy)*.56+tn1(r*u*2.13+.37,gx*2.13,gy*2.13)*.29+tn1(u.yx*4.31+.71,gx.yx*4.3,gy.yx*4.3)*.15;}
vec3 bump(vec3 N,vec3 P,float h){vec3 dx=dFdx(P),dy=dFdy(P);vec3 r1=cross(dy,N),r2=cross(N,dx);float det=dot(dx,r1);
	vec3 g=sign(det)*(dFdx(h)*r1+dFdy(h)*r2);return normalize(abs(det)*N-g);}
vec2 bond(vec2 uv,vec2 s,float m,float f){vec2 q=uv/s;q.x+=.5*mod(floor(q.y),2.);vec2 id=floor(q),r=fract(q);
	vec2 mm=vec2(m)/s,fw=vec2(f)/s;vec2 e=smoothstep(mm*.3,mm+fw,r)*smoothstep(mm*.3,mm+fw,1.-r);
	float k=e.x*e.y,fd=clamp(max(fw.x,fw.y)*1.3-.15,0.,1.);return vec2(mix(k,.82,fd),mix(h21(id),.5,fd));}

void surface(int m,vec3 base,vec2 tuv,float dist,out vec3 a,out float h,out float gl,out vec3 em){
	a=base;h=0.;gl=0.;em=vec3(0.);
	vec3 an=abs(v_lnormal);vec2 uv=an.y>.6?v_local.xz:(an.x>an.z?v_local.zy:v_local.xy);
	if(m==17)uv=v_world.xz;
	vec2 fwv=fwidth(uv);float f=max(fwv.x,fwv.y);
	vec4 nB=tn(uv*.0031),nM=tn(uv*.021+.3),nF=texture(noise_tex,uv*.23+.7);
	vec4 nS=texture(noise_tex,vec2(uv.x*.35,uv.y*.013)),nS2=texture(noise_tex,vec2(uv.x*.013,uv.y*.35));
	vec4 sk=texture(noise_tex,uv*vec2(.5,.05)+uv.yx*vec2(0.,.21));
	vec4 gM=tn(v_world.xz*.0019+.2);
	float row=tuv.y/.30,frow=fwidth(row),fwx=fwidth(v_world.x);
	if(m==1){vec2 b=bond(uv,vec2(.25,.07),.011,f);vec3 br=a*(.62+.62*b.y)*(.8+.4*nM.x);br=mix(br,br*vec3(.72,.66,.70),step(.86,b.y)*.7);
		a=mix(vec3(.215,.195,.17)*(.7+.5*nF.y),br,b.x);a*=.78+.42*nB.x;h=b.x*.006+nF.x*.002;}
	else if(m==2){a*=.80+.22*nB.x+.16*nM.y;float low=smoothstep(.75,.0,v_local.y+nM.x*.4);a=mix(a,a*vec3(.62,.54,.46),low*.7);h=nF.x*.001+nM.x*.002;}
	else if(m==3){float fr=fract(row),cl=floor(tuv.x/.2);float fd=clamp(frow*1.5-.2,0.,1.);
		float hh=h21(vec2(cl,floor(row)));a*=mix(.62+.6*hh,.92,fd)*(.75+.5*nB.y);a*=mix(mix(.32,1.,smoothstep(0.,.16,fr)),.88,fd);
		a=mix(a,vec3(.07,.08,.05),smoothstep(.60,.85,nM.z*.6+nB.z*.5)*.5);h=(1.-fr)*.016*(1.-fd)+nF.x*.0015;gl=.15;}
	else if(m==4){a*=.62+.5*nM.x+.28*nF.y;h=nM.x*.02+nF.x*.006;}
	else if(m==5){a*=.58+.6*nS.x+.25*nM.y;h=nS.x*.003;gl=.15;}
	else if(m==6){float q=uv.x/.13,fr=fract(q),e=smoothstep(0.,.07+f/.13,fr)*smoothstep(0.,.07+f/.13,1.-fr);a*=(.6+.45*nS.x+.3*h21(vec2(floor(q),3.)))*mix(.25,1.,e);h=e*.005+nS.x*.003;}
	else if(m==7){a*=.82+.3*nB.x;a=mix(a,vec3(.16,.07,.03),smoothstep(.66,.82,nM.x*.5+nB.y*.55)*.55);gl=.6;h=nB.x*.002;}
	else if(m==9){vec2 b=bond(uv,vec2(.25,.125),.010,f);a=mix(vec3(.10,.085,.07),a*(.6+.6*b.y)*(.75+.5*nM.x),b.x);a=mix(a,vec3(.16,.125,.09),smoothstep(.5,.75,nB.x*.6+nM.y*.4)*.6);h=b.x*.005+nF.x*.002;gl=.1;}
	else if(m==10){vec2 b=bond(uv,vec2(.20,.10),.0035,f);a=mix(vec3(.50,.475,.43),a*(.92+.12*b.y),b.x);a*=.86+.2*nB.x;a=mix(a,a*vec3(.66,.57,.47),smoothstep(.95,.1,v_local.y+nM.x*.3)*.55);h=b.x*.0015;gl=.75*b.x;}
	else if(m==11){em=a*tuv.x*glow;a*=.3;}
	else if(m==13){float s=max(nS.x,nS2.y);a*=.45+.75*sk.x*sk.x+.45*s*s;h=sk.x*.014+s*.008;}
	else if(m==14){a*=.75+.95*nF.x*nM.x;h=nF.x*.012+nM.x*.014;}
	else if(m==15){a*=.78+.24*nM.x+.2*nB.y;h=nF.x*.0015+nM.y*.002;gl=.1;}
	else if(m==16){a*=.55+.6*nM.x+.35*nF.x;h=nM.x*.035+nF.x*.012;}
	else if(m==17){vec3 wg=v_world;
		bool yard=wg.x>yard_rect.x&&wg.x<yard_rect.z&&wg.z>yard_rect.y&&wg.z<yard_rect.w;
		vec3 dirt=vec3(.205,.148,.096)*(.62+.42*nB.x+.28*nM.x+.2*nF.x);dirt=mix(dirt,vec3(.27,.215,.155)*(.7+.5*nF.y),smoothstep(.48,.70,nM.z)*.45);
		vec3 grass=mix(vec3(.050,.066,.022),vec3(.115,.105,.045),gM.y)*(.5+.7*nM.x+.3*nF.y);
		float rd=abs(wg.z-17.8+.35*sin(wg.x*.07));float road=smoothstep(2.6,1.7,rd+(nM.x-.5)*1.2)*step(length(wg.xz),900.);
		float rut=smoothstep(.30,.0,abs(rd-.85))*.4;float field=step(26.,wg.z)+step(wg.z,-24.);
		vec3 fl=mix(vec3(.066,.088,.034),vec3(.115,.105,.055),step(.5,h21(floor(vec2(wg.x/46.+.5,wg.z/34.)))));
		fl*=.65+.35*sin(wg.x*7.)*clamp(1.-fwx*6.,0.,1.)+.3*gM.x;grass=mix(grass,fl,field*.8);
		a=yard?dirt:mix(mix(grass,mix(grass,dirt,.35),smoothstep(.52,.68,gM.x*.6+nB.y*.45)),dirt*1.08*(1.-rut),road);
		h=(nM.x*.018+nF.x*.006-rut*.05*road)*clamp(1.-dist/60.,0.,1.);}
	else if(m==18){a*=.80+.25*nF.x+.1*nM.x;h=nF.x*.001;}
	else if(m==19){float q=uv.y/.085,fd=clamp(f/.085*1.4-.2,0.,1.);a*=mix(.72+.32*sin(q*6.283),.8,fd)*(.8+.3*nB.x);h=sin(q*6.283)*.006*(1.-fd);gl=.5;}
	h*=clamp(1.6-f*55.,0.,1.);
}
