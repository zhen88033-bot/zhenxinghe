shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
global uniform vec3 detail_origin;
varying vec3 tint;

void vertex(){
	vec3 root = MODEL_MATRIX[3].xyz;
	float fade = 1.0-smoothstep(21.0,31.0,distance(root,CAMERA_POSITION_WORLD));
	vec2 p = root.xz-detail_origin.xz;
	float gust = sin(dot(p,vec2(.31,.16))+TIME*1.6);
	float wave = sin(dot(p,vec2(.82,-.53))+TIME*2.9);
	float bend = (gust*.065+wave*.032+.06)*(1.+climate.x*.75);
	// UV.x 为离根部的比例，UV.y 区分叶、穗、岩石。
	bool rock = UV.y>1.5 && UV.y<2.5;
	float t = UV.x;
	if(!rock){
		vec2 wind = vec2(bend,.035*wave);
		VERTEX.xz += vec2(dot(wind,normalize(MODEL_MATRIX[0].xz)),dot(wind,normalize(MODEL_MATRIX[2].xz)))*t*t;
		VERTEX.y *= 1.-climate.w*.46;
	}
	VERTEX *= fade;
	vec3 col = mix(vec3(.032,.056,.014),vec3(.168,.215,.057),t);
	col = mix(col,vec3(.32,.215,.058)*(.32+.68*t),max(climate.z,INSTANCE_CUSTOM.x));
	if(UV.y>.5) col = vec3(.46,.32,.125);
	if(UV.y>2.5) col = mix(vec3(.84,.78,.61),vec3(.86,.46,.044),step(.98,INSTANCE_CUSTOM.y));
	if(rock) col = vec3(.185,.151,.118)*(.54+.56*t);
	col *= INSTANCE_CUSTOM.y*(1.-.29*climate.y);
	tint = mix(col,vec3(.71,.77,.83),climate.w*smoothstep(.32,1.,t));
}
void fragment(){
	ALBEDO = tint;
	ROUGHNESS = .91-.26*climate.y;
	SPECULAR = .17;
	if(UV.y<1.5) BACKLIGHT = tint*.42;
}
