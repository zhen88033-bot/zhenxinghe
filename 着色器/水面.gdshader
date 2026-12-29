shader_type spatial;
global uniform vec4 climate;
// 河、湖：沿水面方向叠加长波与近处碎波，远处自动衰减，冰面保持静止。
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec2 water_p;
// 按世界米制取样；不使用平移，市区原点移动时水纹不会跳，缩放的荷花池也保持同样尺度。
void vertex(){water_p=(MODEL_MATRIX*vec4(VERTEX,0.)).xz;}
void fragment(){
	vec2 p=water_p;
	float wind=clamp(climate.x*.5,0.,1.);
	float ice=clamp(climate.w,0.,1.);
	float distance_to_eye=length(VERTEX);
	float speed=mix(.8,1.6,wind);
	// 两个方向、两个尺度的噪声不再使用同一波速；纹理随相机距离自然过滤。
	vec4 a=texture(noise_tex,p*.021+TIME*speed*(1.-ice)*vec2(.006,.003));
	vec4 b=texture(noise_tex,vec2(p.y,-p.x)*.067-TIME*speed*(1.-ice)*vec2(.008,.005));
	vec2 n=((a.xy-.5)*.13+(b.xy-.5)*.09)*mix(.85,1.5,wind);
	float near_wave=1.-smoothstep(35.,220.,distance_to_eye);
	vec2 fine_uv=p*.39+TIME*speed*vec2(.026,-.017);
	vec2 fine_dx=dFdx(fine_uv),fine_dy=dFdy(fine_uv);
	if(near_wave>.001 && ice<.99){
		vec2 fine=textureGrad(noise_tex,fine_uv,fine_dx,fine_dy).zw-.5;
		n+=fine*.07*near_wave*(1.+wind*.35);
	}
	n*=mix(.16,1.,1.-smoothstep(220.,1000.,distance_to_eye))*(1.-ice);
	// 颜色来自水体与天空的 PBR 反射；不依赖 SSR，关闭高级反射也不会变黑。
	vec3 water=mix(vec3(.014,.030,.031),vec3(.033,.057,.051),smoothstep(.20,.80,a.z));
	float frost=smoothstep(.42,.72,a.y*.65+b.z*.35);
	vec3 frozen=mix(vec3(.19,.30,.38),vec3(.45,.55,.61),frost);
	ALBEDO=mix(water,frozen,ice);
	ROUGHNESS=mix(mix(.075,.17,wind),mix(.19,.62,frost),ice);
	SPECULAR=mix(.5,.36,ice);
	// 水平水面法线转入视空间，保留原来的反射和光照体系。
	NORMAL=normalize((VIEW_MATRIX*vec4(n.x,1.,n.y,0.)).xyz);
}
