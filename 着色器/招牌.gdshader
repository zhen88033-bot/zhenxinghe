shader_type spatial;
// 店铺招牌，模型见 脚本/招牌.gd。顶点色 alpha 是 Shaper 的材质编号；UV.x 是天黑后多亮，UV.y 为 1 的面乘上这家店自己的底色
// 实例数据 = (底色 rgb, 开关门早晚)，最后一个给负数就整夜亮着
global uniform float lamp_night;
global uniform vec4 blackout;  // 停电的一圈：x、z（市区坐标）、半径、黑了几成，见 供电所.gd
global uniform vec3 detail_origin;
global uniform vec4 weather_sky;
varying flat int kind;
varying vec3 pos;
varying vec3 tone;
varying float glow;
void vertex(){
	kind=int(COLOR.a*255.+.5);
	pos=VERTEX;
	vec2 town=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-detail_origin.xz;
	tone=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	if(UV.y>.5)tone*=pow(max(INSTANCE_CUSTOM.rgb,vec3(.001)),vec3(2.2));
	// 和 沿街内景.business 同一个钟点，打烊了灯也灭
	float c=INSTANCE_CUSTOM.a,hour=weather_sky.w;
	glow=UV.x*(c<0.?1.:step(6.1+c*3.,hour)*(1.-step(20.1+c*3.6,hour)));
	glow*=1.-blackout.w*step(distance(town,blackout.xy),blackout.z);
}
void fragment(){
	vec3 c=tone;
	if(kind==5){  // 木头：顺着长边走的木纹，远了抹平
		float g=sin(pos.y*95.+sin(pos.x*2.3+pos.y*9.)*2.4)*.5+.5;
		c*=mix(1.,.80+.28*g,clamp(1.2-fwidth(pos.y)*60.,0.,1.));
	}
	bool shiny=kind==21||kind==29||kind==7;
	ALBEDO=c;
	EMISSION=c*glow*lamp_night;
	ROUGHNESS=shiny?.32:.75;
	METALLIC=kind==29?.6:0.;
	SPECULAR=shiny?.5:.25;
}
