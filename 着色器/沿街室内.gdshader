shader_type spatial;
// 顶点色是 Shaper 存入的 sRGB，alpha 是材质编号。只用局部坐标，换原点不跳纹。
varying vec3 pos;
varying vec3 normal;
varying flat float lit;
void vertex(){
	pos=VERTEX;
	normal=NORMAL;
	lit=1.0-step(.5,abs(COLOR.a*255.-11.));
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
	ALBEDO=c*.28;
	EMISSION=c*(bounce*shade+lit*1.45);
	ROUGHNESS=.62;
}
