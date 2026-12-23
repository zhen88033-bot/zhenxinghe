shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
global uniform float lamp_night;
// 小区、学校的围墙：一个方块画一截墙，按米算出墙垛和铁栏杆。由 工具/城区规划.gd 的 _fence 摆放
// 实例颜色=墙色；实例数据.r=种类：0 实心砖墙 1 矮墙加铁栏杆 2 幼儿园彩色栏杆 3 铁皮围挡
#include "res://着色器/地面.gdshaderinc"
varying vec3 v_p;
varying flat vec3 v_s;
varying vec3 v_n;
varying flat vec4 v_i;
varying flat vec3 v_c;
void vertex(){v_s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	v_p=VERTEX*v_s;v_n=NORMAL;v_i=INSTANCE_CUSTOM;v_c=pow(COLOR.rgb,vec3(2.2))*.62;}
void fragment(){
	int k=int(v_i.x+.5);float x=v_p.x+v_s.x*.5,y=v_p.y,H=v_s.y,f=fwidth(x)+1e-4;
	bool top=abs(v_n.y)>.5,end=abs(v_n.x)>.5;
	float bay=v_s.x/max(1.,floor(v_s.x/3.2+.5)),near=abs(fract(x/bay+.5)-.5)*bay;
	bool post=near<.2||end;
	vec3 a=v_c;float metal=0.;vec2 slope=vec2(0.),p=vec2(x,y),px=dFdx(p),py=dFdy(p);bool brick=false;
	if(k==1||k==2){
		if(!post&&y>.55){
			if(top)discard;
			float rail=max(step(abs(y-.78),.03),step(abs(y-H+.22),.03));
			float gap=k==2?.16:.12,b=abs(fract(x/gap)-.5)*gap;
			float w=max(.013,.4*min(f,.055));  // 远了把栏杆画粗一点，免得闪
			if(rail<.5&&(b>w||y>H-.06))discard;
			float pid=floor(x/gap);
			a=k==2?mix(mix(vec3(.55,.08,.06),vec3(.75,.42,.05),step(.33,fract(pid*.29))),vec3(.06,.28,.42),step(.66,fract(pid*.29))):vec3(.022,.026,.03);
			metal=.5;
		}else{vec2 t=drun(vec2(x,y),vec2(.24,.075),.01,f);brick=true;a*=mix(.62,1.,t.x)*(.80+.34*t.y);if(y>H-.09||y>.49&&!post)a=v_c*1.25;}
	}else if(k==0){vec2 t=drun(vec2(x,y),vec2(.24,.075),.01,f);brick=true;a*=mix(.62,1.,t.x)*(.78+.38*t.y);if(y>H-.12)a=vec3(.30,.29,.27);}
	else a*=.8+.2*step(.5,fract(x/.4))*clamp(1.-f*3.,0.,1.);
	if(!top){vec4 s=texture(detail_noise,p*1.3);
		if(brick&&!end)slope=gtile(p,vec2(.24,.075),.01,f,true).zw*1.4;
		slope+=(s.xz-.5)*.22*dfade(f,.04)*(1.-metal*2.);
		a*=1.-.22*smoothstep(.5,.8,dsm(vec2(x*.4,y*.03)+v_s.x).x)*(1.-metal*2.);}  // 雨水冲下来的印子
	if(top)a=mix(vec3(.30,.29,.27),vec3(.7,.77,.85),climate.w);
	a*=.82+.18*smoothstep(0.,.6,y);
	ALBEDO=a*(1.-.35*climate.y);ROUGHNESS=mix(.9,.5,metal);
	EMISSION=a*vec3(1.,.60,.28)*.22*lamp_night;
	if(!FRONT_FACING)NORMAL=-NORMAL;
	if(dot(slope,slope)>0.)NORMAL=gbump(normalize(NORMAL),VERTEX,slope,px,py);}
