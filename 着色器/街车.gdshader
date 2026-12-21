shader_type spatial;
render_mode cull_disabled;
instance uniform float glow = 1.0;
instance uniform float wheel_angle = 0.0;
global uniform float lamp_night;
global uniform vec4 climate;
varying flat int part;
varying vec3 local;

void vertex(){
	// 轮子顶点的 UV2 记录轴心的 Y、Z，车身为零。
	if(UV2.x>0.0){
		float c=cos(wheel_angle),s=sin(wheel_angle);
		mat2 roll=mat2(vec2(c,-s),vec2(s,c));
		VERTEX.yz=roll*(VERTEX.yz-UV2)+UV2;
		NORMAL.yz=roll*NORMAL.yz;
	}
	local=VERTEX;
	part=int(COLOR.a*255.0+0.5);
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
}

void fragment(){
	vec3 color=COLOR.rgb;
	float rough=part==21 ? 0.29 : 0.82;
	float edge=pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	if(part==31){
		// 深色隔热玻璃，沿上缘加深，斜视时增强天空反光。
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float sky=smoothstep(-0.17,0.46,ray.y);
		color*=0.56+0.52*sky;
		color+=vec3(0.095,0.16,0.23)*(0.25+edge)*sky;
		color*=1.0-0.31*smoothstep(1.26,1.65,local.y);
		rough=0.14;
	}else if(part==11){
		EMISSION=color*UV.x*glow;
		color=mix(color*.75,color*.32,lamp_night);
		rough=0.2;
	}else if(part==21){
		color+=vec3(.055,.068,.079)*edge;
		rough-=climate.y*.12;
	}
	ALBEDO=color;
	ROUGHNESS=rough;
	SPECULAR=part==0 ? .16 : .52;
}
