// 底模拆出来的头：贴图上色，光照和 人物.gdshader 一个路子。part：0 脸和脖子 1 头发 2 眼睛、睫毛、眉毛 3 嘴里 4 睫毛和眼线 5 衣服
global uniform vec4 climate;
global uniform vec3 day_sun;
uniform sampler2D paint:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D shine:source_color,filter_linear_mipmap,hint_default_black;  // 头发的高光
uniform int part=0;
uniform vec3 tint:source_color=vec3(1.);   // 皮肤：直接乘；头发：recolor 为 1 时整个换成这个颜色
uniform float recolor=0.;                  // 衣服：1 整块染成 tint，2 只染深色的地方（鞋面），白边留着
uniform sampler2D wrinkle:source_color,filter_linear_mipmap,hint_default_black;
uniform float old=0.;                      // 皱纹多深
uniform vec3 beard:source_color=vec3(0.);  // 胡子的颜色
uniform vec2 whisker=vec2(0.);             // 胡茬、胡子各多浓
varying vec3 v_turn;
varying vec3 v_ln;

void vertex(){v_ln=NORMAL;}

vec4 dye(vec2 uv){
	vec4 t=texture(paint,uv);
	float g=dot(t.rgb,vec3(.3,.55,.15));
	if(part==5&&recolor>.5){
		t.rgb=recolor>1.5?mix(tint*(.8+g),vec3(.62),smoothstep(.12,.5,g)):tint*t.g;
		return t;
	}
	t.rgb=mix(t.rgb*(recolor>.5?vec3(1.):tint),tint*g/.105,recolor);
	// 底模的贴图是给不打光的画法用的，太白；压到和游戏里别的东西一样的亮度
	if(part==0){
		t.rgb*=vec3(.90,.645,.615);
		if(old+whisker.x+whisker.y>0.){
			vec3 mark=texture(wrinkle,uv).rgb;
			t.rgb*=1.-mark.r*old*vec3(.32,.42,.42);
			t.rgb=mix(t.rgb,t.rgb*vec3(.62,.66,.74),mark.g*whisker.x);
			t.rgb=mix(t.rgb,beard,mark.b*whisker.y);
		}
	}
	else if(part==4)t.rgb*=.35;  // 睫毛和眼线
	else if(part==5)t.rgb=t.rgb*.56+.006;
	else if(part>1)t.rgb*=vec3(.80,.74,.74);
	else t.rgb+=texture(shine,uv).rgb*(t.rgb*1.6+vec3(.10,.085,.08));
	return t;
}

void light(){
	float nl=dot(v_turn,LIGHT);
	// 脸上几乎不分明暗，只有光从背后来才暗下去；头发分两段
	float lit=part==1||part==5?smoothstep(-.08,.08,nl-.05):(part==0?smoothstep(-.62,-.38,nl):1.);
	float at=LIGHT_IS_DIRECTIONAL?smoothstep(.12,.70,ATTENUATION):ATTENUATION;
	vec3 shade=part==5?vec3(.60,.66,.86):part==1?vec3(.62,.54,.66):vec3(.86,.60,.58);
	if(LIGHT_IS_DIRECTIONAL){
		// 斜着照来的太阳不能整张脸都按正对着算，不然一片白
		float full=part==1||part==5?.86:mix(.46,.80,smoothstep(-.1,.75,nl));
		DIFFUSE_LIGHT+=LIGHT_COLOR*at/PI*mix(min(shade*.80,vec3(full)),vec3(full),lit);
	}else{
		// 屋里好几盏灯叠在一起：背着灯的一面和 人物.gdshader 一样压暗，总亮度封顶
		vec3 dim=shade*smoothstep(-.55,.05,nl)*.42;
		float near=part==1||part==5?smoothstep(-.08,.08,nl-.10):smoothstep(-.45,.75,nl);
		DIFFUSE_LIGHT+=LIGHT_COLOR*at/PI*mix(dim,vec3(part==1||part==5?.86:.66),near);
		float most=max(DIFFUSE_LIGHT.r,max(DIFFUSE_LIGHT.g,DIFFUSE_LIGHT.b));
		DIFFUSE_LIGHT*=min(1.,(part==5?.80:.72)/max(most,.001));
	}
	if(LIGHT_IS_DIRECTIONAL&&part!=1&&part!=5)DIFFUSE_LIGHT+=day_sun*mix(.25,.08,lit*at);
}
