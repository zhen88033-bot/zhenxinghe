shader_type canvas_item;
// TAA 把前后几帧混在一起，画面会发软，这里把细节提回来。只在开 TAA 时用，垫在所有界面下面，不碰文字和菜单。
// 结果夹在上下左右的明暗之间，只许超出一点点，免得边上起白圈、把锯齿和闪烁又放大回来。
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float amount = 2.;
const float OVER = .1;
void fragment(){
	vec2 p=SCREEN_PIXEL_SIZE,uv=SCREEN_UV;
	vec3 c=texture(screen,uv).rgb,n=texture(screen,uv-vec2(0.,p.y)).rgb,s=texture(screen,uv+vec2(0.,p.y)).rgb,
		w=texture(screen,uv-vec2(p.x,0.)).rgb,e=texture(screen,uv+vec2(p.x,0.)).rgb;
	vec3 corner=texture(screen,uv-p).rgb+texture(screen,uv+p).rgb+texture(screen,uv+vec2(p.x,-p.y)).rgb+texture(screen,uv+vec2(-p.x,p.y)).rgb;
	vec3 soft=(4.*c+2.*(n+s+w+e)+corner)/16.;
	vec3 lo=min(c,min(min(n,s),min(w,e))),hi=max(c,max(max(n,s),max(w,e))),room=(hi-lo)*OVER;
	COLOR=vec4(clamp(c+(c-soft)*amount,lo-room,hi+room),1.);
}
