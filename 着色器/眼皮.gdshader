shader_type canvas_item;
// 上下眼皮：open 0 合上，1 全睁开
uniform float open : hint_range(0.0, 1.0) = 1.0;
void fragment(){
	float x=UV.x*2.-1.,edge=open*1.75*(1.-.5*x*x),soft=.05+.20*open;
	COLOR=vec4(.012,.011,.016,smoothstep(edge-soft,edge,abs(UV.y-.5)*1.02));}
