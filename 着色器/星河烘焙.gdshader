shader_type canvas_item;
render_mode unshaded, blend_disabled;
// 只在烘焙时使用：改完颜色或走向后，运行 工具/bake_sky.gd 重新生成 资源/星河.res
#include "res://着色器/噪声.gdshaderinc"
uniform int face = 0;
uniform vec3 pole = vec3(.16,.60,.78);
vec3 dir_of(vec2 st){vec2 p=st*2.-1.;
 if(face==0)return vec3(1.,-p.y,-p.x);if(face==1)return vec3(-1.,-p.y,p.x);
 if(face==2)return vec3(p.x,1.,p.y);if(face==3)return vec3(p.x,-1.,-p.y);
 if(face==4)return vec3(p.x,-p.y,1.);return vec3(-p.x,-p.y,-1.);}
void fragment(){
 vec3 d=normalize(dir_of(UV));
 vec3 P=normalize(pole),X=normalize(cross(vec3(0,1,0),P)),Y=cross(P,X);
 vec3 w=vec3(fbm(d*1.9+1.7,4),fbm(d*1.9+9.2,4),fbm(d*1.9+5.1,4));
 float b=asin(clamp(dot(d,P),-1.,1.))+w.x*.42;
 float l=atan(dot(d,X),dot(d,Y));
 float split=.085+.06*sin(l*2.3+.6);                        // 两股交织的星流
 float b1=b-split,b2=b+split*1.15+.05*sin(l*3.1);
 float s1=exp(-b1*b1/.013),s2=exp(-b2*b2/.019);
 float halo=exp(-b*b/.080),wide=exp(-b*b/.36);
 float f1=.5+fbm(d*3.1+w*2.4,6)*1.15;
 float f2=.5+fbm(d*7.5+w*3.6+3.,6)*1.1;
 float r1=ridge(d*4.2+w*2.2+7.,6);
 float r2=ridge(d*9.+w*3.2+2.,5);
 float h1=fbm(d*1.7+w*1.2+21.,4)*1.5+.5;
 float h2=fbm(d*2.3-w*1.6+43.,4)*1.5+.5;
 float h3=fbm(d*2.0+w*.9+67.,4)*1.5+.5;
 vec3 cB=vec3(.07,.27,1.),cC=vec3(.10,.55,.95),cV=vec3(.40,.13,1.),cK=vec3(1.,.20,.62),cG=vec3(1.,.60,.20);
 vec3 c=mix(cB,cV,smoothstep(.36,.62,h1));
 c=mix(c,cC,smoothstep(.56,.78,1.-h1)*.7);
 c=mix(c,cK,smoothstep(.52,.74,h2)*.92);
 float neb=pow(clamp(f1,0.,1.5),2.4);
 float fil=pow(clamp(r1,0.,1.),5.);
 vec3 col=vec3(.0045,.0075,.0215);
 col+=c*wide*neb*.10;
 col+=c*halo*(neb*.62+fil*1.1*f2);
 vec3 cs1=mix(mix(cK,vec3(1.,.45,.70),f2),cG,smoothstep(.30,.52,h3));
 vec3 cs2=mix(cC,cV,smoothstep(.35,.62,h3));
 col+=s1*pow(clamp(f2,0.,1.4),1.7)*cs1*1.75;
 col+=s2*pow(clamp(f2,0.,1.4),1.9)*cs2*1.5;
 col+=s1*pow(clamp(f1*f2*1.5,0.,1.4),3.)*vec3(1.,.74,.40)*1.7;
 float dust=smoothstep(.50,.80,r2*.55+r1*.45)*exp(-pow(b-.01+w.y*.2,2.)/.030);
 float dust2=smoothstep(.10,.34,fbm(d*5.5+w*3.+90.,6))*halo;
 col*=(1.-.80*dust)*(1.-.62*dust2);
 // 星尘：很细的亮粒
 vec3 q=d*340.;vec3 ic=floor(q);float hs=h31(ic+3.);vec3 off=fract(h33(ic)*7.)*.5+.25;
 float sd=length(fract(q)-off);
 col+=step(.80-.14*halo,hs)*smoothstep(.34,.02,sd)*(.05+1.1*(s1+s2+.25*halo)*f1)*mix(vec3(.75,.85,1.),vec3(1.,.85,.7),fract(hs*91.))*.42;
 col=max(mix(vec3(dot(col,vec3(.3,.5,.2))),col,1.22),0.)*.84;
 float e=max(d.y,0.);
 col=mix(col*.22+vec3(.010,.015,.034),col,smoothstep(-.02,.34,e));   // 近地平线的消光
 col+=vec3(.010,.014,.026)*exp(-e*7.);
 if(d.y<0.)col=mix(col,vec3(.006,.008,.016),smoothstep(0.,-.15,d.y));
 COLOR=vec4(max(col,vec3(0.)),1.);
}
