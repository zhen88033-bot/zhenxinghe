shader_type spatial;
render_mode cull_disabled,specular_disabled;
#include "头像.gdshaderinc"
uniform bool woman;
uniform bool plain;
uniform vec3 fabric:source_color;

// UV 是绑定姿势的横向距离和高度，衣边随骨骼一起弯曲。
void fragment(){
	float x=UV.x;
	float y=UV.y;
	float waist=woman?1.008:1.075;
	float hem=woman?.858+.074*smoothstep(.018,.156,x):.815;
	float trim=min(waist-y,y-hem);
	float band=waist-y;
	if(woman){
		// 腰头与腿口使用配套的深色包边。
		band=min(band,2.8*(y-hem));
	}
	v_turn=normalize(NORMAL);
	NORMAL=normalize(mix(v_turn,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz*.55+VIEW*.45,.75));
	vec3 cloth=mix(fabric,fabric*.53,1.-smoothstep(.016,.018,band));
	cloth=mix(cloth,vec3(.68,.71,.75),.65*(1.-smoothstep(.002,.004,trim)));
	// 成年男女脸部贴图的共同底色 #faebde，在线性空间沿用头像的肤色处理。
	vec3 skin=vec3(.956,.831,.730)*tint*vec3(.90,.645,.615)*(1.-.10*climate.y);
	ALBEDO=plain?skin:mix(skin,cloth,smoothstep(-.001,.001,trim));
	ROUGHNESS=1.;
}
