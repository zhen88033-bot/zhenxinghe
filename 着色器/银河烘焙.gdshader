shader_type canvas_item;
render_mode unshaded, blend_disabled;
// 只在烘焙时使用：真实夜空里的银河，赤道坐标。改完运行 工具/bake_sky.gd -- 银河 重新生成 资源/银河.res
// 走向、亮的云团、中间的暗缝（大裂谷）都按真实的银道坐标放；细碎的明暗是噪声
#include "res://着色器/噪声.gdshaderinc"
uniform int face = 0;
vec3 dir_of(vec2 st){vec2 p=st*2.-1.;
 if(face==0)return vec3(1.,-p.y,-p.x);if(face==1)return vec3(-1.,-p.y,p.x);
 if(face==2)return vec3(p.x,1.,p.y);if(face==3)return vec3(p.x,-1.,-p.y);
 if(face==4)return vec3(p.x,-p.y,1.);return vec3(-p.x,-p.y,-1.);}
vec3 eq(float ra,float dec){ra=radians(ra);dec=radians(dec);return vec3(cos(dec)*cos(ra),cos(dec)*sin(ra),sin(dec));}
// 以银经 l0、银纬 b0 为中心的一团，单位度
float spot(vec2 lb,float l0,float b0,float wl,float wb){vec2 q=vec2(mod(lb.x-l0+540.,360.)-180.,lb.y-b0)/vec2(wl,wb);return exp(-dot(q,q));}
void fragment(){
 vec3 d=normalize(dir_of(UV));
 vec3 P=eq(192.86,27.13),X=normalize(eq(266.40,-28.94)-P*dot(P,eq(266.40,-28.94))),Y=cross(P,X);
 vec3 w=vec3(fbm(d*3.+1.7,4),fbm(d*3.+9.2,4),fbm(d*3.+5.1,4));
 vec2 lb=degrees(vec2(atan(dot(d,Y),dot(d,X)),asin(clamp(dot(d,P),-1.,1.))));
 vec2 s=lb+w.xy*vec2(7.,5.);
 float c=.5+.5*cos(radians(lb.x));                              // 1 朝银河中心，0 背着
 float wide=mix(6.,10.,c);
 float disc=(.30+.70*pow(c,1.4))*(.62*exp(-s.y*s.y/(wide*wide))+.38*exp(-abs(s.y)/(wide*1.6)));
 float v=disc*.75+spot(s,2.,-3.,13.,7.)*1.05+spot(s,27.,-2.5,7.,4.)*.55+spot(s,74.,1.5,13.,5.)*.50
  +spot(s,52.,-3.,12.,4.)*.22+spot(s,112.,-1.,16.,4.)*.16+spot(s,135.,-2.,12.,4.)*.10;
 v*=.70+.75*(.5+fbm(d*9.+w*2.,6)*1.2);
 // 暗缝：从天津四一路劈到人马座，越往南偏得越高
 float t=clamp((85.-lb.x)/85.,0.,1.),on=smoothstep(92.,80.,lb.x)*smoothstep(-32.,-8.,lb.x);
 float mid=mix(.5,4.5,smoothstep(.15,1.,t))+fbm(d*6.+20.,4)*5.,dw=mix(2.2,4.2,t)*(1.+fbm(d*8.+40.,3)*1.2);
 float q=(lb.y-mid)/dw;
 float rift=on*exp(-q*q)*(.72+.5*fbm(d*13.+w*3.+60.,5));
 float lane=smoothstep(.04,.34,fbm(d*11.+w*4.+90.,6))*exp(-lb.y*lb.y/50.)*(.35+.4*c);
 v*=(1.-.88*clamp(rift,0.,1.))*(1.-clamp(lane,0.,.8));
 // 看不清一颗一颗的碎星
 vec3 g=d*420.,ic=floor(g);vec3 off=fract(h33(ic)*7.)*.5+.25;
 v+=step(.90-.10*clamp(v,0.,1.),h31(ic+3.))*smoothstep(.42,.05,length(fract(g)-off))*(.05+v)*.55;
 vec3 col=mix(vec3(.80,.90,1.08),vec3(1.10,.97,.80),clamp(spot(lb,5.,-2.,45.,16.)*1.1+rift*.3,0.,1.))*v*.030;
 float m31=length(vec2(dot(d-eq(10.68,41.27),normalize(vec3(.35,.3,-.89))),length(cross(d-eq(10.68,41.27),normalize(vec3(.35,.3,-.89))))*2.6));
 col+=vec3(1.,.96,.9)*.030*exp(-m31*m31/.00022);               // 仙女座大星云，一小团模糊的光
 COLOR=vec4(max(col,vec3(0.)),1.);}
