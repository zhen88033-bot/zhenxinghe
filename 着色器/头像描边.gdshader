shader_type spatial;
render_mode cull_front,unshaded;
uniform vec3 ink:source_color=vec3(.35,.17,.14);
global uniform vec3 day_sun;
uniform sampler2D paint:source_color,filter_linear_mipmap;  // 贴图上透明的地方（裤脚外面多出来的布）不描
uniform float width=1.;
uniform float back=.02;  // 往后退这么多米，只剩外轮廓，嘴角和发丝中间不出黑线
// 线宽和 描边.gdshader 一样算，远了变细，26 米外不画
void vertex(){
	float d=distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
	float w=width*clamp(d*.0020/max(PROJECTION_MATRIX[1][1],.2),.0005,.0032)*smoothstep(26.,16.,d);
	VERTEX+=NORMAL*w/length(MODEL_MATRIX[0].xyz);
	vec3 away=PROJECTION_MATRIX[3][3]>.5?-INV_VIEW_MATRIX[2].xyz:normalize((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-CAMERA_POSITION_WORLD);
	VERTEX+=inverse(mat3(MODEL_MATRIX))*away*back;
}
void fragment(){
	if(texture(paint,UV).a<.8)discard;
	ALBEDO=ink*mix(.25,1.,smoothstep(.0,.35,dot(day_sun,vec3(.33))));}
