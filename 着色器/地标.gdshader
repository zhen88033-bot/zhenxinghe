shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
// 地标、行道树、路灯。顶点色 rgb=颜色，a=晚上被照得多亮（40 不照，220 最亮）；a=255 是灯本身
global uniform float lamp_night;
varying flat float v_a;
varying flat float foliage;
varying vec3 v_p;
varying vec3 v_n;
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){v_a=COLOR.a;v_p=VERTEX;v_n=NORMAL;
	foliage=float(COLOR.g>COLOR.r*1.15 && COLOR.g>COLOR.b*1.3 && VERTEX.y>2.);
	if(foliage>.5){
		VERTEX.x+=climate.x*.034*(VERTEX.y-2.)*sin(TIME*3.+MODEL_MATRIX[3].z);
		COLOR.rgb=mix(COLOR.rgb,vec3(.98,.49+.32*h21(MODEL_MATRIX[3].xz)+.09*NORMAL.y,.095),climate.z);
		COLOR.rgb=mix(COLOR.rgb,vec3(.88,.92,.98),climate.w*(.44+.54*max(NORMAL.y,0.)));
	}
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){
	// 平着的面铺成石板，别的面有点深浅
	vec2 g=abs(v_n.y)>.9?v_p.xz/1.2:vec2(v_p.x+v_p.z,v_p.y)/vec2(1.6,.8),w=fwidth(g),q=abs(fract(g)-.5);float k=clamp(1.2-max(w.x,w.y)*2.,0.,1.);
	float seam=max(smoothstep(.49-w.x,.5,q.x),smoothstep(.49-w.y,.5,q.y));
	vec3 c=COLOR.rgb*.58*(1.+k*((h21(floor(g))-.5)*.16-.22*seam*(1.-foliage)));
	ALBEDO=c;ROUGHNESS=.85;SPECULAR=.25;
	EMISSION=COLOR.rgb*lamp_night*(v_a>.99?vec3(5.):vec3(1.,.66,.34)*max(v_a*255.-40.,0.)/180.*1.3);}
