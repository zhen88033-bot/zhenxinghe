shader_type spatial;
// 星河枕：一个球捏成鼓囊囊的长枕头，靛蓝的布上绣一道星河。天黑以后绣线微微发亮，引人去枕
#include "res://着色器/噪声.gdshaderinc"
#include "res://着色器/昼夜.gdshaderinc"
uniform vec3 half_size = vec3(.27,.085,.15);
varying vec3 at;
varying float up;
void vertex(){
	vec3 d=normalize(VERTEX),q=abs(d);const float N=3.4;
	float k=pow(pow(q.x,N)+pow(q.y,N)+pow(q.z,N),-1./N);
	vec3 p=d*k;at=p;
	VERTEX=p*half_size*vec3(1.-.05*p.z*p.z,1.-.18*p.x*p.x,1.);
	NORMAL=normalize(sign(p)*pow(abs(p),vec3(N-1.))/half_size);up=NORMAL.y;}
void fragment(){
	vec2 u=at.xz*vec2(1.8,1.);
	float weave=.88+.12*sin(at.x*420.)*sin(at.z*240.);
	vec3 c=vec3(.016,.026,.085)*weave;
	float n=fbm(vec3(u*2.2,3.),4),v=(u.y+.30*sin(u.x*1.9+.4)+n*.5)/.36,band=exp(-v*v);
	float thread=.60+.40*sin((u.x*.35+u.y+n)*95.);                       // 一针一针的绣线
	vec3 silk=mix(vec3(.07,.33,.62),vec3(.46,.20,.62),smoothstep(-.9,.7,u.x+n));
	silk=mix(silk,vec3(.95,.66,.40),exp(-v*v*7.)*.75);
	vec2 g=u*15.,i=floor(g);float h=h31(vec3(i,5.)),h2=h31(vec3(i,9.));
	float star=step(.80-.28*band,h)*smoothstep(.20,.06,length(fract(g)-vec2(.3+.4*h2,.3+.4*fract(h*57.))));
	float end=smoothstep(.90,.94,abs(at.x));                             // 两头滚红边
	float top=(1.-end)*smoothstep(.25,.6,up);                            // 花只绣在枕面上
	vec3 sew=(silk*band*thread*.9+vec3(.95,.93,.85)*star)*top;
	ALBEDO=mix(c,vec3(.42,.035,.04)*weave,end)*(1.-.8*band*top)+sew;
	EMISSION=sew*star_night*(.34+.10*sin(TIME*.9));
	ROUGHNESS=.75;SPECULAR=.25;}
