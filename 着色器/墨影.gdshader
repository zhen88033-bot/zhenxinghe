shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// 家具脚下的接触阴影。UV 是离中心多少米，UV2 是家具的半长半宽，越往外越淡
uniform float reach = .38;
uniform float strength = .5;
uniform vec3 tone = vec3(.05,.055,.065);  // 夜里会关灯的屋子用全黑，不然影子比地还亮
void fragment(){
	vec2 d=max(abs(UV)-UV2+vec2(.06),vec2(0.));
	float k=1.-smoothstep(0.,reach,length(d));
	ALBEDO=tone;ALPHA=k*k*strength;
}
