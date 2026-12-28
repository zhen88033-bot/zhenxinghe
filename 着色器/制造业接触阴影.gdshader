shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 p=abs(UV*2.0-1.0);
	float edge=1.0-smoothstep(0.30,1.0,max(p.x,p.y));
	ALBEDO=vec3(0.025,0.030,0.031);
	ALPHA=0.21*edge*edge;
}
