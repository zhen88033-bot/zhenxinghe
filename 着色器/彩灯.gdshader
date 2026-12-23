shader_type spatial;
render_mode unshaded, shadows_disabled;
// 游乐园的彩灯泡：白天是糖果色的小球，天黑以后一个追着一个亮。INSTANCE_CUSTOM.x 是这一颗在队伍里的位置，y 是闪多快
global uniform float lamp_night;
uniform float live = 1.0;  // 关园以后灭掉
varying vec3 v_c;
varying vec2 v_k;
void vertex(){v_c=pow(COLOR.rgb,vec3(2.2));v_k=INSTANCE_CUSTOM.xy;
	VERTEX*=mix(vec3(1.),vec3(1.9,1.25,1.9),lamp_night*live);}  // 晚上光晕把灯泡撑大一圈
void fragment(){
	float on=smoothstep(.35,.6,abs(fract(v_k.x-TIME*v_k.y)-.5)*2.);
	ALBEDO=mix(v_c*(.45+.35*clamp(NORMAL.y,0.,1.)),v_c*mix(.05,.9+1.5*on,live),lamp_night);}
