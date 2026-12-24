shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,shadows_disabled;
// 蒸笼、锅子上的热气：一片总朝着人的面，花纹往上飘。UV2 是半宽和高，法线不用，UV 的 (0,1) 是底边
varying float turn;
// 时间越走数越大，sin 那种算法精度不够，格子边上会错开，用取小数的
float rnd(vec2 p){
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float soft(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	turn=rnd(VERTEX.xz*3.1);
	vec3 side=normalize((inverse(MODEL_MATRIX)*vec4(INV_VIEW_MATRIX[0].xyz,0.)).xyz*vec3(1.,0.,1.));
	VERTEX+=side*(UV.x-.5)*2.*UV2.x+vec3(0.,(1.-UV.y)*UV2.y,0.);
}
void fragment(){
	float up=1.-UV.y;
	vec2 q=vec2((UV.x-.5)*(1.6-.5*up)+.16*sin(up*5.-TIME*.9+turn*6.)*up,up*1.5-mod(TIME,600.)*.42);
	float a=soft(q*vec2(5.,3.2)+turn*30.)*.65+soft(q*vec2(11.,7.)+turn*70.)*.35;
	a=smoothstep(.28,.95,a)*smoothstep(0.,.12,up)*smoothstep(1.,.35,up)*smoothstep(.5,.18,abs(UV.x-.5));
	ALBEDO=vec3(.93,.92,.90);
	ALPHA=a*.20;
}
