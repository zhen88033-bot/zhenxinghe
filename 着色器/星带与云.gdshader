shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// 较近的一层：约 1500 米高的星带辉光，约 1050 米高的几缕云。飞行时会和远处星河错开
#include "res://着色器/噪声.gdshaderinc"
#include "res://着色器/昼夜.gdshaderinc"
uniform samplerCube sky_cube : filter_linear_mipmap;
global uniform vec4 weather_sky;
varying vec3 vd;
const float BELT_H=1500.,CLOUD_H=1050.;
vec2 beltUV(vec2 p){vec2 A=normalize(vec2(.90,.44)),B=vec2(-A.y,A.x);vec2 q=p-vec2(-250.,-1150.);return vec2(dot(q,A)/2500.,dot(q,B)/1000.);}
float beltC(float u){return .20*u*u-.10+.07*sin(u*4.2+1.);}
float beltW(float u){return .17+.07*sin(u*3.+.5);}

vec3 hit(vec3 eye,vec3 d,float H){const float R=60000.;vec3 c=vec3(eye.x,eye.y+R,eye.z);float b=dot(c,d),q=dot(c,c)-(R+H)*(R+H);return eye+d*(-b+sqrt(max(b*b-q,0.)));}
void vertex(){vec2 p=VERTEX.xy*2.;POSITION=vec4(p,0.,1.);vd=mat3(INV_VIEW_MATRIX)*vec3(p.x/PROJECTION_MATRIX[0][0],p.y/PROJECTION_MATRIX[1][1],-1.);}
void fragment(){vec3 d=normalize(vd);vec3 eye=CAMERA_POSITION_WORLD;float t=TIME;
 if(d.y<=.03)discard;
 float hz=smoothstep(.03,.22,d.y);
 vec3 pb=hit(eye,d,BELT_H);vec2 uv=beltUV(pb.xz);
 vec3 glow=vec3(0);
 if(star_night*star_dream>0.&&abs(uv.x)<1.3&&abs(uv.y)<1.4){
  float v=(uv.y-beltC(uv.x)+.10*gn(vec3(uv*3.,4.)))/beltW(uv.x);
  float n=.5+fbm(vec3(uv.x*5.,uv.y*7.,2.),5)*1.2,n2=.5+fbm(vec3(uv.x*13.,uv.y*15.,9.),4)*1.2;
  float g=exp(-v*v*1.5)*smoothstep(1.12,.5,abs(uv.x));
  vec3 c=mix(vec3(.12,.50,1.),vec3(.95,.32,.80),smoothstep(-.5,.6,uv.x+.5*(n-.5)));
  c=mix(c,vec3(1.,.72,.36),exp(-v*v*7.)*.65);
  glow=c*g*(.16+.85*pow(clamp(n*n2*1.9,0.,1.5),1.6))*.60*star_night*star_dream;}
 vec3 pc=hit(eye,d,CLOUD_H);vec2 cu=pc.xz/1500.+vec2(t*.0011,t*.0004);
 mat2 rot=mat2(vec2(.94,.34),vec2(-.34,.94));vec2 s=rot*cu*vec2(1.,2.9);
 // 雨雪云底更低，云团沿风向平移。沿用原来的噪声采样次数。
 float low=max(weather_sky.y,weather_air.x);
 s=mix(s,rot*(cu*.66-vec2(.004,.005)*t),low);
 float wq=fbm(vec3(s*.9,3.),3);
 float n=fbm(vec3(s*1.25+wq*1.3,t*.003),6)+.22*fbm(vec3(s*.45+9.,1.),2);
 float fade=exp(-length(pc.xz-eye.xz)/5200.);
 float ca=smoothstep(.06,.40,n)*hz*fade*.8;
 // 几缕横在星河前面的云
 float wk=0.;
 vec4 ws[4]={vec4(420.,-1180.,820.,120.),vec4(-980.,-560.,640.,105.),vec4(1250.,-520.,700.,110.),vec4(-260.,-1780.,900.,150.)};
 for(int i=0;i<4;i++){vec2 q=rot*(pc.xz-ws[i].xy-vec2(mod(t*.9,600.)-200.,0.));q.y+=90.*sin(q.x*.0032+float(i)*2.);q/=ws[i].zw;wk+=exp(-dot(q,q)*1.1);}
 // 六层噪声的绝对值小于 3，权重过低时一定达不到 .12 的显色阈值。
 float wn=0.;
 if(wk>.023)wn=fbm(vec3(rot*pc.xz*vec2(.0016,.0052)+vec2(t*.002,0.)+wq*.6,7.),6);
 ca=max(ca,smoothstep(.12,.72,wk*(.62+wn*1.5))*.92*hz);n=max(n,wk*.3);
 vec3 tint=textureLod(sky_cube,normalize(d+vec3(0,.12,0)),5.).rgb;
 vec3 cc=tint*.55+vec3(.046,.054,.092);cc*=1.2-.7*smoothstep(.08,.5,n);
 // 白天的云：日光照亮，厚处发灰，靠近太阳的一侧更亮
 cc=mix(vec3(.0075,.0086,.0112),cc,star_dream);  // 醒着时没有星河照亮，云只是黑影
 // 月亮照着的云：薄处透亮，靠近月亮的地方镶一圈银边
 cc+=moon_light*vec3(.034,.039,.050)*(1.-.45*smoothstep(.12,.6,n))*(1.+5.*pow(max(dot(d,moon_dir),0.),60.));
 vec3 cloud_night=cc*star_night;
 vec3 original_day=day_cloud*(1.-.34*smoothstep(.12,.6,n))*(1.+.7*pow(max(dot(d,day_sun_dir),0.),10.));
 // 醒着的天空：用已有密度噪声塑造厚云的阴面和薄边的日光散射。
 // 雷雨增强低云覆盖、压低亮度；雨后保留云层，随湿度变化渐退。梦中的星带与云保留原貌。
 float waking=1.-star_dream;
 float storm=clamp(weather_sky.y,0.,1.)*waking;
 float clearing=clamp(weather_sky.z,0.,1.)*waking;
 float thickness=smoothstep(.04-.22*low,.38-.14*low,n);
 float backlight=pow(max(dot(d,day_sun_dir),0.),8.);
 float rim=4.*thickness*(1.-thickness);
 float daylight=1.-star_night;
 vec3 cloud_day=day_cloud*mix(.68,1.10,1.-thickness);
 cloud_day+=day_cloud*(.20*rim+.32*rim*backlight);
 cloud_day=mix(cloud_day,vec3(.055,.074,.102)*(.54+1.45*(1.-thickness)),storm);
 cloud_day=mix(cloud_day,vec3(.48,.55,.65)*(1.-.46*thickness),weather_air.x);
 cloud_day+=day_cloud*vec3(.42,.27,.12)*rim*clearing;
 cc=cloud_night+mix(original_day,cloud_day*daylight,waking);
 float bank=hz*fade*smoothstep(-.18,.27,n+.16*storm);
 ca=max(ca,bank*(storm*.78+clearing*.22));
 // 低云铺满雨雪天空，云间闪光随原有的雷声计时和亮度设置变化。
 float cover=max(storm,weather_air.x);
 ca=max(ca,hz*cover*(.58+.38*smoothstep(-.35,.19,n)));
 cc+=vec3(.54,.68,1.)*weather_air.z*(.45+1.4*rim);
 ca*=.86*(1.-.94*weather_sky.x);
 ALBEDO=glow*hz*(1.-ca)+max(cc,vec3(0.))*ca;ALPHA=ca;}
