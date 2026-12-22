shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
// 地标、行道树、路灯。顶点色 rgb=颜色，a=晚上被照得多亮（40 不照，220 最亮）；a=255 是灯本身
global uniform float lamp_night;
varying flat float v_a;
varying flat float foliage;
varying vec3 v_p;
varying vec3 v_n;
varying vec3 v_w;
varying vec3 v_wn;
#include "res://着色器/地面.gdshaderinc"
float bar1(float d,float w,float f){return clamp((w-d)/max(f,1e-4)+.5,0.,1.);}
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){v_a=COLOR.a;v_p=VERTEX;v_n=NORMAL;v_w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-detail_origin;v_wn=normalize(mat3(MODEL_MATRIX)*NORMAL);
	foliage=float(COLOR.g>COLOR.r*1.15 && COLOR.g>COLOR.b*1.3 && VERTEX.y>2.);
	if(foliage>.5){
		VERTEX.x+=climate.x*.034*(VERTEX.y-2.)*sin(TIME*3.+MODEL_MATRIX[3].z);
		COLOR.rgb=mix(COLOR.rgb,vec3(.98,.49+.32*h21(MODEL_MATRIX[3].xz)+.09*NORMAL.y,.095),climate.z);
		COLOR.rgb=mix(COLOR.rgb,vec3(.88,.92,.98),climate.w*(.44+.54*max(NORMAL.y,0.)));
	}
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));}
void fragment(){
	vec3 c=COLOR.rgb*.58;float dr=0.,gl=0.;
	vec2 q=v_p.xz,gx=dFdx(q),gy=dFdy(q),g=vec2(0.);float fq=max(length(gx),length(gy))+1e-4;
	bool lot=foliage<.5&&v_n.y>.9&&v_w.y<3.&&v_a<.99;  // 脚下踩得到的广场、花坛
	if(foliage>.5){
		// 树冠：叶团的明暗
		c*=.8+.4*texture(detail_noise,v_w.xz*.7+v_w.y*.3).x;
	}else if(lot){
		float rough=.85;
		if(c.g>c.r*1.3)ggrass(q,fq,0.,vec3(.16,.125,.085),c,g);
		else ggranite(q,vec2(.9,.6),fq,c,g,rough);
		float wet=climate.y*smoothstep(.45,.62,texture(detail_noise,q*.17).x*.6+dsm(q*.021).y*.4),snow=climate.w*smoothstep(.28,.62,dsm(q*.021).y*.5+texture(detail_noise,q*.17).x*.5);
		c=mix(c*(1.-.45*wet),vec3(.70,.77,.85),snow);g*=(1.-wet*.8)*(1.-snow*.7);
		gl=.85-mix(rough,.12,wet*(1.-snow));
	}else if(abs(v_n.y)>.9){
		// 广场的石板：60 厘米见方，错缝；每隔 6 米压一条深色的长条石；石面有细麻点、斑驳的潮印
		vec2 p=v_w.xz,fp=fwidth(p);float f=max(fp.x,fp.y)+1e-4;
		vec2 t=drun(p,vec2(.6,.6),.008,f);
		vec2 band=abs(fract(p/6.+.5)-.5)*6.;float strip=bar1(min(band.x,band.y),.3,fwidth(band.x));
		vec4 grain=texture(detail_noise,p*1.7);
		c*=(.86+.22*t.y)*mix(.95,1.,grain.x*dfade(f,.04));
		c=mix(c,c*vec3(.80,.79,.78),strip*dfade(f,.4));
		c=mix(c*vec3(.55,.53,.50),c,t.x);
		gl=.15*t.x;
	}else{
		// 立面：石材挂板
		vec2 t=dtiles(vec2(v_w.x+v_w.z,v_w.y),vec2(1.2,.6),.01,fwidth(v_w.y));
		c*=mix(.8,1.,t.x)*(.92+.14*t.y);
	}
	if(foliage<.5&&!lot)c=dwear(c,v_w,v_wn,1.,dr);
	ALBEDO=c;ROUGHNESS=clamp(.85-gl+dr,.1,1.);SPECULAR=.25;
	if(lot)NORMAL=gbump(normalize(NORMAL),VERTEX,g,gx,gy);
	EMISSION=COLOR.rgb*lamp_night*(v_a>.99?vec3(5.):vec3(1.,.66,.34)*max(v_a*255.-40.,0.)/180.*1.3);}
