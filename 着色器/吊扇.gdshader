shader_type spatial;
// 教室吊扇：四台画在一个网格里，UV2 是各自的轴心，天冷了不转
global uniform vec4 climate;
void vertex(){
	float a=TIME*7.*(1.-step(.5,climate.w))+UV2.x*1.7+UV2.y;
	vec2 p=VERTEX.xz-UV2;float k=COLOR.a;   // A 是 1 的才转，吊杆不转
	VERTEX.xz=UV2+mix(p,mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p,k);}
void fragment(){ALBEDO=pow(COLOR.rgb,vec3(2.2));ROUGHNESS=.45;SPECULAR=.4;}
