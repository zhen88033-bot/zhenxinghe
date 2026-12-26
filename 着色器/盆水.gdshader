shader_type spatial;
render_mode cull_disabled,shadows_disabled;
// 澡盆里的水：拍一下荡开一圈，打了胰子浮一层沫子。rings 每圈是 哪儿（x、z）、荡了几秒、多大劲
uniform vec4 rings[8];
uniform float suds=0.;
varying vec2 at;
float swell(vec2 p){
	float h=.0016*sin(p.x*31.+TIME*2.1)+.0016*sin(p.y*27.-TIME*1.7);
	for(int i=0;i<8;i++){
		float t=rings[i].z,d=distance(p,rings[i].xy),k=d-t*.55;
		h+=rings[i].w*.022*exp(-t*2.4)*exp(-k*k*260.)*cos(k*62.);
	}
	return h;
}
float rnd(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){at=VERTEX.xz;VERTEX.y+=swell(at)*smoothstep(1.02,.9,length(UV));}
void fragment(){
	float e=.004,h=swell(at);
	vec3 n=normalize(vec3((h-swell(at+vec2(e,0.)))/e,1.,(h-swell(at+vec2(0.,e)))/e));
	NORMAL=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(n,0.)).xyz);
	// 沫子：一颗颗小泡挤成一片一片
	float foam=0.;
	vec2 c=at*70.;vec2 g=floor(c);
	for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){
		vec2 q=g+vec2(float(x),float(y));
		float r=rnd(q);
		vec2 o=q+.5+.35*vec2(sin(r*40.+TIME*.6),cos(r*70.+TIME*.5));
		foam=max(foam,smoothstep(.62,.3,distance(c,o))*step(.25,r));
	}
	float patchy=smoothstep(.35,.7,.5+.28*sin(at.x*17.+TIME*.3)+.28*sin(at.y*21.-TIME*.23)+.2*sin((at.x+at.y)*33.));
	foam*=patchy*suds;
	ALBEDO=mix(vec3(.30,.55,.60)+h*9.,vec3(.93,.96,.97),foam);
	ROUGHNESS=mix(.06,.5,foam);SPECULAR=.55;
	ALPHA=mix(.42+clamp(h*14.,-.1,.25),.92,foam);
}
