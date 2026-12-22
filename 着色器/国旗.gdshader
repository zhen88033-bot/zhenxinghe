shader_type spatial;
render_mode cull_disabled;
// 五星红旗，随风飘。星的位置按国旗法：旗面 30×20 格，大星在 (5,5) 半径 3，小星半径 1
global uniform vec4 climate;
void vertex(){
	float w=UV.x*(.5+climate.x*.5),t=TIME*4.;
	VERTEX.z+=sin(UV.x*9.-t)*.34*w+sin(UV.x*5.+UV.y*3.-t*.7)*.16*w;
	VERTEX.y-=UV.x*UV.x*.30;
}
bool star(vec2 p,vec2 c,float r,float turn){
	p-=c;float a=atan(p.y,p.x)-turn,d=length(p),k=TAU/5.;
	a=abs(mod(a+k*.5,k)-k*.5);
	vec2 q=vec2(cos(a),sin(a))*d,o=vec2(r,0.),n=vec2(cos(k*.5),sin(k*.5))*r*.381966,e=n-o;
	return e.x*(q.y-o.y)-e.y*(q.x-o.x)>0.;}
void fragment(){
	vec2 p=(FRONT_FACING?UV:UV)*vec2(30.,20.);
	p.y=20.-p.y;
	bool s=star(p,vec2(5.,15.),3.,PI*.5);
	vec2 c[4]={vec2(10.,18.),vec2(12.,16.),vec2(12.,13.),vec2(10.,11.)};
	for(int i=0;i<4;i++){vec2 d=vec2(5.,15.)-c[i];if(star(p,c[i],1.,atan(d.y,d.x)))s=true;}
	ALBEDO=s?vec3(1.,.78,.0):vec3(.72,.012,.012);ROUGHNESS=.8;SPECULAR=.2;
	BACKLIGHT=vec3(.25,.02,.01);
}
