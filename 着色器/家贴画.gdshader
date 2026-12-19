shader_type spatial;
render_mode cull_disabled;
// 城市的家里的布料、书脊、钟面。顶点色 r=有多光滑，g=自己发多亮的光（屏幕、灯牌），b=深浅
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
void fragment(){vec4 t=texture(atlas,UV);ALBEDO=t.rgb*.88*COLOR.b;ALPHA=t.a;ALPHA_SCISSOR_THRESHOLD=.5;
	EMISSION=t.rgb*COLOR.g;ROUGHNESS=mix(.92,.14,COLOR.r);SPECULAR=mix(.2,.5,COLOR.r);}
