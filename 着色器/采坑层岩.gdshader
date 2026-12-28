shader_type spatial;
render_mode diffuse_burley;

uniform vec4 limestone : source_color = vec4(0.62,0.55,0.45,1.0);
uniform vec4 seam_color : source_color = vec4(0.38,0.32,0.27,1.0);
uniform vec4 dust : source_color = vec4(0.65,0.59,0.48,1.0);
varying vec3 at;
varying vec3 face_normal;

float key(vec2 p) {
	return fract(sin(dot(p,vec2(126.7,246.4)))*43758.5453);
}

float grain(vec2 p) {
	vec2 k=floor(p);
	vec2 f=smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(key(k),key(k+vec2(1,0)),f.x),mix(key(k+vec2(0,1)),key(k+vec2(1,1)),f.x),f.y);
}

void vertex() {
	at=VERTEX;
	face_normal=NORMAL;
}

void fragment() {
	vec2 p=at.xz;
	float steep=1.0-smoothstep(0.44,0.84,normalize(face_normal).y);
	float lifted=at.y+sin(dot(p,vec2(0.091,0.063)))*0.39+at.z*0.042+grain(p*0.31)*0.58;
	float layer=lifted*0.84+sin(lifted*1.2)*0.13;
	float lamina=smoothstep(0.51,0.73,fract(layer));
	float weather=grain(p*0.9+vec2(0.16,0.75)*at.y);
	vec3 rock=mix(limestone.rgb,seam_color.rgb,clamp(lamina*(0.23+weather*0.23)+weather*0.21,0.0,1.0));
	float broken=grain(vec2(dot(p,vec2(0.73,0.66))*16.0,at.y*24.0));
	float gravel=grain(p*29.0);
	float detail=1.0-smoothstep(0.025,0.14,length(fwidth(at)));
	float rubble=grain(p*5.5);
	vec3 floor_tone=dust.rgb*(0.72+weather*0.22+rubble*0.16+gravel*0.22*detail);
	ALBEDO=mix(floor_tone,rock*(0.88+broken*0.21*detail+rubble*0.10),steep);
	ROUGHNESS=0.94;
	SPECULAR=0.18;
}
