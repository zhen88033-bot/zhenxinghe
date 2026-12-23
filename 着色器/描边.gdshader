shader_type spatial;
render_mode cull_front, specular_disabled;
// 人物的描边：沿法线撑大一圈，只画背面。线宽在画面上大致不变，远了变细，到 26 米外不画。
void vertex(){
	int m=int(COLOR.a*255.+.5);
	float d=distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
	float w=clamp(d*.0026/max(PROJECTION_MATRIX[1][1],.2),.0007,.0042)*smoothstep(26.,16.,d);
	if(m==42||m==43)w=0.;
	if(w<=0.&&d>=26.)VERTEX=vec3(0.);  // 整个人缩成一点，省掉像素
	else{
		vec3 n=normalize(mat3(MODEL_MATRIX)*(NORMAL/vec3(dot(MODEL_MATRIX[0].xyz,MODEL_MATRIX[0].xyz),dot(MODEL_MATRIX[1].xyz,MODEL_MATRIX[1].xyz),dot(MODEL_MATRIX[2].xyz,MODEL_MATRIX[2].xyz))));
		VERTEX+=inverse(mat3(MODEL_MATRIX))*n*w;
	}
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
	COLOR.a=float(m);
}
void fragment(){
	if(abs(COLOR.a-42.)<.5)discard;
	vec3 c=COLOR.rgb;float g=dot(c,vec3(.3,.55,.15));
	// 线的颜色跟着底色走：皮肤是红褐，别的是更深的同色
	ALBEDO=abs(COLOR.a-40.)<.5?vec3(.20,.055,.035):mix(vec3(g),c,1.25)*.13+vec3(.004,.003,.006);
	ALBEDO=max(ALBEDO,vec3(0.));
	NORMAL=normalize(-NORMAL);ROUGHNESS=1.;
}
