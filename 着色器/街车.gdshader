shader_type spatial;
render_mode cull_disabled;
instance uniform float glow = 1.0;
instance uniform float wheel_angle = 0.0;
instance uniform vec4 coat : source_color = vec4(0.0);  // 给了就换车漆颜色，同款车共用一份网格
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
	// 40 是车身：UV.x 到窗边的距离，UV.y 到缝的距离，UV2.x 负数是下护板高度；41 是别处的同色漆面
	bool paint=part==40||part==41;
	int kind=part;
	if(paint){
		if(coat.a>.5)color=coat.rgb;
		kind=21;
		if(part==40){
			float soft=fwidth(UV.x)+1e-5,line=fwidth(UV.y)+1e-5;
			color*=1.-.85*(1.-smoothstep(.0035,.0035+line,abs(UV.y)))*(1.-smoothstep(.03,.09,line));
			if(local.y<-UV2.x){color=vec3(.012,.013,.015);kind=0;}
			if(UV.x>-.022){color=mix(color,vec3(.007,.008,.01),smoothstep(-.022-soft,-.022+soft,UV.x));}
			if(UV.x>0.){color=vec3(.030,.058,.085);kind=31;}
		}
	}
	float rough=kind==21 ? 0.29 : 0.82;
	float edge=pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	if(kind==31){
		// 深色隔热玻璃，沿上缘加深，斜视时增强天空反光。
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float sky=smoothstep(-0.17,0.46,ray.y);
		color*=0.56+0.52*sky;
		color+=vec3(0.05,0.08,0.11)*(0.2+edge)*sky;  // 真的反射由 脚本/街上反射.gd 拍，这里只留一点底
		color*=1.0-0.31*smoothstep(1.26,1.65,local.y);
		rough=0.06;
	}else if(kind==11){
		EMISSION=color*UV.x*glow;
		color=mix(color*.75,color*.32,lamp_night);
		rough=0.2;
	}else if(kind==21){
		color+=vec3(.055,.068,.079)*edge;
		rough-=climate.y*.12;
		if(paint){
			// 清漆层：朝天的面映一点天光，地平线附近最亮。
			vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			color+=vec3(.10,.13,.17)*(.10+edge)*smoothstep(-.05,.5,ray.y);
			rough=.2;
		}
	}
	ALBEDO=color;
	ROUGHNESS=rough;
	SPECULAR=kind==0 ? .16 : kind==31 ? 1. : paint ? .8 : .52;
}
