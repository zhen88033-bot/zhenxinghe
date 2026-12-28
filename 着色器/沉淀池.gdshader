shader_type spatial;

// 池心向外的涟漪与两向风纹，在溢流堰附近泛起碎沫。
varying float radius_ratio;
void vertex() {
	radius_ratio = length(VERTEX.xz);
}
void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX,1.)).xz;
	float r = radius_ratio;
	float t = TIME;
	float a = sin(dot(p,vec2(4.3,7.1)) + t*1.7 + sin(p.x*2.4+t));
	float b = sin(dot(p,vec2(-8.7,3.2)) - t*2.2 + a*1.5);
	float c = sin(r*122. - t*3. + b*.65);
	float foam = (1.-smoothstep(.006,.044,abs(r-.85))) * smoothstep(-.45,.85,a*b+c*.4);
	ALBEDO = mix(vec3(.012,.082,.095),vec3(.035,.25,.255),.38+.11*a+.09*b+.05*c+r*.21) + foam*.35;
	NORMAL_MAP = vec3(.5+.065*a+.032*c,.5+.075*b,.99);
	ROUGHNESS = .19 + foam*.28;
	SPECULAR = .45;
}
