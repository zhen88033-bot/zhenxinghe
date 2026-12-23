shader_type spatial;
// 顶点色是 Shaper 存入的 sRGB，alpha 是材质编号。只用局部坐标，换原点不跳纹。
varying vec3 pos;
varying vec3 normal;
varying flat float lit;
varying flat float kind;
global uniform float lamp_night;
void vertex(){
	pos=VERTEX;
	normal=NORMAL;
	kind=floor(COLOR.a*255.+.5);
	lit=1.0-step(.5,abs(kind-11.));
}
float rnd(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
// 砖缝、板缝：走远了缝细过一个像素就淡掉，不闪
float seam(vec2 uv,vec2 size,float w){
	vec2 d=(.5-abs(fract(uv/size)-.5))*size;
	vec2 px=max(fwidth(uv),vec2(.0004));
	vec2 s=smoothstep(vec2(w),vec2(w)+px,d);
	return mix(1.,min(s.x,s.y),clamp(1.5-max(px.x,px.y)/(w*6.),0.,1.));
}
void fragment(){
	vec3 c=pow(max(COLOR.rgb,vec3(.001)),vec3(2.2));
	vec3 n=normalize(normal);
	float bounce=.49+.20*n.y+.12*n.x+.08*n.z;
	float grain=sin(dot(pos,vec3(83.,171.,131.)))*sin(dot(pos,vec3(63.,113.,173.)));
	float shade=1.+.022*grain;
	if(n.y>.99 && (abs(pos.y)<.001||abs(mod(pos.y+.002,5.2)-.052)<.002)){
		vec2 grid=abs(fract(pos.xz/1.2+.5)-.5);
		float seam=min(grid.x,grid.y);
		shade*=.72+.28*smoothstep(.001,.007,seam);
		shade*=.78+.22*pow(abs(cos(pos.x*1.1)*cos(pos.z*1.65)),3.);
	}
	if(n.y<-.98 && pos.y>2.8){
		vec2 grid=abs(fract(pos.xz/.6+.5)-.5);
		shade*=.76+.24*smoothstep(.001,.012,min(grid.x,grid.y));
	}
	if(abs(n.y)<.1) shade*=.76+.24*smoothstep(0.,.42,mod(pos.y,5.2));
	vec2 wall=abs(n.x)>abs(n.z)?pos.zy:pos.xy;
	float gloss=0.;
	if(kind==6.){            // 木地板
		float row=floor(pos.x/.15);
		vec2 q=vec2(pos.x,pos.z+rnd(vec2(row,3.))*1.2);
		float tone=rnd(vec2(row,floor(q.y/1.2)));
		shade*=.84+.24*tone;
		shade*=.72+.28*seam(q,vec2(.15,1.2),.0025);
		shade*=1.+.05*sin(pos.x*210.+sin(pos.z*7.+tone*20.)*2.5)*clamp(1.2-fwidth(pos.x)*90.,0.,1.);
		gloss=.10;
	} else if(kind==5.){     // 木头家具，纹路顺着长边
		vec2 q=abs(n.y)>.5?pos.xz:wall.yx;
		shade*=1.+.05*sin(q.x*150.+sin(q.y*5.)*3.)*clamp(1.2-fwidth(q.x)*60.,0.,1.);
	} else if(kind==22.){    // 墙砖
		shade*=.80+.20*seam(wall,vec2(.30,.15),.003);
		gloss=.10;
	} else if(kind==1.){     // 红砖
		vec2 q=wall; q.x+=.12*mod(floor(q.y/.08),2.);
		shade*=.84+.26*rnd(floor(q/vec2(.24,.08)));
		c=mix(vec3(.30,.25,.21),c,seam(q,vec2(.24,.08),.005));
	} else if(kind==18.){    // 布
		shade*=1.+.05*sin(pos.y*420.)*sin((pos.x+pos.z)*420.)*clamp(1.2-fwidth(pos.y)*160.,0.,1.);
	} else if(kind==7.||kind==29.) gloss=kind==29.?.55:.28;
	else if(n.y>.99&&abs(pos.y)<.001) gloss=.12;
	// 发亮的面映一点顶灯：屋里没有真的反射，按视线凑一个
	float rim=pow(1.-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),3.);
	vec3 r=reflect(-VIEW,NORMAL);
	float up=(INV_VIEW_MATRIX*vec4(r,0.)).y;
	c+=gloss*(rim*.35+smoothstep(.15,.9,up)*.22+(kind==29.?.18+.12*up:0.));
	ALBEDO=c*.28;
	EMISSION=c*(bounce*shade*mix(.78,1.,lamp_night)+lit*1.45);  // 白天外头亮，屋里显得暗一些
	ROUGHNESS=.62;
}
