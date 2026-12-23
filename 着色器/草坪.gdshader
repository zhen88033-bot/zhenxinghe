shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
global uniform float lamp_night;
#include "res://着色器/细节.gdshaderinc"
// 小区、学校、街角草坪上立着的草叶，由 脚本/草坪.gd 一小块一小块铺在人周围。
// UV.x 离根的比例，UV.y 这一根的随机数，UV2 从叶子中线到边上（米，局部 xz）。
// 实例数据 rgb 是地块的底色（和 着色器/地块.gdshader 同一个），a 是第几批：越大越先在远处收掉。
// 秃地的算法和 地块.gdshader 的草坪一段一致，露土的地方不长草。
varying vec3 tint;
vec4 soft(vec2 uv){vec2 p=uv*256.-.5,i=floor(p),f=p-i;f=f*f*(3.-2.*f);return textureLod(detail_noise,(i+f+.5)/256.,0.);}
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;float d=distance(root,CAMERA_POSITION_WORLD),rank=INSTANCE_CUSTOM.a,t=UV.x;
	// 近处全长，8 米外剩六成，16 米外三成多，23 米外没有。脚本按同样的距离少画实例
	float keep=d<8.?mix(1.05,.60,clamp((d-4.)/4.,0.,1.)):d<16.?mix(.60,.34,(d-8.)/8.):mix(.34,-.1,clamp((d-16.)/7.,0.,1.));
	float size=clamp((keep-rank)*7.,0.,1.);
	vec2 p=(MODEL_MATRIX*vec4(VERTEX.x,0.,VERTEX.z,1.)).xz-detail_origin.xz;
	vec4 n=textureLod(detail_noise,p*.021,0.),m=textureLod(detail_noise,p*.17,0.);
	float bare=smoothstep(.70,.86,soft(p*.009+.3).x*.62+n.y*.38),thin=smoothstep(.50,.72,n.x*.6+m.y*.4);
	size*=step(bare,UV.y*.8+.02)*mix(1.,.72,thin);
	float gust=sin(dot(p,vec2(.31,.16))+TIME*1.6)*.6+sin(dot(p,vec2(.82,-.53))+TIME*2.9)*.4;
	VERTEX.xz+=UV2*d*.10;  // 远了画宽一点，免得细成闪烁的虚线
	VERTEX.xz+=vec2(.010,.006)*gust*(1.+climate.x)*t*t;
	VERTEX.y*=1.-climate.w*.7;
	VERTEX*=size;
	vec3 base=pow(INSTANCE_CUSTOM.rgb,vec3(2.2))*.62;
	base=mix(base,vec3(.17,.135,.06),thin*.45+climate.z*.4);
	base*=mix(vec3(.80,1.,.72),vec3(1.30,1.10,.74),UV.y*UV.y)*mix(.50,1.45,t);
	base=mix(base,vec3(.22,.175,.085)*(.6+.7*t),step(.93,fract(UV.y*7.3))*.8);  // 夹着几根枯的
	base*=1.-.25*climate.y;
	tint=mix(base,vec3(.70,.77,.85),climate.w*smoothstep(-.5,.5,t));
	NORMAL=normalize(vec3(UV2.x*18.,1.,UV2.y*18.));
}
void fragment(){
	if(!FRONT_FACING)NORMAL=-NORMAL;
	ALBEDO=tint;ROUGHNESS=.80-.3*climate.y;SPECULAR=.22;BACKLIGHT=tint*vec3(.6,.6,.3);
	EMISSION=tint*vec3(1.,.62,.32)*.13*lamp_night;  // 和地面一样映着路灯
}
